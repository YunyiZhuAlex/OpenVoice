"""Offline lifecycle and boundary checks; no device or model inference is claimed."""
import asyncio
import importlib.util
import json
from pathlib import Path
import shutil
import sys
from types import SimpleNamespace

import httpx
import pytest

from .bootstrap import SignedExtensions
from .service import Models, Workers


def test_model_config_rejects_wrong_files_and_invalid_thread_count(tmp_path):
    model = tmp_path / "model.gguf"
    model.write_bytes(b"GGUFtest")
    config = tmp_path / "config.json"
    data = dict(asr="model.gguf", encoder="model.gguf", llm="model.gguf", threads=8)
    config.write_text(json.dumps(data))
    assert Models.read(config).asr == model
    for invalid in (0, -1, 33, True, "8"):
        config.write_text(json.dumps(dict(data, threads=invalid)))
        with pytest.raises(ValueError):
            Models.read(config)
    config.write_text(json.dumps(data))
    model.write_bytes(b"html error page")
    with pytest.raises(ValueError, match="GGUF"):
        Models.read(config)


def test_workers_reap_on_partial_start_failure_and_repeat(tmp_path):
    async def run():
        sleeper = [sys.executable, "-c", "import time; time.sleep(60)"]
        workers = Workers({"asr": sleeper, "llm": [str(tmp_path / "does-not-exist")]}, tmp_path)
        with pytest.raises(OSError):
            await workers.start()
        assert not workers.processes  # earlier child was terminated and waited, not left alive
        workers = Workers({"asr": sleeper, "llm": sleeper}, tmp_path)
        pids = []
        for _ in range(2):
            await workers.start()
            processes = list(workers.processes.values())
            pids.extend(p.pid for p in processes)
            await workers.close()
            assert all(p.returncode is not None for p in processes)
        assert len(set(pids)) == 4
    asyncio.run(run())


def test_worker_readiness_rejects_a_different_service(tmp_path):
    async def run():
        workers = Workers({"asr": [sys.executable, "-c", "import time; time.sleep(60)"],
                           "llm": [sys.executable, "-c", "import time; time.sleep(60)"]}, tmp_path)
        await workers.start()
        try:
            async with httpx.AsyncClient(transport=httpx.MockTransport(
                    lambda req: httpx.Response(200, json={"data": [{"id": "wrong-model"}]}))) as client:
                with pytest.raises(ExceptionGroup, match="TaskGroup"):
                    await workers.ready(client, timeout=1)
        finally:
            await workers.close()
    asyncio.run(run())


def test_signed_extension_mapping_loads_a_real_desktop_extension(tmp_path):
    import _ctypes
    original = Path(_ctypes.__file__)
    target = tmp_path / ("mapped" + original.suffix)
    shutil.copyfile(original, target)
    finder = SignedExtensions(tmp_path, {"_ctypes": target.name})
    spec = finder.find_spec("_ctypes")
    loaded = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(loaded)
    assert loaded.__version__ == _ctypes.__version__
    assert finder.find_spec("unrelated") is None


def test_server_failure_cancels_worker_watcher(tmp_path, monkeypatch):
    from . import service

    async def run():
        loop = asyncio.get_running_loop()
        # Windows cannot install the POSIX signal handlers used on OHOS.
        monkeypatch.setattr(loop, "add_signal_handler", lambda *args: None)
        monkeypatch.setattr(loop, "remove_signal_handler", lambda *args: None)
        monkeypatch.setattr(Models, "read", lambda path: None)
        sleeper = [sys.executable, "-c", "import time; time.sleep(60)"]
        monkeypatch.setattr(service, "worker_commands", lambda *args: {"asr": sleeper, "llm": sleeper})

        async def ready(self, client):
            pass

        watcher_cancelled = False
        watch = Workers.watch

        async def watched(self):
            nonlocal watcher_cancelled
            try:
                await watch(self)
            finally:
                watcher_cancelled = True

        class Server:
            started = False

            def __init__(self, config):
                pass

            async def serve(self):
                await asyncio.sleep(0)
                raise RuntimeError("server startup failed")

        monkeypatch.setattr(Workers, "ready", ready)
        monkeypatch.setattr(Workers, "watch", watched)
        monkeypatch.setitem(sys.modules, "uvicorn", SimpleNamespace(Config=lambda *a, **kw: None, Server=Server))
        monkeypatch.setitem(sys.modules, "host.sessions.app", SimpleNamespace(create_app=lambda **kw: None))
        monkeypatch.setitem(sys.modules, "host.harmonyos.vad", SimpleNamespace(NativeVAD=None))
        with pytest.raises(RuntimeError, match="server startup failed"):
            await service.serve(tmp_path, tmp_path)
        assert watcher_cancelled  # cleanup must happen before serve() exits, not at event-loop shutdown

    asyncio.run(run())

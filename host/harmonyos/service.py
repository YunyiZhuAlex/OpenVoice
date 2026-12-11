"""Own two resident llama-server processes and run the unchanged Personal Host."""
import asyncio
import json
import logging
import os
import signal
import time
from dataclasses import dataclass
from pathlib import Path

import httpx

log = logging.getLogger("openvoice.harmonyos")
ASR_MODEL = "Qwen/Qwen3-ASR-1.7B"
LLM_MODEL = "Qwen3-4B-Instruct-2507"


@dataclass(frozen=True)
class Models:
    asr: Path
    encoder: Path
    llm: Path
    threads: int = 8

    @classmethod
    def read(cls, file: Path):
        data = json.loads(file.read_text(encoding="utf-8"))
        if set(data) != {"asr", "encoder", "llm", "threads"}:
            raise ValueError("config.json needs exactly asr, encoder, llm and threads")
        if type(data["threads"]) is not int or not 1 <= data["threads"] <= 32:
            raise ValueError("threads must be an integer in 1..32")
        paths = {}
        for key in ("asr", "encoder", "llm"):
            if not isinstance(data[key], str) or not data[key]:
                raise ValueError(f"{key} must be a model filename")
            path = Path(data[key])
            if not path.is_absolute():
                path = file.parent / path
            with path.open("rb") as stream:
                if stream.read(4) != b"GGUF":
                    raise ValueError(f"{key} is not a GGUF model")
            paths[key] = path
        return cls(**paths, threads=data["threads"])


def worker_commands(native_dir: Path, models: Models):
    common = [str(native_dir / "llama-server"), "--host", "127.0.0.1", "--threads", str(models.threads),
              "--threads-batch", str(models.threads), "--n-gpu-layers", "0", "--parallel", "1",
              "--ctx-size", "8192", "--no-webui", "--offline", "--jinja", "--log-verbosity", "1"]
    return {
        "asr": common + ["--port", "8100", "--model", str(models.asr), "--mmproj", str(models.encoder),
                         "--alias", ASR_MODEL, "--n-predict", "1024", "--temp", "0"],
        "llm": common + ["--port", "8101", "--model", str(models.llm), "--alias", LLM_MODEL,
                         "--n-predict", "1024", "--temp", "0"],
    }


class Workers:
    """One owner; failed startup, cancellation and normal exit all reap children."""
    def __init__(self, commands, directory):
        self.commands, self.directory = commands, directory
        self.processes = {}
        self.started_at = {}

    async def start(self):
        try:
            for name, argv in self.commands.items():
                started = time.monotonic()
                with (self.directory / f"{name}.log").open("wb") as output:
                    self.processes[name] = await asyncio.create_subprocess_exec(
                        *argv, stdin=asyncio.subprocess.DEVNULL, stdout=output, stderr=output)
                self.started_at[name] = started
                log.info("%s worker started pid=%d CPU", name, self.processes[name].pid)
        except BaseException:
            await self.close()
            raise

    async def ready(self, client, timeout=180):
        async def wait(name, port):
            async with asyncio.timeout(timeout):
                while True:
                    process = self.processes[name]
                    if process.returncode is not None:
                        raise RuntimeError(f"{name} worker exited {process.returncode}; see {name}.log")
                    try:
                        response = await client.get(f"http://127.0.0.1:{port}/v1/models", timeout=2)
                        response.raise_for_status()
                        expected = ASR_MODEL if name == "asr" else LLM_MODEL
                        if expected not in [item["id"] for item in response.json()["data"]]:
                            raise RuntimeError(f"Unexpected model on worker port {port}")
                        log.info("%s worker ready pid=%d startup_ms=%.1f", name, process.pid,
                                 (time.monotonic() - self.started_at[name]) * 1000)
                        return
                    except (OSError, httpx.RequestError, httpx.HTTPStatusError):
                        await asyncio.sleep(.25)
        # TaskGroup cancels the sibling waiter if either worker fails.
        async with asyncio.TaskGroup() as group:
            group.create_task(wait("asr", 8100))
            group.create_task(wait("llm", 8101))

    async def watch(self):
        tasks = [asyncio.create_task(process.wait()) for process in self.processes.values()]
        try:
            done, _ = await asyncio.wait(tasks, return_when=asyncio.FIRST_COMPLETED)
            raise RuntimeError(f"A model worker exited unexpectedly: {next(iter(done)).result()}")
        finally:
            for task in tasks:
                task.cancel()
            await asyncio.gather(*tasks, return_exceptions=True)

    async def close(self):
        for process in self.processes.values():
            if process.returncode is None:
                try:
                    process.terminate()
                except ProcessLookupError:
                    pass
        for name, process in self.processes.items():
            try:
                await asyncio.wait_for(process.wait(), 5)
            except TimeoutError:
                process.kill()
                await process.wait()
            log.info("%s worker reaped code=%s", name, process.returncode)
        self.processes.clear()
        self.started_at.clear()


def configure_host(data_dir):
    # No cloud fallback; the same Host routes and /v1/listen contract are retained.
    os.environ.update(OPENVOICE_HOST="127.0.0.1", OPENVOICE_PORT="8765",
                      OPENVOICE_ASR_URL="http://127.0.0.1:8100", OPENVOICE_ASR_MODEL=ASR_MODEL,
                      OPENVOICE_ASR_FAST_URL="none", OPENVOICE_LLM_URL="http://127.0.0.1:8101",
                      OPENVOICE_LLM_MODEL=LLM_MODEL, OPENVOICE_DATA_DIR=str(data_dir),
                      OPENVOICE_WARM_UP="0", OPENVOICE_MAX_SESSIONS="1")


async def serve(native_dir, data_dir, run_checks=False):
    import uvicorn
    from ..sessions.app import create_app
    from .vad import NativeVAD

    configure_host(data_dir)
    models = Models.read(data_dir / "config.json")
    workers = Workers(worker_commands(native_dir, models), data_dir)
    stopping = asyncio.Event()
    loop = asyncio.get_running_loop()
    for sig in (signal.SIGTERM, signal.SIGINT):
        loop.add_signal_handler(sig, stopping.set)
    stop = asyncio.create_task(stopping.wait())
    operation = None
    try:
        await workers.start()
        async with httpx.AsyncClient(trust_env=False) as client:
            operation = asyncio.create_task(workers.ready(client))
            await asyncio.wait([operation, stop], return_when=asyncio.FIRST_COMPLETED)
            if stop.done():
                return
            await operation
        app = create_app(vad_factory=lambda: NativeVAD(native_dir / "libopenvoice_vad.so"))
        server = uvicorn.Server(uvicorn.Config(app, host="127.0.0.1", port=8765, loop="asyncio",
                                http="h11", ws="websockets", access_log=False, log_level="warning",
                                timeout_graceful_shutdown=5))
        # Public serve() handles signals while serving, restoring our startup handler on exit.
        operation = asyncio.create_task(server.serve())
        watcher = asyncio.create_task(workers.watch())
        checks = None
        if run_checks:
            from .check import check
            checks = asyncio.create_task(check(data_dir, native_dir))
        try:
            log.info("Host starting on 127.0.0.1:8765; workers resident")
            done, _ = await asyncio.wait([operation, watcher, stop], return_when=asyncio.FIRST_COMPLETED)
            if watcher in done:
                await watcher
            if operation in done:
                await operation
                if not server.started:
                    raise RuntimeError("Host did not start")
        finally:
            server.should_exit = True
            try:
                await asyncio.wait_for(asyncio.shield(operation), 8)
            except TimeoutError:
                operation.cancel()
            finally:
                watcher.cancel()
                if checks:
                    checks.cancel()
                await asyncio.gather(operation, watcher, *([checks] if checks else []), return_exceptions=True)
    finally:
        if operation and not operation.done():
            operation.cancel()
            await asyncio.gather(operation, return_exceptions=True)
        stop.cancel()
        await asyncio.gather(stop, return_exceptions=True)
        await workers.close()
        for sig in (signal.SIGTERM, signal.SIGINT):
            loop.remove_signal_handler(sig)
        log.info("Host stopped; all worker children reaped")

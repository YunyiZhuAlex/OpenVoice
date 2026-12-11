"""Optional fixed-fixture device checks; never use live microphone or clipboard."""
import asyncio
import json
import logging
from pathlib import Path
import time
import wave

log = logging.getLogger("openvoice.harmonyos.check")


async def check(data_dir, native_dir):
    import httpx
    from websockets.asyncio.client import connect
    report = {"status": "running", "checks": []}
    destination = data_dir / "check.json"

    def save():
        temporary = destination.with_suffix(".tmp")
        temporary.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        temporary.replace(destination)

    async def run(name, operation):
        start = time.monotonic()
        value = await operation()
        report["checks"].append({"name": name, "seconds": round(time.monotonic() - start, 3), "result": value})
        save()
        log.info("check=%s completed", name)

    fixtures = Path(__file__).resolve().parents[2].parent / "fixtures"
    save()
    try:
        async def vad():
            from .vad import NativeVAD
            from ..sessions.vad import CHUNK_BYTES, Segmenter
            scorer = NativeVAD(native_dir / "libopenvoice_vad.so")
            segmenter = Segmenter()
            segments, peak = [], 0.0
            try:
                with wave.open(str(fixtures / "speech-en.wav"), "rb") as source:
                    pcm = source.readframes(source.getnframes())
                for offset in range(0, len(pcm), CHUNK_BYTES):
                    chunk = pcm[offset:offset + CHUNK_BYTES].ljust(CHUNK_BYTES, b"\0")
                    score = scorer(chunk)
                    peak = max(peak, score)
                    event = segmenter.feed(chunk, score)
                    if event and event[0] == "end":
                        segments.append(len(event[1]) / 32000)
                final = segmenter.flush()
                if final and final[0] == "end":
                    segments.append(len(final[1]) / 32000)
                if not segments or peak < .5:
                    raise RuntimeError("Silero detected no fixture speech")
                scorer.reset()
                first = scorer(pcm[:CHUNK_BYTES])
                scorer.reset()
                if abs(first - scorer(pcm[:CHUNK_BYTES])) > 1e-6:
                    raise RuntimeError("Silero reset did not restore its state")
                return {"segment_seconds": segments, "peak_probability": peak}
            finally:
                scorer.close()
        await run("vad:silero-segments-reset", vad)
        async with httpx.AsyncClient(timeout=180, trust_env=False) as client:
            async with asyncio.timeout(30):
                while True:
                    try:
                        response = await client.get("http://127.0.0.1:8765/v1/capabilities", timeout=2)
                        response.raise_for_status()
                        break
                    except (httpx.RequestError, httpx.HTTPStatusError):
                        await asyncio.sleep(.1)
            async def transcribe(filename):
                response = await client.post("http://127.0.0.1:8100/v1/audio/transcriptions",
                    data={"model": "Qwen/Qwen3-ASR-1.7B"},
                    files={"file": (filename, (fixtures / filename).read_bytes(), "audio/wav")})
                response.raise_for_status()
                body = response.json()
                if not isinstance(body.get("text"), str) or not body["text"].strip():
                    raise RuntimeError("ASR returned no text")
                return body
            for filename in ("speech-en.wav", "speech-zh.wav", "speech-zh.wav"):
                await run("asr:" + filename, lambda name=filename: transcribe(name))

            async def llm():
                from ..sessions import prompts
                from ..sessions.options import Options
                raw = "嗯，明天下午四点开会，呃请通知小王。"
                options = Options(mode="polish", style="formal")
                response = await client.post("http://127.0.0.1:8101/v1/chat/completions", json={
                    "model": "Qwen3-4B-Instruct-2507", "temperature": 0, "max_tokens": 128,
                    "messages": prompts.messages(raw, options)})
                response.raise_for_status()
                text = response.json()["choices"][0]["message"]["content"]
                if not isinstance(text, str) or not text.strip():
                    raise RuntimeError("LLM returned no text")
                return {"text": text, "accepted": prompts.accepted(raw, text, options.dictionary),
                        "timings": response.json().get("timings")}
            await run("llm:first", llm)
            await run("llm:repeat", llm)

            async def listen():
                with wave.open(str(fixtures / "speech-zh.wav"), "rb") as source:
                    pcm = source.readframes(source.getnframes())
                events = []
                async with connect("ws://127.0.0.1:8765/v1/listen", max_size=1 << 22) as websocket:
                    await websocket.send(json.dumps({"type": "start", "audio": {
                        "encoding": "pcm_s16le", "sample_rate": 16000, "channels": 1},
                        "options": {"mode": "polish", "style": "formal"}, "vad": {"partials": False}}))
                    ready = json.loads(await asyncio.wait_for(websocket.recv(), 30))
                    if ready["type"] != "ready":
                        raise RuntimeError(f"Host did not accept listen session: {ready['type']}")
                    for offset in range(0, len(pcm), 1024):
                        await websocket.send(pcm[offset:offset + 1024])
                    await websocket.send(b"\0" * 32000)
                    await websocket.send('{"type":"stop"}')
                    async with asyncio.timeout(180):
                        async for message in websocket:
                            event = json.loads(message)
                            events.append(event)
                            if event["type"] == "error":
                                raise RuntimeError(f"Listen failed: {event['error']}")
                            if event["type"] == "done":
                                break
                if not any(e["type"] == "final" for e in events) or not any(e["type"] == "speech_end" for e in events):
                    raise RuntimeError("Listen did not produce a VAD segment and final")
                if not any(e["type"] == "done" for e in events):
                    raise RuntimeError("Listen did not finish normally")
                if not any(e["type"] == "final" and e["result"]["text"].strip() for e in events):
                    raise RuntimeError("Listen returned no recognized text")
                finals = [e["result"] for e in events if e["type"] == "final"]
                if not any("llm" in result["models"] and "polish_failed" not in result["warnings"] for result in finals):
                    raise RuntimeError("Listen did not complete an actual Host cleanup request")
                return events
            await run("host:listen-silero-polish", listen)
        report["status"] = "passed"
    except asyncio.CancelledError:
        report["status"] = "cancelled"
        raise
    except Exception as error:
        report["status"] = "failed"
        report["error"] = type(error).__name__ + ": " + str(error)
        log.exception("Fixed-fixture checks failed")
    finally:
        save()
        log.info("Fixed-fixture checks status=%s", report["status"])

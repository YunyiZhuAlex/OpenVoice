# OpenVoice for HarmonyOS PC

Native ArkTS / ArkUI application for **PC/2in1 only**. The current client
captures 16 kHz, mono, PCM16 little-endian audio through AudioCapturer.
Audio streams to the automatically started local Python Host over its existing
`/v1/listen` WebSocket. Native CPU VAD, ASR and optional LLM cleanup produce
final text, which is pasted using the system clipboard and user-authorized
NDK Ctrl+V injection. Voice translation and conversational answers use the same local Host.
Model management and persistent history are not implemented.

The native WebSocket disables the system proxy and enables API 26's
`supportOriginPort` so its Origin includes port 8765 and satisfies the existing
Host same-origin check.

## Usage and lifecycle

The configuration window has Vocabulary, History, Notes & Tools, Model and
Settings tabs. Settings groups hotkeys, transcription, Agent, translation,
pause detection, Host, permissions and language. Only existing capabilities
are enabled; later features show explicit empty states. Diagnostics retain
capture counters and protocol traces. The tray shows Host/permission status,
three voice modes, result windows and Settings, alongside the system Exit item.
Only one voice session runs at a time. Use the same shortcut or tray action
again to stop. Check Settings for shortcut conflicts. Use left-hand modifiers.
Global shortcuts toggle recording. Hold to talk is unavailable.

| Mode | Shortcut | Result |
| --- | --- | --- |
| Transcribe | Alt+Space | Insert cleaned speech |
| Translate | Alt+Shift+Space | Insert a translation into the language chosen in Settings (default English) |
| Agent | Ctrl+Alt+Space | Show an answer without pasting or requesting input injection |

Open **Translate Window** from Settings or the tray to review the latest
200 source/translation pairs. Opening it is manual to preserve editor focus.
Failed translations retain the source without pasting it. Edit a source and
choose **Translate again** to call local POST /v1/translate in the original
target language. This updates the row without inserting it. Copy is explicit.

Agent opens its conversation window when recording starts. Reopen it via
**Agent Window**. New sessions use the last ten successful exchanges.
Clear forgets the conversation and resets an active Agent session. Closing
either result window retains its contents until Clear or app exit.

Settings defaults to immediate insertion. With **Confirm before inserting**
enabled, Transcribe and Translate collect successful sentences into a draft.
After recording finishes, focus the desired editor and use Insert, the
same shortcut or the corresponding tray action. Insertion targets the
current caret. OpenVoice cannot verify the original external field.
Discard drops the draft without copying it. Settle the draft before
starting another mode.

1. Launch OpenVoice. The Local CPU Host starts automatically; wait for Ready.
2. Use Transcribe or the hotkey to request missing microphone and input
   injection access through system prompts. The client requests access directly
   without opening Settings. A transcription request continues once both grants succeed.
   Manual permission buttons never start recording.
   Settings > Permissions retains manual buttons and live status; foregrounding
   Settings rechecks access. A denied microphone can also be enabled in system
   Settings. Injection results arrive through the native authorization callback;
   hotkey registration errors are shown separately from permissions.
3. Close the configuration window with X to hide it. Tray left-click or
   right-click **Settings** restores the same window.
4. Focus an editable field in another app. Press **left Alt + Space** to connect
   to the Host. Capture starts alongside connection setup; up to five seconds
   of PCM waits in the existing bounded send queue until session readiness.
   A stalled queue fails explicitly rather than dropping speech. Wait for
   **Listening** before speaking. Partials are previewed; by default each non-empty
   transcription is pasted once at the current caret. Keep the intended editor focused.
5. Press again or click the overlay Stop button to stop capture and send the
   remaining audio before `stop`.
   Eight seconds without speech also stops capture normally: speech start
   pauses that timer, and sentence end/dropped speech restarts it. Stop waits
   for final results; Cancel discards them. Global bare Escape is not registered.
   The overlay shows processing until `done`; cold CPU cleanup can take tens
   of seconds. Finishing tolerates 180 seconds without protocol progress.
   Further hotkeys during finishing do not start another session. Use
   **Cancel** in the configuration window to discard pending results;
   text already pasted is not withdrawn.
6. Use the tray's system **Exit** item to exit the application.

Text insertion replaces the system clipboard and leaves the inserted text
there. Clipboard backup and restore are not implemented; READ_PASTEBOARD
requires additional platform authorization and is deferred. If injection is
not authorized, the clipboard is unchanged. A service failure after writing
may leave the clipboard updated without pasting.

`insertTextToCurrentField(text)` accepts a non-empty Unicode string directly;
it checks current injection authorization, writes local-device plain text,
and sends Ctrl+V to the focused app. Completion
means the injection API accepted the key events, not that the target editor
confirmed insertion. Callers must keep focus on the intended editor. A session
may pass a cancellation guard, checked before writing and again before Ctrl+V.
Cancellation during clipboard writing can leave the clipboard changed without
sending the paste shortcut.

BootstrapAbility registers the native statusBarManager tray item, starts the
singleton EntryAbility attached to that tray process, then finishes.
EntryAbility owns microphone capture and starts a hidden singleton
OverlayAbility in the same process. The overlay is topmost, non-focusable
and excluded from the Dock and task switcher. Listening exposes a clickable
Stop button. Drafts allow Insert and Discard. Other states pass through mouse input. Partials are previewed,
successful insertion is shown for two seconds and errors for four seconds.
A sentence error does not terminate recording. New sessions and cancellation
clear pending feedback. Clickable Stop must be checked for focus retention on
the target device. Hotkey repeat events are disabled; conflicts are logged
without choosing a different key.

Capture uses MICROPHONE permission and an AUDIO_RECORDING continuous task
with KEEP_BACKGROUND_RUNNING and the audioRecording ability mode. The task
exists only during recording. Audio interruption or task cancellation stops
capture and displays an error. Bytes, Input Level, current-session transcript
and protocol events are available under Settings > Diagnostics; they are not
stored as History. No background Service is used.

The overlay has an opaque background and a bottom-centered card sized to its content
on the default display. Live previews use up to six lines and feedback uses four.
Ellipses affect only the preview, not the inserted text. Non-focusable main-window
container transparency requires a restricted permission, which this app does
not request.

App and tray PNGs derive from
[openvoice-mark.svg](../../docs/assets/openvoice-mark.svg).
The tray uses 24-by-24 black/white PNGs; the system selects the variant.

## Environment

Use DevEco Studio **26.0.1.450** and its bundled toolchain:

| Component | Version |
| --- | --- |
| SDK | 26.0.1.130 |
| Compile / Target / Compatible SDK | 26.0.1 |
| Hvigor / HarmonyOS plugin | 6.26.22 |
| Node / JBR | 24.14.1 / 25.0.2 |
| OHPM / HDC | 26.0.1.220 / 3.2.0f |
| Development device | HarmonyOS 7.0.0.130 SP9, API 26.0.1, PC/2in1 |

A real PC with developer mode and an authorized USB or wireless HDC connection is required.
Set DEVECO_HOME to the current Studio installation directory in your terminal.
Use the bundled tools rather than another version on PATH.

## Signing and build

For a fresh checkout only, from this directory:

```powershell
Copy-Item .\build-profile.template.json5 .\build-profile.json5
```

Do not overwrite an existing local profile. Open this directory as the project
in Studio. Connect the PC, sign in, and use **File > Project Structure >
Project > Signing Configs > default**. Enable automatic signing, leave
**Associate with registered application** unchecked, and Apply / OK.
Keep the product bound to the generated default signing scheme.

The local build-profile.json5 and .sign/ are ignored. Never commit credentials,
private keys, certificates or signing profiles.

Prepare the CPU runtime first (see below), then build:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build.ps1 -DevEcoHome $env:DEVECO_HOME
```

The script uses bundled Node, JBR, OHPM, Hvigor and SDK. It installs project
dependencies and builds entry@default in debug mode. First use needs registry
access and write access to Hvigor's user cache.

Verify the signed HAP from the current build:

```powershell
$signedHap = Join-Path $PWD 'entry\build\default\outputs\default\entry-default-signed.hap'
$java = Join-Path $env:DEVECO_HOME 'jbr\bin\java.exe'
$signTool = Join-Path $env:DEVECO_HOME 'sdk\default\openharmony\toolchains\lib\hap-sign-tool.jar'
New-Item -ItemType Directory -Force .\build\verification | Out-Null
& $java -jar $signTool verify-app -inFile $signedHap -outCertChain .\build\verification\certificate-chain.cer -outProfile .\build\verification\profile.p7b
```

Require exit code 0 and verify-app success. Build success alone does not prove
the HAP is signed. Keep verification artifacts under ignored build/.

Check the packaged runtime, current Host sources and Python 3.12 syntax:

```powershell
python .\scripts\prepare-runtime.py verify --hap $signedHap
```

## Local CPU Host

Settings > Host starts/stops bundled OHOS
CPython 3.12.14. It reuses `host/sessions` and `host/router`, including prompts,
segmentation, partial/final events and the `/v1/listen` WebSocket contract.
Two resident, CPU-only llama-server processes listen on loopback ports 8100
(ASR) and 8101 (LLM); the Host listens on 8765. The Client streams live PCM to
its `/v1/listen` endpoint. No cloud provider or automatic model download is used.

At application startup the runtime prepares the payload and loads both models.
Ready requires a successful `/v1/health` response for ASR and LLM, not just a PID.
Models remain resident across sessions. Unexpected exits receive at most two
automatic restarts in a rolling minute; repeated failure requires manual retry.
Manual Stop and application Quit never request a restart. The configuration
window can be hidden while the same runtime owner continues monitoring.

| Stage | Model | Runtime |
| --- | --- | --- |
| VAD | Original Silero v5 ONNX, 512-sample steps with 64-sample context | Native ORT 1.27.0 CPU, one recurrent state per session |
| ASR | Qwen3-ASR-1.7B Q8_0 decoder and Q8_0 audio projector | llama.cpp CPU |
| Cleanup | Qwen3-4B-Instruct-2507 Q4_K_M | llama.cpp CPU |

`host/harmonyos` owns the platform startup and worker lifetime. ASR uses
`/v1/audio/transcriptions`; LLM uses `/v1/chat/completions`, including SSE.
Host partials re-recognize the current segment; they are not incremental model
decoding. The optional fast ASR route is disabled. One listen session is allowed
at a time. Use the existing 16 kHz mono PCM16 WAV/PCM contract; ffmpeg, optional
MCP servers and later-milestone models are not bundled.

For the build, install desktop Python 3.12+ and use the bundled Native SDK.
`scripts/runtime-inputs.json` pins the CPython/ORT archives, llama.cpp source
and target wheels by SHA-256. OHOS CPython, NumPy and pydantic-core builds are
community artifacts, not Huawei-maintained distributions. Windows/manylinux
native wheels cannot be substituted. Standard-library and package extensions
are stored in signed native libs; a small import map loads package extensions
from there. Only Python/data resources are extracted to the app's sandbox.

From this directory, set `$inputDirectory` to an independent local input
directory outside the repository containing `cpython-3.12.14-ohos.tar.gz`,
`onnxruntime-ohos-arm64-v8a-1.27.0.zip`, `llama-source.zip` and the fixed
`speech-en.wav` / `speech-zh.wav` fixtures. The manifest provides the fixed
llama.cpp commit archive URL and its SHA-256; save it as `llama-source.zip`.
Keep these inputs independently of experiment sources and generated outputs.
Do not substitute `master.zip` or another archive with different bytes.

```powershell
# Once with network access; subsequent packaging is offline.
python .\scripts\prepare-runtime.py fetch
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-runtime.ps1 -DevEcoHome $env:DEVECO_HOME -InputDirectory $inputDirectory
```

Build outputs, wheels, native libraries and the generated runtime ZIP are
ignored. Runtime packaging rejects unresolved native dependencies. The only
llama.cpp source adaptation is disabling unsupported OHOS thread-affinity
calls, using the existing no-affinity CPU path. GPU, OpenMP, network downloads,
Web UI and llama.cpp subprocess tools are disabled.

Keep `nativeLib.debugSymbol.strip` disabled: prebuilt runtime ELF files must
remain byte-identical through HAP packaging. The verification command checks
their hashes as well as the packaged Python sources and data.

At first start, `filesDir/host/config.json` selects model paths and eight CPU
threads. Defaults reuse the existing sandbox files:

- `filesDir/Qwen3-ASR-1.7B-Q8_0.gguf`
- `filesDir/mmproj-Qwen3-ASR-1.7B-Q8_0.gguf`
- `filesDir/verified-Qwen3-4B-Instruct-2507-Q4_K_M.gguf`

If files live elsewhere, change `asr`, `encoder`, `llm` and `threads` in that
local JSON file. Paths may be absolute or relative to `filesDir/host`. Models
are external app data, never HAP resources. A missing or invalid model fails
startup rather than downloading or choosing a substitute.

**Start / Retry Host** optionally runs fixed-fixture checks: native VAD/reset,
English/Chinese ASR with repeated requests, repeated LLM cleanup and a real
`/v1/listen` Silero/polish session. **Read runtime logs** shows bounded tails of
`host.log`, `asr.log`, `llm.log` and `check.json`. A Python PID alone does not
prove readiness or successful inference. These checks exercise bundled samples,
not live microphone audio. Check status and outputs explicitly on each target.

**Stop Host** terminates workers and reaps children. Tray **Exit** also stops
the process group. A lifetime pipe requests shutdown if the app process dies.
No background Service or extra background permission is introduced. After
deployment, check startup/imports, fixed-fixture results, unchanged model-worker
PIDs across repeated requests, stop/start and Exit with no child-process residue.
Then run the Client regression checklist below. Native loading, process groups
and execution inside the app sandbox require device validation; cross-compilation
and HAP signature verification do not establish that they work on a device.

For repeated fixed-audio protocol checks from a desktop Python environment
with httpx and websockets 15+, forward only the selected device's Host port:

```powershell
& $hdc -t $targetId fport tcp:28765 tcp:8765
python .\scripts\test-host.py --base-url http://127.0.0.1:28765 --fixtures $inputDirectory --output .\build\host-events.json
& $hdc -t $targetId fport rm tcp:28765 tcp:8765
```

Start the Host first and wait for bundled checks to finish before running this
client. It exercises sequential Chinese/English sessions, real-time partials,
LLM cleanup and invalid-session errors; it does not connect live microphone
capture. Keep event reports under ignored build directories.

Run the Client's focused offline ordering checks with bundled Node/TypeScript:

```powershell
& (Join-Path $env:DEVECO_HOME 'tools\node\node.exe') .\scripts\test-session.cjs $env:DEVECO_HOME
```

These control platform calls to check stop ordering, final deduplication,
disconnects and cancellation races. Real microphone, focus and text insertion
still require device acceptance.

## Deployment and logs

Set $targetId to the authorized device returned by HDC:

For wireless debugging, use the device's current `IP:port` as `$targetId` and
run `hdc tconn $targetId` with the bundled HDC first. All deployment, forwarding
and Shell commands below select that target explicitly.

```powershell
$hdc = Join-Path $env:DEVECO_HOME 'sdk\default\openharmony\toolchains\hdc.exe'
& $hdc list targets
& $hdc -t $targetId install -r $signedHap
& $hdc -t $targetId shell "aa start -b dev.openvoice.pc -a BootstrapAbility"
& $hdc -t $targetId shell "bm dump -n dev.openvoice.pc"
& $hdc -t $targetId shell "hilog -x -t app -T OpenVoiceV1"
```

Always launch BootstrapAbility so the tray is registered first. Require
install bundle successfully and start ability successfully. Use the installed
version, build label and PID to identify the current run. Omit -x for streaming
HiLog output. Audio logs report lifecycle, periodic byte/level summaries and
errors, without recording audio content.

For replacement deployment, update BuildInfo.ets and increment versionCode /
versionName in AppScope/app.json5. Keep bundle name dev.openvoice.pc, rebuild,
verify and install -r. Diagnose replacement failures rather than uninstalling
as a fallback; a signing identity change can prevent replacement.

## Regression checklist

Offline session checks control platform calls; they do not establish native
permissions, window focus, recording or cross-app insertion behavior. A build
and valid signature are prerequisites for device acceptance, not substitutes.

- Launch with external models installed. Confirm Preparing / Loading / Ready,
  both resident workers, manual Stop / Retry and a clear failure for missing
  models. Closing Settings must retain the tray and Host; Exit must reap them.
- Check the three shortcuts, tray actions, mode exclusion and Settings.
  Translate in both directions, reopen the window, edit and translate again.
  Check that failed translations never paste the source. Test draft
  confirmation and discard in both insertion modes with a focused editor.
  Ask Agent a follow-up, clear it and verify the clipboard stays unchanged
  even without injection access. Check both result windows close on Exit.
- Exercise first-use authorization, denial and manual retry. Reopen Settings
  after changing system permissions; distinguish unavailable access from
  query errors and hotkey conflicts. Already-granted access needs no prompt.
- In another app, use left Alt+Space, speak immediately after Listening,
  stop with the key or overlay button, and wait for final text. Check partials,
  short result/error feedback, caret position and input-method focus. The
  overlay should create no Dock/task-switcher item.
- Remain silent for eight seconds, then test speech followed by silence.
  Stop must flush audio and retain finals; Cancel must discard pending results.
  Repeat Chinese/English/mixed input and same-sentence corrections. CPU cleanup
  may take tens of seconds; finishing allows 180 seconds without progress.
- Check empty/non-empty clipboards in two editors, selection replacement and
  Unicode. Clipboard contents become the inserted text. Denial before insertion
  must leave the clipboard untouched. No clipboard reading/restoration is used.
- Repeat sessions, cancel while finishing, stop/restart Host and Exit while
  recording or idle. Confirm no microphone indicator, windows or child processes
  remain; relaunch and check normal operation. Diagnostics show PCM bytes
  (about 32,000/s), level, bounded protocol events and current-session text.

# OpenVoice for HarmonyOS PC

Native ArkTS / ArkUI application for **PC/2in1 only**. The current client
captures 16 kHz, mono, PCM16 little-endian audio through AudioCapturer.
Audio is processed in memory for capture validation; it is not saved or
sent to a Host. VAD, ASR, Translate, Agent, Models and History are not
implemented. A minimal text insertion entry point uses the system clipboard
and user-authorized NDK Ctrl+V injection; it does not depend on audio or Host.

## Usage and lifecycle

1. Launch OpenVoice and select **Enable microphone** in the configuration
   window. Grant access in the system prompt. If denied, enable microphone
   access in system Settings.
2. Close the configuration window with X to hide it. Tray left-click or
   right-click **Settings** restores the same window.
3. Press **left Alt + Space** to show the recording overlay and start capture.
   Press again to stop capture, release resources and hide the overlay.
4. Use the tray's system **Exit** item to exit the application.

For the text insertion check, grant input injection from the configuration
window, arm the Unicode sample, then focus a text field in another app and
press **left Alt + Space**. While a sample is armed, the hotkey pastes it
instead of toggling audio capture. Stop recording before arming a test. The
operation replaces the current system clipboard contents and leaves the
inserted text there. Clipboard backup and restore are not implemented;
READ_PASTEBOARD requires additional platform
authorization and is deferred. If input injection is not authorized when the
operation starts, the clipboard is left unchanged. An unexpected injection
service failure after authorization may occur after the clipboard was
updated, and cannot be rolled back without read access.

`insertTextToCurrentField(text)` accepts a non-empty Unicode string directly;
it does not require arming the test. It checks current injection authorization,
writes local-device plain text, and sends Ctrl+V to the focused app. Completion
means the injection API accepted the key events, not that the target editor
confirmed insertion. Callers must keep focus on the intended editor.

BootstrapAbility registers the native statusBarManager tray item, starts the
singleton EntryAbility attached to that tray process, then finishes.
EntryAbility owns microphone capture and starts a hidden singleton
OverlayAbility in the same process. The overlay is topmost, non-focusable,
non-touchable and excluded from the Dock and task switcher. Hotkey repeat
events are disabled; conflicts are logged without choosing a different key.

Capture uses MICROPHONE permission and an AUDIO_RECORDING continuous task
with KEEP_BACKGROUND_RUNNING and the audioRecording ability mode. The task
exists only during recording. Audio interruption or task cancellation stops
capture and displays an error. Bytes and Input Level are capture diagnostics;
they are not recognition results. No background Service is used.

The overlay has an opaque background and a fixed size/position on the default
display. It does not follow display layout changes. Non-focusable main-window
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

A real PC with developer mode, USB debugging and HDC authorization is required.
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

## Deployment and logs

Set $targetId to the authorized device returned by HDC:

```powershell
$hdc = Join-Path $env:DEVECO_HOME 'sdk\default\openharmony\toolchains\hdc.exe'
& $hdc list targets
& $hdc -t $targetId install -r $signedHap
& $hdc -t $targetId shell "aa start -b dev.openvoice.pc -a BootstrapAbility"
& $hdc -t $targetId shell "bm dump -n dev.openvoice.pc"
& $hdc -t $targetId shell "hilog -x -T OpenVoiceV1"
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

- Confirm version, tray, configuration close-to-hide and tray restoration.
- Grant microphone access from the configuration window.
- Hide configuration, type in another app, and use Alt+Space to start/stop.
  Confirm Recording, growing Bytes, responsive Input Level and continued
  capture across app switches. PCM throughput should be about 32,000 bytes/s.
- Confirm keyboard/IME focus stays in the other app, mouse clicks pass through,
  and no separate overlay Dock or task-switcher entry appears.
- Repeat start/stop; check resources are released and the level returns to zero.
- Exit during recording and while idle; confirm no window, tray, microphone
  indicator or application process remains, then relaunch.
- For text insertion, test with both empty and non-empty clipboards, mixed
  Chinese/English Unicode and multiline text in at least two apps. Confirm the
  text is inserted at the current selection/caret, the clipboard retains the
  inserted text, input injection denial before execution leaves the clipboard
  unchanged, the current input method is unchanged, and audio capture still
  works after disarming the test.

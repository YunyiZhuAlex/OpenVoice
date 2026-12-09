# OpenVoice for HarmonyOS PC

Native ArkTS / ArkUI desktop shell based on the Empty Ability Stage template,
with one entry module targeting **PC/2in1 only**.

Dictate, Translate, Agent, Settings, Models and History are UI placeholders.
Clicks update the notice/count and emit HiLog events. Unavailable features
say "not implemented"; recording stays off and the Host stays disconnected.
There is no microphone permission, audio capture, inference, Host traffic
or persistent history. Alt+Space toggles a separate, non-interactive preview
window; it does not record audio or represent recording state.

## Tray and lifecycle

`BootstrapAbility` is the launcher entry. It registers one native
`statusBarManager` item, starts the singleton `EntryAbility` in the same
process with `ATTACH_TO_STATUS_BAR_ITEM` / `STARTUP_SHOW`, then finishes.
Subsequent launches restore the existing configuration window.

The title-bar X calls `hideAbility()`, keeping the tray process alive.
Tray left-click and right-click Settings call `showAbility()`. HarmonyOS
provides the system Exit menu item, which exits the app and removes the tray.
`EntryAbility` starts the singleton `OverlayAbility` hidden and attached to the
same tray process. Its decoration-free floating main window is centered above
the Dock in the default display's available area,
topmost, non-focusable and non-touchable. Alt+Space toggles that Ability with
`showAbility()` / `hideAbility()`. The application requests only the normal
`ohos.permission.WINDOW_TOPMOST`; no background service or restricted
permission is used. The hotkey is registered only if the system hotkey list
does not already contain left Alt+Space; repeated key events are disabled.
Registration errors (including another application's hotkey reservation) are
logged without silently choosing a different shortcut. Preview visibility is
read from the native window rather than inferred from the last key press.
The preview uses a fixed size on the default display; following the active
display and reacting to display layout changes are not implemented.

App and tray PNGs derive from
[`docs/assets/openvoice-mark.svg`](../../docs/assets/openvoice-mark.svg).
The tray uses static 24-by-24 black/white PNGs loaded as `PixelMap`, matching
the recommended 24vp-by-24vp status-bar size. The system selects the variant
for light or dark backgrounds.

## Toolchain and device requirements

Use DevEco Studio **26.0.1.450 Release** and its bundled tools exclusively:

| Component | Version |
| --- | --- |
| HarmonyOS SDK | 26.0.1.130 Release (API 26) |
| Compile / Target SDK | `26.0.1` / `26.0.1` |
| Compatible SDK | `6.1.1(24)` (API 24) |
| Project modelVersion | `26.0.1` |
| Node / JBR | 24.14.1 / 25.0.2 |
| Hvigor / HarmonyOS plugin | 6.26.22 |
| OHPM / HDC | 26.0.1.220 / 3.2.0f |
| Real HarmonyOS PC | 6.1.0.135 SP58, device-reported API 24, `2in1` |

The compatible version is an SDK identifier, not the PC's displayed OS
version. A real PC with developer mode, USB debugging and HDC authorization is
required for deployment.

## Local profile and automatic signing

For a **fresh checkout only**, from this directory:

```powershell
Copy-Item .\build-profile.template.json5 .\build-profile.json5
```

Do not overwrite an existing local profile. Open this directory as the
project in the current DevEco Studio, connect and authorize the real PC,
then use **File > Project Structure > Project > Signing Configs > default**:

1. Sign in with an available Huawei developer account.
2. Enable **Automatically generate signature**.
3. Leave **Associate with registered application** unchecked; Apply / OK.
4. Keep the product's `signingConfig` bound to the generated `default`
   scheme. New signing configurations are saved in `.sign/sign-config.json5`.

Both `.sign/` and the local `build-profile.json5` are ignored. Only the
credential-free `build-profile.template.json5` belongs in commits. Never
copy another application's profile or expose signing data. Issuing new
signing credentials entirely via CLI has not been tested.

The IDE checkbox may reopen unchecked even when saved signing material is
usable. Check the saved scheme and CLI signature verification before
regenerating it.

## Build and verify the signature

Set `DEVECO_HOME` in your terminal to the current DevEco installation
folder. Use the bundled tools explicitly instead of an older `hdc` or
Node found on the system PATH. From this directory:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build.ps1 -DevEcoHome $env:DEVECO_HOME
```

The execution-policy flag affects only that PowerShell process. The script
uses the installation's Node, JBR, OHPM, Hvigor and SDK and restores the
calling environment. It fails on missing configuration/tools or failed
commands. It runs `ohpm install --all` and `assembleHap` for `entry@default`,
product `default`, debug mode, with `--no-daemon`. First use needs registry
access and permission to write Hvigor's user cache.

Signed output: `entry/build/default/outputs/default/entry-default-signed.hap`.
An unsigned HAP is also generated. **Build success alone does not prove
signing succeeded**; verify the signed output from the current build:

```powershell
$signedHap = Join-Path $PWD 'entry\build\default\outputs\default\entry-default-signed.hap'
$java = Join-Path $env:DEVECO_HOME 'jbr\bin\java.exe'
$signTool = Join-Path $env:DEVECO_HOME 'sdk\default\openharmony\toolchains\lib\hap-sign-tool.jar'
New-Item -ItemType Directory -Force .\build\verification | Out-Null
& $java -jar $signTool verify-app -inFile $signedHap -outCertChain .\build\verification\certificate-chain.cer -outProfile .\build\verification\profile.p7b
```

Require exit code 0 and `verify-app success`. Check the package version
and build label to exclude a stale output. Extracted profiles, certificate
chains, layout dumps and logs belong under ignored `build/verification/`.

## Install, start and read logs

Set `$targetId` to your authorized PC from the target list:

```powershell
$hdc = Join-Path $env:DEVECO_HOME 'sdk\default\openharmony\toolchains\hdc.exe'
& $hdc list targets
& $hdc -t $targetId install -r $signedHap
& $hdc -t $targetId shell "aa start -b dev.openvoice.pc -a BootstrapAbility"
& $hdc -t $targetId shell "hilog -x -T OpenVoiceV0"
& $hdc -t $targetId shell "bm dump -n dev.openvoice.pc"
```

Require `install bundle successfully` and `start ability successfully`.
Always launch `BootstrapAbility` so the tray is registered before the
configuration window is attached.
Check the installed version, visible build label, all six buttons, notices
and counter, then minimize/restore the window. Startup logs contain the
build label with `onCreate`, `onWindowStageCreate`, `onForeground` and
`content loaded`. Click logs contain button names and counts. Minimizing a
PC window does not necessarily trigger UIAbility `onBackground`.

For an explicit stop/restart, use
`& $hdc -t $targetId shell "aa force-stop dev.openvoice.pc"`, followed by
the same BootstrapAbility start command. For continuous log capture,
`& $hdc -t $targetId shell "hilog -T OpenVoiceV0"` streams until stopped.
Capture promptly because old events can leave the device buffer. Use the
build label and PID to distinguish runs; device and host clocks can differ.

## Repeat deployment

Change `entry/src/main/ets/BuildInfo.ets` for the UI/log label and increment
`versionCode` / `versionName` in `AppScope/app.json5`. Keep bundle name
`dev.openvoice.pc`. Rebuild, verify the new signed HAP, replace with
`install -r`, start, and inspect the installed version, logs and visible UI.
If replacement fails, diagnose the error; do not uninstall as a fallback.
A changed signing identity can prevent replacement.

Keep signing materials, local profiles, credentials and build outputs
ignored. Do not stage them or put local absolute paths into source files.

## Acceptance checklist

1. Confirm the installed version, configuration window and tray icon. Hover
   shows OpenVoice. Click the six buttons to check placeholder notices/count.
2. Close with X: the window and its Dock item disappear while the tray remains.
3. Restore with tray left-click and Settings. Repeat, including another launcher
   invocation, and confirm only one window and tray item exist.
4. Hide the configuration window, switch to another app and type text. Press
   left Alt+Space to show and hide the Preview repeatedly. Confirm the target
   app retains keyboard focus, ordinary and Chinese IME input continue, and
   mouse clicks pass through the preview. Check the hotkey registration and
   toggle logs.
5. Confirm the preview stays above other app windows and does not create an
   extra Dock entry or visible-window flash. Restore configuration from the
   tray while the preview is visible, then hide it again.
6. Use the single system Exit item with the configuration window and preview
   visible, then hidden. Confirm no window, tray item or app process remains,
   then relaunch successfully.

References: [status-bar integration](https://developer.huawei.com/consumer/en/doc/HarmonyOS-Guides/statusbar-extension-guide/),
[toolchain versions](https://developer.huawei.com/consumer/cn/doc/harmonyos-releases/deveco-studio-new-features-2601),
[automatic signing](https://developer.huawei.com/consumer/en/doc/HarmonyOS-Guides/ide-signing-auto/),
[command-line build](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-command-line-building-app),
[HDC](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/hdc/).

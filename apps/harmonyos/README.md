# OpenVoice for HarmonyOS PC

V0 is a native ArkTS / ArkUI desktop shell based on the Empty Ability
Stage template. It has one entry module and one UIAbility, targeting
**PC/2in1 only**. The placeholder icon comes from the official template.

Dictate, Translate, Agent, Settings, Models and History are UI placeholders.
Clicks update the notice/count and emit HiLog events. Unavailable features
say "not implemented"; recording stays off and the Host stays disconnected.
There is no microphone permission, audio capture, inference, Host traffic
or persistent history.

## Toolchain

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
version. The minimum API matches the real device; it no longer targets
API 22. No device OS upgrade or simulator is required.

## Verified regression

On 2026-12-10, **V0-D / 0.0.4 / versionCode 4** passed CLI build and
debug signing with the toolchain above. The signed HAP was 85,642 bytes;
the bundled `verify-app` returned exit code 0 and `verify-app success`.
Package inspection confirmed the new version/build label, compile SDK
26.0.1.130, only `2in1`, and no requested permissions.

The new HDC replaced installed V0-C using `install -r`, without uninstalling.
The device reported version 0.0.4 / code 4 and launched V0-D. HiLog captured
all four startup events and clicks from all six buttons with increasing
counts. The device user confirmed the window, notices/count, and
minimize/restore behaved as before; a layout dump also confirmed V0-D and
the six buttons. This completes the toolchain regression, without adding
V0.5 features.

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

This regression moved the saved `default` scheme into `.sign/sign-config.json5`
and removed inline signing configuration from the local build profile.
The existing valid certificate/key/profile were retained; no new signing
identity was required. CLI signing with this single configuration passed.
DevEco Studio 26.0.1.450 initializes this checkbox as unchecked when saved
signing material exists; the persisted scheme remains usable by CLI builds.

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
& $hdc -t $targetId shell "aa start -b dev.openvoice.pc -a EntryAbility"
& $hdc -t $targetId shell "hilog -x -T OpenVoiceV0"
& $hdc -t $targetId shell "bm dump -n dev.openvoice.pc"
```

Require `install bundle successfully` and `start ability successfully`.
Check the installed version, visible build label, all six buttons, notices
and counter, then minimize/restore the window. Startup logs contain the
build label with `onCreate`, `onWindowStageCreate`, `onForeground` and
`content loaded`. Click logs contain button names and counts. Minimizing a
PC window does not necessarily trigger UIAbility `onBackground`.

For an explicit stop/restart, use
`& $hdc -t $targetId shell "aa force-stop dev.openvoice.pc"`, followed by
the same start command. For continuous log capture,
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

References: [toolchain versions](https://developer.huawei.com/consumer/cn/doc/harmonyos-releases/deveco-studio-new-features-2601),
[automatic signing](https://developer.huawei.com/consumer/en/doc/HarmonyOS-Guides/ide-signing-auto/),
[command-line build](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-command-line-building-app),
[HDC](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/hdc/).

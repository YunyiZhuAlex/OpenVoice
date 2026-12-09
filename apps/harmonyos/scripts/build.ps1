param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$DevEcoHome
)

$ErrorActionPreference = 'Stop'
$projectDirectory = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath (Join-Path $projectDirectory 'build-profile.json5'))) {
    throw 'Missing local build-profile.json5. Copy build-profile.template.json5 to build-profile.json5, then configure IDE signing if needed.'
}
$node = Join-Path $DevEcoHome 'tools\node\node.exe'
$ohpm = Join-Path $DevEcoHome 'tools\ohpm\bin\ohpm.bat'
$hvigor = Join-Path $DevEcoHome 'tools\hvigor\bin\hvigorw.js'
$javaHome = Join-Path $DevEcoHome 'jbr'
$sdkHome = Join-Path $DevEcoHome 'sdk'
foreach ($requiredPath in @($node, $ohpm, $hvigor, "$javaHome\bin\java.exe", "$sdkHome\default\sdk-pkg.json")) {
    if (-not (Test-Path -LiteralPath $requiredPath)) {
        throw "Missing DevEco tool or SDK: $requiredPath"
    }
}

$previousPath = $env:Path
$previousJavaHome = $env:JAVA_HOME
$previousNodeHome = $env:NODE_HOME
$previousSdkHome = $env:DEVECO_SDK_HOME
Push-Location $projectDirectory
try {
    $env:JAVA_HOME = $javaHome
    $env:NODE_HOME = Split-Path -Parent $node
    $env:DEVECO_SDK_HOME = $sdkHome
    $env:Path = "$env:NODE_HOME;$javaHome\bin;$previousPath"

    & $ohpm install --all
    if ($LASTEXITCODE -ne 0) { throw "OHPM failed with exit code $LASTEXITCODE" }

    & $node $hvigor assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
    if ($LASTEXITCODE -ne 0) { throw "Hvigor failed with exit code $LASTEXITCODE" }

    $outputDirectory = Join-Path (Get-Location).Path 'entry\build\default\outputs\default'
    $packages = @(Get-ChildItem -LiteralPath $outputDirectory -Filter '*.hap')
    if ($packages.Count -eq 0) { throw 'Build completed without a HAP output.' }
    $packages | Select-Object FullName, Length
} finally {
    Pop-Location
    $env:Path = $previousPath
    $env:JAVA_HOME = $previousJavaHome
    $env:NODE_HOME = $previousNodeHome
    $env:DEVECO_SDK_HOME = $previousSdkHome
}

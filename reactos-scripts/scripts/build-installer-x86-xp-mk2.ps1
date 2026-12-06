# SnipeBrowser - one-shot XP-MK2 x86 packager: runtime payload -> portable zip -> setup.exe.
#
# XP-MK2 experiment (code tag: xp-mk2). Drives out\package\xp-mk2\Snipe and installer\snipe-x86-xp-mk2.iss.
#
# 1. Runs package-snipe-x86-xp-mk2-patched.ps1 (PE import rewrite -> wrappers,
#    then assembles out\package\xp-mk2\Snipe + portable zip). NEVER call the
#    bare package-snipe-x86-xp-mk2.ps1 here: after a patched pack it restores
#    the build tree to unpatched binaries, and a second unpatched pack would ship
#    KERNEL32.dll imports that crash on Vista (K32GetMappedFileNameW missing).
# 2. Compiles installer\snipe-x86-xp-mk2.iss with Inno Setup 5.6.1 ONLY
#    (IS6 setup.exe refuses XP; XP-MK2 SKU also ships IS5 for NT 6.0 hosts)
#
# Usage:
#   .\scripts\windows\build-installer-x86-xp-mk2.ps1
#   .\scripts\windows\build-installer-x86-xp-mk2.ps1 -SkipPackage   # reuse existing vista payload
#   .\scripts\windows\build-installer-x86-xp-mk2.ps1 -NameSuffix xp-mk2b

[CmdletBinding()]
param(
    [switch]$SkipPackage,
    [string]$NameSuffix = "xp-mk2"
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-xp-mk2.ps1"

$version = $Script:ChromiumVersion

if (-not $SkipPackage) {
    Write-Host "=== Assembling XP-MK2 x86 payload (with wrapper import patch) ===" -ForegroundColor Cyan
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "package-snipe-x86-xp-mk2-patched.ps1")
    if ($LASTEXITCODE -ne 0) { throw "package-snipe-x86-xp-mk2-patched.ps1 failed (exit $LASTEXITCODE)" }
}

$iscc = Join-Path $Script:InnoSetup5Dir "ISCC.exe"
if (-not (Test-Path $iscc)) {
    Write-Host "Inno Setup 5 not found; running setup-inno5-xp-mk2.ps1 ..." -ForegroundColor Yellow
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "setup-inno5-xp-mk2.ps1")
    if ($LASTEXITCODE -ne 0) { throw "setup-inno5-xp-mk2.ps1 failed (exit $LASTEXITCODE)" }
    $iscc = Join-Path $Script:InnoSetup5Dir "ISCC.exe"
}
if (-not (Test-Path $iscc)) {
    throw "Inno Setup 5 ISCC.exe not found at $iscc (XP-MK2 SKU requires IS 5.6.1, not IS6)"
}

$iss = Join-Path $Script:SnipeRoot "installer\snipe-x86-xp-mk2.iss"
if (-not (Test-Path $iss)) { throw "Missing installer script: $iss" }

$payloadDir = Join-Path $Script:ChromiumSrc "out\package\xp-mk2\Snipe"
$outputDir  = Join-Path $Script:ChromiumSrc "out\package"
if (-not (Test-Path $payloadDir)) {
    throw "Payload not found: $payloadDir. Run without -SkipPackage (or package-snipe-x86-xp-mk2.ps1) first."
}
if (-not (Test-Path (Join-Path $payloadDir "Snipe.exe"))) {
    throw "Payload missing Snipe.exe - run package-snipe-x86-xp-mk2-patched.ps1"
}

# Hard gate: Vista dies on K32GetMappedFileNameW if KERNEL32 was not rewritten to pwrp_k32.
$gateExe = Join-Path $payloadDir "Snipe.exe"
$gateDll = Join-Path $payloadDir "$version\chrome.dll"
foreach ($gate in @($gateExe, $gateDll)) {
    if (-not (Test-Path $gate)) { throw "Payload missing for import gate: $gate" }
    $gateText = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($gate))
    $pwrp = ([regex]::Matches($gateText, 'pwrp_k32\.dll')).Count
    if ($pwrp -lt 1) {
        throw @"
Payload $($gate) has no pwrp_k32.dll import rewrite.
Refusing to build installer (XP would hit K32GetMappedFileNameW / KERNEL32.dll).
Re-run without -SkipPackage so package-snipe-x86-xp-mk2-patched.ps1 runs.
"@
    }
}
Write-Host "  Import gate OK: Snipe.exe + chrome.dll reference pwrp_k32.dll" -ForegroundColor Green

Write-Host "=== Compiling XP-MK2 x86 installer (Inno Setup 5) ===" -ForegroundColor Cyan
Write-Host "  iscc   : $iscc"
Write-Host "  script : $iss"
Write-Host "  payload: $payloadDir"
Write-Host "  version: $version"
Write-Host "  suffix : $NameSuffix"

& $iscc "/DSnipeVersion=$version" "/DPayloadDir=$payloadDir" "/DOutputDir=$outputDir" "/DNameSuffix=$NameSuffix" $iss
if ($LASTEXITCODE -ne 0) { throw "iscc failed (exit $LASTEXITCODE)" }

$setup = Join-Path $Script:ChromiumSrc "out\package\SnipeBrowser-$version-win-x86-$NameSuffix-setup.exe"
if (Test-Path $setup) {
    $mb = (Get-Item $setup).Length / 1MB
    Write-Host ("`nInstaller: {0} ({1:N1} MB)" -f $setup, $mb) -ForegroundColor Green
} else {
    Write-Warning "iscc reported success but setup exe not found at expected path: $setup"
}

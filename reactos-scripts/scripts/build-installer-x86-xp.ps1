# SnipeBrowser - x86 installer for Windows XP / Server 2003.
#
# LEGACY (C:\chromium\src + OCA). Prefer XP-MK2 on Supermium 144:
#   .\scripts\windows\build-installer-x86-xp-mk2.ps1   (code tag: xp-mk2)
#
# Uses Inno Setup 5.6.1 (NOT 6) so the compiled setup.exe runs on XP.
# Packages snipe-xp.cmd + optional bundled ocadll\ One-Core-API DLLs.
#
# For the WinXP/2600 User-Agent marker, build the browser with:
#   .\scripts\windows\build-x86.ps1 -OsMarker "WinXP/2600"
# (OCA kernel spoof reports Win10; runtime detection cannot tag XP without this.)
#
# Usage:
#   .\scripts\windows\build-installer-x86-xp.ps1
#   .\scripts\windows\build-installer-x86-xp.ps1 -SkipPackage -Suffix win7bc27

[CmdletBinding()]
param(
    [string]$Suffix = "",
    [switch]$SkipPackage
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-win.ps1"

$version = $Script:ChromiumVersion

if (-not $SkipPackage) {
    Write-Host "=== Ensuring bundled One-Core-API DLLs ===" -ForegroundColor Cyan
    if (-not (Test-Path $Script:SnipeOcaDllDir) -or -not (Get-ChildItem $Script:SnipeOcaDllDir -File -ErrorAction SilentlyContinue)) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "setup-oca.ps1")
        if ($LASTEXITCODE -ne 0) { throw "setup-oca.ps1 failed (exit $LASTEXITCODE)" }
    }

    Write-Host "=== Assembling x86 XP payload ===" -ForegroundColor Cyan
    $packArgs = @{}
    if ($Suffix) { $packArgs["Suffix"] = $Suffix }
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "package-snipe-x86-xp.ps1") @packArgs
    if ($LASTEXITCODE -ne 0) { throw "package-snipe-x86-xp.ps1 failed (exit $LASTEXITCODE)" }
}

$sfx = if ($Suffix) { "-$Suffix" } else { "" }

$iscc = Join-Path $Script:InnoSetup5Dir "ISCC.exe"
if (-not (Test-Path $iscc)) {
    Write-Host "Inno Setup 5 not found; installing ..." -ForegroundColor Yellow
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "setup-inno5.ps1")
    if ($LASTEXITCODE -ne 0) { throw "setup-inno5.ps1 failed (exit $LASTEXITCODE)" }
    $iscc = Join-Path $Script:InnoSetup5Dir "ISCC.exe"
}
if (-not (Test-Path $iscc)) {
    throw "Inno Setup 5 ISCC.exe not found at $iscc"
}

$iss = Join-Path $Script:SnipeRoot "installer\snipe-x86-xp.iss"
if (-not (Test-Path $iss)) { throw "Missing installer script: $iss" }

$payloadDir = Join-Path $Script:ChromiumSrc "out\package\x86\Snipe"
$outputDir  = Join-Path $Script:ChromiumSrc "out\package"
if (-not (Test-Path $payloadDir)) {
    throw "Payload not found: $payloadDir. Run without -SkipPackage first."
}
if (-not (Test-Path (Join-Path $payloadDir "snipe-xp.cmd"))) {
    throw "Payload missing snipe-xp.cmd - run package-snipe-x86-xp.ps1"
}

$ocaDefine = ""
if (Test-Path $Script:SnipeOcaDllDir) {
    $ocaDefine = "/DOcaDllDir=$($Script:SnipeOcaDllDir)"
}

Write-Host "=== Compiling XP installer (Inno Setup 5) ===" -ForegroundColor Cyan
Write-Host "  iscc   : $iscc"
Write-Host "  script : $iss"
Write-Host "  payload: $payloadDir"
Write-Host "  version: $version"
if ($ocaDefine) { Write-Host "  ocadll : $($Script:SnipeOcaDllDir)" }

$isccArgs = @(
    "/DSnipeVersion=$version",
    "/DPayloadDir=$payloadDir",
    "/DOutputDir=$outputDir",
    "/DNameSuffix=$Suffix",
    $iss
)
if ($ocaDefine) { $isccArgs = @($ocaDefine) + $isccArgs }

& $iscc @isccArgs
if ($LASTEXITCODE -ne 0) { throw "iscc failed (exit $LASTEXITCODE)" }

$setup = Join-Path $outputDir "SnipeBrowser-$version-win-x86$sfx-xp-setup.exe"
if (-not (Test-Path $setup) -and $Suffix -eq "") {
    $setup = Join-Path $outputDir "SnipeBrowser-$version-win-x86-xp-setup.exe"
}
if (Test-Path $setup) {
    $mb = (Get-Item $setup).Length / 1MB
    Write-Host ("`nXP installer: {0} ({1:N1} MB)" -f $setup, $mb) -ForegroundColor Green
} else {
    Write-Warning "iscc reported success but setup exe not found at expected path."
}

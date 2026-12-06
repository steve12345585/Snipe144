# SnipeBrowser - full XP SKU build + installer for deployment.
#
# LEGACY (C:\chromium\src + OCA). Prefer XP-MK2 on Supermium 144:
#   .\scripts\windows\build-deploy-x86-xp-mk2.ps1   (code tag: xp-mk2)
#
#   1. Bundle One-Core-API DLLs (ocadll)
#   2. gn gen out\Win32 with flags\args-x86-xp.gn (WinXP/2600 marker)
#   3. autoninja chrome
#   4. Package + Inno Setup 5 XP installer
#
# Usage:
#   .\scripts\windows\build-deploy-x86-xp.ps1
#   .\scripts\windows\build-deploy-x86-xp.ps1 -SkipBuild   # repackage installer only

[CmdletBinding()]
param(
    [switch]$SkipBuild
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-win.ps1"

Write-Host "=== SnipeBrowser XP deploy build ===" -ForegroundColor Cyan

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "setup-oca.ps1")
if ($LASTEXITCODE -ne 0) { throw "setup-oca.ps1 failed (exit $LASTEXITCODE)" }

$nosandbox = Join-Path $PSScriptRoot "apply-snipe-xp-nosandbox-warning-snipe.ps1"
if (Test-Path $nosandbox) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $nosandbox
    if ($LASTEXITCODE -ne 0) { throw "apply-snipe-xp-nosandbox-warning-snipe.ps1 failed (exit $LASTEXITCODE)" }
}

if (-not $SkipBuild) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "build-x86.ps1") -Xp
    if ($LASTEXITCODE -ne 0) { throw "build-x86.ps1 -Xp failed (exit $LASTEXITCODE)" }
}

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "build-installer-x86-xp.ps1")
if ($LASTEXITCODE -ne 0) { throw "build-installer-x86-xp.ps1 failed (exit $LASTEXITCODE)" }

$ver = $Script:ChromiumVersion
$setup = Join-Path $Script:ChromiumSrc "out\package\SnipeBrowser-$ver-win-x86-xp-setup.exe"
$zip   = Join-Path $Script:ChromiumSrc "out\package\SnipeBrowser-$ver-win-x86-xp-portable.zip"

Write-Host "`n=== XP deploy artifacts ===" -ForegroundColor Green
foreach ($p in @($setup, $zip)) {
    if (Test-Path $p) {
        $mb = (Get-Item $p).Length / 1MB
        Write-Host ("  {0} ({1:N1} MB)" -f $p, $mb)
    }
}

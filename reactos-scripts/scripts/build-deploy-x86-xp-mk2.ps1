# SnipeBrowser - full XP-MK2 experiment build + installer (code tag: xp-mk2).
#
#   1. Apply XP-MK2 baked flags (WinXP/2600)
#   2. gn gen out\XpMk2 + ninja chrome + post-build
#   3. Package with progwrp import patch + Inno Setup 5 installer
#
# Usage:
#   .\scripts\windows\build-deploy-x86-xp-mk2.ps1
#   .\scripts\windows\build-deploy-x86-xp-mk2.ps1 -SkipBuild
#   .\scripts\windows\build-deploy-x86-xp-mk2.ps1 -Suffix xp-mk2b

[CmdletBinding()]
param(
    [switch]$SkipBuild,
    [string]$Suffix = "xp-mk2"
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-xp-mk2.ps1"

Write-Host "=== SnipeBrowser XP-MK2 deploy build (tag: $($Script:ExperimentTag)) ===" -ForegroundColor Cyan

if (-not $SkipBuild) {
    Write-Host "=== Applying XP-MK2 baked flags (WinXP/2600) ===" -ForegroundColor Cyan
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "apply-xp-mk2-baked-flags.ps1")
    if ($LASTEXITCODE -ne 0) { throw "apply-xp-mk2-baked-flags.ps1 failed (exit $LASTEXITCODE)" }

    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "build-x86-xp-mk2.ps1")
    if ($LASTEXITCODE -ne 0) { throw "build-x86-xp-mk2.ps1 failed (exit $LASTEXITCODE)" }
}

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "build-installer-x86-xp-mk2.ps1") -NameSuffix $Suffix
if ($LASTEXITCODE -ne 0) { throw "build-installer-x86-xp-mk2.ps1 failed (exit $LASTEXITCODE)" }

$ver = $Script:ChromiumVersion
$setup = Join-Path $Script:ChromiumSrc "out\package\SnipeBrowser-$ver-win-x86-$Suffix-setup.exe"
$zip   = Join-Path $Script:ChromiumSrc "out\package\SnipeBrowser-$ver-win-x86-xp-mk2-portable.zip"

Write-Host "`n=== XP-MK2 deploy artifacts ===" -ForegroundColor Green
foreach ($p in @($setup, $zip)) {
    if (Test-Path $p) {
        $mb = (Get-Item $p).Length / 1MB
        Write-Host ("  {0} ({1:N1} MB)" -f $p, $mb)
    }
}

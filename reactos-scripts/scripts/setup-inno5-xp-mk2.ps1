# SnipeBrowser - install Inno Setup 5.6.1 locally for Vista/XP-compatible installers.
#
# XP-MK2 chain uses this copy so Win10/11 scripts stay out of the call stack.
# Inno Setup 6 produces setup.exe that refuses to run on Windows XP.
# IS 5.6.1 is the last release whose compiled installers run on XP/2003/Vista.
#
# Installs to: <repo>\tools\inno-setup-5\
#
# Usage:
#   .\scripts\windows\setup-inno5-xp-mk2.ps1

[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-xp-mk2.ps1"

$dest = $Script:InnoSetup5Dir
$iscc = Join-Path $dest "ISCC.exe"
if (Test-Path $iscc) {
    Write-Host "Inno Setup 5 already present: $iscc" -ForegroundColor Green
    exit 0
}

$tools = Split-Path $dest -Parent
New-Item -ItemType Directory -Force -Path $tools | Out-Null

$installer = Join-Path $env:TEMP "innosetup-5.6.1-unicode.exe"
$url = "https://files.jrsoftware.org/is/5/innosetup-5.6.1-unicode.exe"

Write-Host "Downloading Inno Setup 5.6.1 ..." -ForegroundColor Cyan
Write-Host "  $url"
Invoke-WebRequest -Uri $url -OutFile $installer -UseBasicParsing

Write-Host "Installing to $dest ..." -ForegroundColor Cyan
$proc = Start-Process -FilePath $installer -ArgumentList @(
    "/VERYSILENT",
    "/SUPPRESSMSGBOXES",
    "/NORESTART",
    "/DIR=`"$dest`""
) -Wait -PassThru
if ($proc.ExitCode -ne 0) {
    throw "Inno Setup 5 installer failed (exit $($proc.ExitCode))"
}
if (-not (Test-Path $iscc)) {
    throw "Expected ISCC.exe not found after install: $iscc"
}

Write-Host "Inno Setup 5 ready: $iscc" -ForegroundColor Green

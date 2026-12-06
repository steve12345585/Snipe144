# SnipeBrowser - post-build branding step (XP-MK2 / xp-mk2)
#
# Build chrome.exe as Chromium expects, then copy to Snipe.exe.
#
#   .\scripts\windows\post-build-xp-mk2.ps1

[CmdletBinding()]
param(
    [string]$ChromeSrc = "",
    [string]$OutDir   = "out\XpMk2",
    [switch]$Verify
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-xp-mk2.ps1"
if ($ChromeSrc) { $Script:ChromiumSrc = (Resolve-Path $ChromeSrc).Path }

$out = Join-Path $Script:ChromiumSrc $OutDir
if (-not (Test-Path $out)) { throw "Build output not found: $out" }

$chromeExe = Join-Path $out "chrome.exe"
if (-not (Test-Path $chromeExe)) {
    throw "chrome.exe not found in $out - build did not complete?"
}

$snipeExe = Join-Path $out "Snipe.exe"
Copy-Item -Force $chromeExe $snipeExe
Write-Host "Copied chrome.exe -> Snipe.exe" -ForegroundColor Green

if ($Verify) {
    foreach ($p in @($chromeExe, $snipeExe)) {
        if (Test-Path $p) {
            $info = Get-Item $p
            Write-Host ("  {0,-32} {1,12:N0} bytes  {2}" -f $info.Name, $info.Length, $info.LastWriteTime)
        }
    }
}

Write-Host "`nDistribution binary: $snipeExe" -ForegroundColor Cyan
Write-Host "Experiment tag: $($Script:ExperimentTag)  marker: WinXP/2600"

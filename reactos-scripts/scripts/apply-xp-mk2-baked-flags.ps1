# Bake XP-MK2 flags into chrome_main_delegate for WinXP/2600 marker.
# Experiment code tag: xp-mk2
#
#   .\scripts\windows\apply-xp-mk2-baked-flags.ps1
# Then: gn gen out\XpMk2 ; ninja -C out\XpMk2 chrome

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-xp-mk2.ps1"

$python = $null
foreach ($candidate in @(
        (Get-Command python -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source),
        "C:\chromium\depot_tools\python3.bat",
        "C:\depot_tools\python3.bat"
    )) {
    if ($candidate -and (Test-Path $candidate) -and ($candidate -notmatch 'WindowsApps')) {
        $python = $candidate
        break
    }
}
if (-not $python) { throw "No usable Python found" }

& $python (Join-Path $PSScriptRoot "apply-xp-mk2-baked-flags.py")
if ($LASTEXITCODE -ne 0) { throw "apply-xp-mk2-baked-flags.py failed" }

Write-Host "Next: .\scripts\windows\build-x86-xp-mk2.ps1" -ForegroundColor Cyan

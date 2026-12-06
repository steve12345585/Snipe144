# Verify ReactOS baked --no-sandbox / --disable-gpu are in chrome_main_delegate.
# Usage: .\scripts\apply-reactos-baked-flags.ps1
$ErrorActionPreference = "Stop"
$python = $null
foreach ($c in @(
    "C:\chromium\depot_tools\bootstrap-2@3_11_8_chromium_35_bin\python3\bin\python3.exe",
    "python"
)) {
    if (Get-Command $c -ErrorAction SilentlyContinue) { $python = $c; break }
    if (Test-Path $c) { $python = $c; break }
}
if (-not $python) { throw "python not found" }
& $python (Join-Path $PSScriptRoot "apply-reactos-baked-flags.py")
if ($LASTEXITCODE -ne 0) { throw "apply-reactos-baked-flags.py failed" }

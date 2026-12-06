# SnipeBrowser - patch imports, package portable, restore originals.
#
# Wrapper that:
#   1. Runs patch-supermium-wrapper-imports.py (writes patched files to STAGE)
#   2. Copies STAGE -> BUILD (patched binaries in place)
#   3. Runs package-snipe-x86-xp-mk2.ps1 (picks up patched files)
#   4. Restores BUILD from BACKUP (keeps build tree clean)
#
# Usage:
#   .\scripts\windows\package-snipe-x86-xp-mk2-patched.ps1
#   .\scripts\windows\package-snipe-x86-xp-mk2-patched.ps1 -NoZip

[CmdletBinding()]
param([switch]$NoZip)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-xp-mk2.ps1"

$build  = Join-Path $Script:ChromiumSrc "out\XpMk2"
$stage  = Join-Path $env:TEMP "snipe-xp-mk2-bin"
$backup = Join-Path $env:TEMP "snipe-xp-mk2-bin-backup"

$targets = @("chrome.exe", "Snipe.exe", "chrome.dll", "chrome_elf.dll", "chrome_proxy.exe")

# --- Step 0: ensure Snipe.exe matches current chrome.exe ---
Write-Host "=== Step 0: post-build Snipe.exe ===" -ForegroundColor Cyan
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Script:SnipeRoot "scripts\windows\post-build-xp-mk2.ps1")
if ($LASTEXITCODE -ne 0) { throw "post-build-xp-mk2.ps1 failed" }

# --- Step 1: patch ---
Write-Host "=== Step 1: patching PE imports ===" -ForegroundColor Cyan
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
if (-not $python) { throw "No usable Python found (need depot_tools python3)" }
$env:SNIPE_BUILD_OUT = $build
$env:SNIPE_PATCH_TAG = "xp-mk2"
& $python (Join-Path $Script:SnipeRoot "scripts\windows\patch-supermium-wrapper-imports.py")
if ($LASTEXITCODE -ne 0) { throw "patch-supermium-wrapper-imports.py failed" }

# Verify the stage has pwrp_k32 in Snipe.exe
$snipeStage = Join-Path $stage "Snipe.exe"
if (-not (Test-Path $snipeStage)) { throw "Stage Snipe.exe not found after patch" }
$bytes = [IO.File]::ReadAllBytes($snipeStage)
$text  = [Text.Encoding]::ASCII.GetString($bytes)
if ($text -notmatch 'pwrp_k32') { throw "Patch did not rewrite KERNEL32 in Snipe.exe - check patcher" }
Write-Host "  Patch verified: pwrp_k32.dll present in staged Snipe.exe" -ForegroundColor Green

# --- Step 2: copy stage -> build ---
Write-Host "=== Step 2: copying patched files -> $build ===" -ForegroundColor Cyan
foreach ($f in $targets) {
    $src = Join-Path $stage $f
    $dst = Join-Path $build $f
    if (Test-Path $src) {
        Copy-Item -Force $src $dst
        Write-Host "  -> $f"
    }
}

try {
    # --- Step 3: package ---
    Write-Host "=== Step 3: packaging ===" -ForegroundColor Cyan
    $pkgArgs = @("-NoProfile", "-ExecutionPolicy", "Bypass",
                 "-File", (Join-Path $Script:SnipeRoot "scripts\windows\package-snipe-x86-xp-mk2.ps1"))
    if ($NoZip) { $pkgArgs += "-NoZip" }
    & powershell @pkgArgs
    if ($LASTEXITCODE -ne 0) { throw "package-snipe-x86-xp-mk2.ps1 failed" }

    # --- Verify package has pwrp_k32 ---
    $pkgExe = Join-Path $Script:ChromiumSrc "out\package\xp-mk2\Snipe\Snipe.exe"
    $pkgBytes = [IO.File]::ReadAllBytes($pkgExe)
    $pkgText  = [Text.Encoding]::ASCII.GetString($pkgBytes)
    $k32count = ([regex]::Matches($pkgText, 'KERNEL32\.dll')).Count
    $pwrpcount = ([regex]::Matches($pkgText, 'pwrp_k32\.dll')).Count
    Write-Host ("  Package Snipe.exe: KERNEL32.dll=$k32count  pwrp_k32.dll=$pwrpcount") -ForegroundColor $(if ($k32count -le 2 -and $pwrpcount -ge 1) { 'Green' } else { 'Red' })
    if ($pwrpcount -eq 0) { throw "Packaged Snipe.exe still has no pwrp_k32 - patch did not take" }

} finally {
    # --- Step 4: restore ---
    Write-Host "=== Step 4: restoring build tree ===" -ForegroundColor Cyan
    foreach ($f in $targets) {
        $bak = Join-Path $backup $f
        $dst = Join-Path $build $f
        if (Test-Path $bak) {
            Copy-Item -Force $bak $dst
            Write-Host "  restored $f"
        }
    }
}

$zip = Join-Path $Script:ChromiumSrc "out\package\SnipeBrowser-$($Script:ChromiumVersion)-win-x86-xp-mk2-portable.zip"
if (Test-Path $zip) {
    Write-Host ""
    Write-Host ("DONE  {0}  ({1:N1} MB)" -f $zip, ((Get-Item $zip).Length/1MB)) -ForegroundColor Cyan
}

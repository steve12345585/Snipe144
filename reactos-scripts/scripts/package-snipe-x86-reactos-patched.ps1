# SnipeBrowser - ReactOS portable with PE import rewrite to progwrp wrappers.
#
# The lean zip alone is NOT enough: chrome.exe still imports AcquireSRWLockExclusive
# from KERNEL32. ReactOS kernel32 (NT 5.2) does not export it. Same as XP/Vista:
# rewrite imports to pwrp_k32.dll / p_*.dll, then package.
#
# Usage:
#   .\ReactOS\scripts\package-snipe-x86-reactos-patched.ps1

[CmdletBinding()]
param([switch]$NoZip)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-reactos.ps1"

$build  = Join-Path $Script:ChromiumSrc "out\ReactOS"
$stage  = Join-Path $env:TEMP "snipe-reactos-bin"
$backup = Join-Path $env:TEMP "snipe-reactos-bin-backup"
$targets = @(
    "chrome.exe", "Snipe.exe", "chrome.dll", "chrome_elf.dll", "chrome_proxy.exe",
    "libGLESv2.dll", "libEGL.dll", "vk_swiftshader.dll", "vulkan-1.dll", "d3dcompiler_47.dll"
)

if (-not (Test-Path (Join-Path $build "chrome.exe"))) {
    throw "chrome.exe missing in $build"
}
Copy-Item -Force (Join-Path $build "chrome.exe") (Join-Path $build "Snipe.exe")

$python = $null
foreach ($candidate in @(
        "C:\chromium\depot_tools\python3.bat",
        "C:\depot_tools\python3.bat"
    )) {
    if (Test-Path $candidate) { $python = $candidate; break }
}
if (-not $python) { throw "Need depot_tools python3.bat" }

Write-Host "=== Patch PE imports (KERNEL32 -> pwrp_k32, etc.) ===" -ForegroundColor Cyan
$env:SNIPE_BUILD_OUT = $build
$env:SNIPE_PATCH_TAG = "reactos"
& $python (Join-Path $Script:SnipeRoot "scripts\windows\patch-supermium-wrapper-imports.py")
if ($LASTEXITCODE -ne 0) { throw "patch-supermium-wrapper-imports.py failed" }

$snipeStage = Join-Path $stage "Snipe.exe"
if (-not (Test-Path $snipeStage)) { throw "Stage Snipe.exe missing after patch" }
$bytes = [IO.File]::ReadAllBytes($snipeStage)
$text  = [Text.Encoding]::ASCII.GetString($bytes)
if ($text -notmatch 'pwrp_k32') { throw "Patch did not add pwrp_k32 to Snipe.exe" }
Write-Host "  Patch OK: pwrp_k32 present in staged Snipe.exe" -ForegroundColor Green

$glesStage = Join-Path $stage "libGLESv2.dll"
if (Test-Path $glesStage) {
    $glesText = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($glesStage))
    if ($glesText -notmatch 'pdxg\.dll') {
        throw "Patch did not rewrite dxgi->pdxg on libGLESv2.dll (ANGLE will MISS on ReactOS)"
    }
    Write-Host "  Patch OK: pdxg present in staged libGLESv2.dll" -ForegroundColor Green
} else {
    Write-Warning "libGLESv2.dll not staged - ANGLE may MISS on ReactOS"
}

Write-Host "=== Copy patched binaries into build tree ===" -ForegroundColor Cyan
foreach ($f in $targets) {
    $src = Join-Path $stage $f
    $dst = Join-Path $build $f
    if (Test-Path $src) {
        Copy-Item -Force $src $dst
        Write-Host "  -> $f"
    }
}

try {
    Write-Host "=== Package lean ReactOS zip ===" -ForegroundColor Cyan
    $pkg = Join-Path $PSScriptRoot "package-snipe-x86-reactos.ps1"
    $pkgArgs = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $pkg)
    if ($NoZip) { $pkgArgs += "-NoZip" }
    & powershell @pkgArgs
    if ($LASTEXITCODE -ne 0) { throw "package-snipe-x86-reactos.ps1 failed" }

    $pkgExe = Join-Path $Script:ChromiumSrc "out\package\reactos\Snipe\Snipe.exe"
    $pkgText = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($pkgExe))
    $pwrp = ([regex]::Matches($pkgText, 'pwrp_k32\.dll')).Count
    Write-Host ("  Packaged Snipe.exe pwrp_k32 hits: {0}" -f $pwrp) -ForegroundColor $(if ($pwrp -ge 1) { 'Green' } else { 'Red' })
    if ($pwrp -lt 1) { throw "Packaged Snipe.exe still missing pwrp_k32" }
} finally {
    Write-Host "=== Restore unpatched build tree ===" -ForegroundColor Cyan
    foreach ($f in $targets) {
        $bak = Join-Path $backup $f
        $dst = Join-Path $build $f
        if (Test-Path $bak) {
            Copy-Item -Force $bak $dst
            Write-Host "  restored $f"
        }
    }
}

$zip = $null
if ($Script:LastReactosZipPath -and (Test-Path $Script:LastReactosZipPath)) {
    $zip = $Script:LastReactosZipPath
} else {
    $distDir = Join-Path $Script:ReactOSRoot "dist"
    $zip = Get-ChildItem -LiteralPath $distDir -File `
        -Filter "SnipeBrowser-$($Script:ChromiumVersion)-win-x86-reactos-RC*-portable.zip" `
        -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1 -ExpandProperty FullName
}
if ($zip -and (Test-Path $zip)) {
    Write-Host ""
    $mb = [math]::Round((Get-Item $zip).Length / 1MB, 1)
    Write-Host ("DONE  {0}  ({1} MB)" -f $zip, $mb) -ForegroundColor Cyan
    Write-Host "Logo: Snipe radar ICO embedded in chrome.exe (chromium.ico theme)."
}

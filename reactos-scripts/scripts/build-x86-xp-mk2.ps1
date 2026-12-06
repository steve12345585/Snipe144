# SnipeBrowser - configure and build XP-MK2 (experiment tag: xp-mk2).
#
# Same C:\supermium\src tree as Vista; separate out\XpMk2 with
# snipe_forced_os_marker = "WinXP/2600" from flags\args-x86-xp-mk2.gn.
#
# Usage:
#   .\scripts\windows\build-x86-xp-mk2.ps1
#   .\scripts\windows\build-x86-xp-mk2.ps1 -GenOnly
#   .\scripts\windows\build-x86-xp-mk2.ps1 -SkipGen

[CmdletBinding()]
param(
    [string]$ChromeSrc = "",
    [string]$OutDir    = "out\XpMk2",
    [switch]$GenOnly,
    [switch]$SkipGen
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-xp-mk2.ps1"
if ($ChromeSrc) { $Script:ChromiumSrc = (Resolve-Path $ChromeSrc).Path }

$out = Join-Path $Script:ChromiumSrc $OutDir
$argsGn = Join-Path $out "args.gn"

if (Test-Path $Script:DepotTools) {
    $env:Path = "$($Script:DepotTools);" + $env:Path
}
$env:DEPOT_TOOLS_WIN_TOOLCHAIN = "0"

function Ensure-X86DebuggerDlls {
    $destDir = 'C:\Program Files (x86)\Windows Kits\10\Debuggers\x86'
    $dbghelp = Join-Path $destDir 'dbghelp.dll'
    if (Test-Path $dbghelp) { return }
    $src = 'C:\Windows\SysWOW64\dbghelp.dll'
    if (-not (Test-Path $src)) {
        throw "x86 dbghelp.dll missing. Install Windows 10 SDK Debugging Tools, or ensure SysWOW64\dbghelp.dll exists."
    }
    New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    Copy-Item -Force $src $dbghelp
    $dbgcore = 'C:\Windows\SysWOW64\dbgcore.dll'
    if (Test-Path $dbgcore) { Copy-Item -Force $dbgcore (Join-Path $destDir 'dbgcore.dll') }
    Write-Host "Seeded x86 Debugging Tools DLLs into Windows Kits (from SysWOW64)" -ForegroundColor Yellow
}

if (-not $SkipGen) {
    Ensure-X86DebuggerDlls
    if (-not (Test-Path $Script:SnipeFlagsGnX86)) {
        throw "Missing $($Script:SnipeFlagsGnX86)"
    }
    New-Item -ItemType Directory -Force -Path $out | Out-Null
    Copy-Item -Force $Script:SnipeFlagsGnX86 $argsGn
    Write-Host "Copied flags\args-x86-xp-mk2.gn -> $OutDir\args.gn" -ForegroundColor Green

    Push-Location $Script:ChromiumSrc
    try {
        Write-Host "gn gen $OutDir ..." -ForegroundColor Cyan
        & gn gen $OutDir
        if ($LASTEXITCODE -ne 0) { throw "gn gen failed (exit $LASTEXITCODE)" }
    } finally {
        Pop-Location
    }
}

if ($GenOnly) {
    Write-Host "Gen only; skipping autoninja." -ForegroundColor Yellow
    exit 0
}

Get-Process -Name Snipe,chrome -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 2

$log = Join-Path $Script:SnipeRoot "staging\build-x86-xp-mk2.log"
New-Item -ItemType Directory -Force -Path (Split-Path $log -Parent) | Out-Null

Push-Location $Script:ChromiumSrc
try {
    Write-Host "ninja -C $OutDir -j 4 chrome  (log: $log)" -ForegroundColor Cyan
    $ninja = Join-Path $Script:ChromiumSrc "third_party\ninja\ninja.exe"
    if (-not (Test-Path $ninja)) { $ninja = "ninja" }
    # ui/gfx -> chrome_paths.h -> widevine buildflags.h; cold XpMk2 builds can race
    # that gen header. Ensure it exists before the big chrome graph.
    & $ninja -C $OutDir third_party/widevine/cdm:buildflags
    if ($LASTEXITCODE -ne 0) { throw "ninja widevine buildflags failed (exit $LASTEXITCODE)" }
    & $ninja -C $OutDir -j 4 chrome 2>&1 | Tee-Object -FilePath $log
    if ($LASTEXITCODE -ne 0) { throw "ninja failed (exit $LASTEXITCODE)" }
} finally {
    Pop-Location
}

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "post-build-xp-mk2.ps1") -OutDir $OutDir -Verify
Write-Host "`nXP-MK2 x86 build complete: $(Join-Path $out 'Snipe.exe')" -ForegroundColor Green

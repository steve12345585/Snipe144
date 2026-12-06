# SnipeBrowser - ReactOS x86 first build (data-gathering OK to fail).
#
# 1) Minimal UA GN wiring (snipe_args.gni)
# 2) ReactOS apply scripts (subsystem / ipc / crumbs / stubs)
# 3) gn gen out\ReactOS + ninja chrome
#
# Usage:
#   .\ReactOS\scripts\build-x86-reactos.ps1
#   .\ReactOS\scripts\build-x86-reactos.ps1 -GenOnly
#   .\ReactOS\scripts\build-x86-reactos.ps1 -SkipApply -SkipGen

[CmdletBinding()]
param(
    [string]$OutDir = "out\ReactOS",
    [switch]$GenOnly,
    [switch]$SkipGen,
    [switch]$SkipApply,
    [int]$Jobs = 4
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-reactos.ps1"

$out = Join-Path $Script:ChromiumSrc $OutDir
$argsGn = Join-Path $out "args.gn"
$log = Join-Path $Script:ReactOSRoot "staging\build-x86-reactos.log"

if (Test-Path $Script:DepotTools) {
    $env:Path = "$($Script:DepotTools);" + $env:Path
}
$env:DEPOT_TOOLS_WIN_TOOLCHAIN = "0"
if (-not $env:vs2022_install) {
    $env:vs2022_install = [Environment]::GetEnvironmentVariable('vs2022_install', 'User')
}

function Ensure-X86DebuggerDlls {
    $destDir = 'C:\Program Files (x86)\Windows Kits\10\Debuggers\x86'
    $dbghelp = Join-Path $destDir 'dbghelp.dll'
    if (Test-Path $dbghelp) { return }
    $src = 'C:\Windows\SysWOW64\dbghelp.dll'
    if (-not (Test-Path $src)) {
        Write-Warning "x86 dbghelp.dll missing - continuing anyway"
        return
    }
    try {
        New-Item -ItemType Directory -Force -Path $destDir -ErrorAction Stop | Out-Null
        Copy-Item -Force $src $dbghelp -ErrorAction Stop
        $dbgcore = 'C:\Windows\SysWOW64\dbgcore.dll'
        if (Test-Path $dbgcore) { Copy-Item -Force $dbgcore (Join-Path $destDir 'dbgcore.dll') -ErrorAction SilentlyContinue }
        Write-Host "Seeded x86 dbghelp into Windows Kits" -ForegroundColor Yellow
    } catch {
        Write-Warning "Could not seed Debuggers\x86 (need admin?). Continuing: $($_.Exception.Message)"
    }
}

function Ensure-SnipeArgsGni {
    $embedder = Join-Path $Script:ChromiumSrc "components\embedder_support"
    $argsSrc = Join-Path $Script:SnipeRoot "patches\snipe_args.gni"
    $argsDst = Join-Path $embedder "snipe_args.gni"
    $buildGn = Join-Path $embedder "BUILD.gn"
    if (-not (Test-Path $argsSrc)) { throw "Missing $argsSrc" }
    Copy-Item -Force $argsSrc $argsDst
    Write-Host "Installed $argsDst"

    $gn = Get-Content -LiteralPath $buildGn -Raw
    if ($gn -notmatch 'snipe_args\.gni') {
        $importAnchor = 'import("//device/vr/buildflags/buildflags.gni")'
        if ($gn -notmatch [regex]::Escape($importAnchor)) {
            # fallback: first import line
            if ($gn -match '(?m)^(import\("[^"]+"\))') {
                $importAnchor = $Matches[1]
            } else {
                throw "BUILD.gn: no import anchor for snipe_args.gni"
            }
        }
        $gn = $gn.Replace($importAnchor, "$importAnchor`nimport(`"//components/embedder_support/snipe_args.gni`")")
        Write-Host "BUILD.gn: imported snipe_args.gni"
    }
    if ($gn -notmatch 'SNIPE_FORCED_OS_MARKER_VALUE') {
        $uaLib = @'
static_library("user_agent") {
  sources = [
    "user_agent_utils.cc",
    "user_agent_utils.h",
  ]

  deps = [
'@
        $uaLibNew = @'
static_library("user_agent") {
  sources = [
    "user_agent_utils.cc",
    "user_agent_utils.h",
  ]

  if (snipe_forced_os_marker != "") {
    defines = [
      "SNIPE_FORCED_OS_MARKER",
      "SNIPE_FORCED_OS_MARKER_VALUE=\"" + snipe_forced_os_marker + "\"",
    ]
  }

  deps = [
'@
        if ($gn -notmatch [regex]::Escape($uaLib.Trim())) {
            Write-Warning "user_agent library anchor not found - marker defines skipped (gn arg still declared)"
        } else {
            $gn = $gn.Replace($uaLib, $uaLibNew)
            Write-Host "BUILD.gn: forced OS marker defines wired"
        }
    }
    Set-Content -LiteralPath $buildGn -Value $gn -NoNewline
}

Write-Host "ReactOS build"
Write-Host "  Src: $($Script:ChromiumSrc)"
Write-Host "  Out: $OutDir"
Write-Host "  Flags: $($Script:SnipeFlagsGnX86)"

if (-not $SkipApply) {
    Ensure-SnipeArgsGni
    $applies = @(
        "apply-reactos-subsystem-5.02.ps1",
        "apply-reactos-ipc-sync.ps1",
        "apply-reactos-breadcrumbs.ps1",
        "apply-reactos-win32-stubs.ps1",
        "apply-reactos-baked-flags.ps1"
    )
    # Also restore SB pref registration (ungoogled strips it → PrefService CHECK).
    $sbPrefs = Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) "scripts\windows\apply-safe-browsing-prefs-stub-snipe.ps1"
    if (-not (Test-Path $sbPrefs)) {
        $sbPrefs = Join-Path $PSScriptRoot "..\..\scripts\windows\apply-safe-browsing-prefs-stub-snipe.ps1"
    }
    # Prefer verifying the call is present rather than re-running config.ps1 path.
    $browserPrefs = Join-Path $Script:ChromiumSrc "chrome\browser\prefs\browser_prefs.cc"
    if (-not (Select-String -Path $browserPrefs -Pattern 'safe_browsing::RegisterProfilePrefs\(registry\)' -Quiet)) {
        Write-Warning "safe_browsing::RegisterProfilePrefs missing from browser_prefs.cc - apply manually (see scripts/windows/apply-safe-browsing-prefs-stub-snipe.ps1)"
    } else {
        Write-Host "OK: safe_browsing::RegisterProfilePrefs present"
    }
    foreach ($a in $applies) {
        $p = Join-Path $PSScriptRoot $a
        Write-Host "Apply: $a" -ForegroundColor Cyan
        & powershell -NoProfile -ExecutionPolicy Bypass -File $p -ChromiumSrc $Script:ChromiumSrc
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "$a exited $LASTEXITCODE - continuing (data-gathering build)"
        }
    }
}

if (-not $SkipGen) {
    Ensure-X86DebuggerDlls
    if (-not (Test-Path $Script:SnipeFlagsGnX86)) {
        throw "Missing $($Script:SnipeFlagsGnX86)"
    }
    New-Item -ItemType Directory -Force -Path $out | Out-Null
    Copy-Item -Force $Script:SnipeFlagsGnX86 $argsGn
    Write-Host "Copied args -> $argsGn" -ForegroundColor Green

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
    Write-Host "Gen only; skipping ninja." -ForegroundColor Yellow
    exit 0
}

New-Item -ItemType Directory -Force -Path (Split-Path $log -Parent) | Out-Null
Push-Location $Script:ChromiumSrc
try {
    Write-Host "ninja -C $OutDir -j $Jobs chrome  (log: $log)" -ForegroundColor Cyan
    $ninja = Join-Path $Script:ChromiumSrc "third_party\ninja\ninja.exe"
    if (-not (Test-Path $ninja)) { $ninja = "ninja" }
    if (Test-Path (Join-Path $Script:ChromiumSrc "third_party\widevine\cdm")) {
        & $ninja -C $OutDir third_party/widevine/cdm:buildflags 2>&1 | Tee-Object -FilePath $log
    }
    & $ninja -C $OutDir -j $Jobs chrome 2>&1 | Tee-Object -FilePath $log -Append
    if ($LASTEXITCODE -ne 0) { throw "ninja failed (exit $LASTEXITCODE)" }
} finally {
    Pop-Location
}

Write-Host "ReactOS build finished: $(Join-Path $out 'chrome.exe')" -ForegroundColor Green

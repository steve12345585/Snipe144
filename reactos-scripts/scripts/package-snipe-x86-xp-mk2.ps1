# SnipeBrowser - assemble redistributable runtime payload + portable .zip (XP-MK2 x86).
#
# XP-MK2 experiment (code tag: xp-mk2). Sources from out\XpMk2, stages into out\package\xp-mk2\Snipe
# so it never clobbers the Win10/11 x86 or x64 payloads.
#
# The same staged tree is consumed by installer\snipe-x86-xp-mk2.iss.
#
# Run after build-x86-xp-mk2.ps1 + post-build-xp-mk2.ps1 (needs Snipe.exe in out\XpMk2).
#
# Usage:
#   .\scripts\windows\package-snipe-x86-xp-mk2.ps1
#   .\scripts\windows\package-snipe-x86-xp-mk2.ps1 -NoZip

[CmdletBinding()]
param(
    [string]$ChromeSrc = "",
    [string]$OutDir    = "out\XpMk2",
    [switch]$NoZip
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-xp-mk2.ps1"
if ($ChromeSrc) { $Script:ChromiumSrc = (Resolve-Path $ChromeSrc).Path }

$build = Join-Path $Script:ChromiumSrc $OutDir
if (-not (Test-Path $build)) { throw "Build output not found: $build (run build-x86-xp-mk2.ps1 first)" }

$snipeExe = Join-Path $build "Snipe.exe"
if (-not (Test-Path $snipeExe)) {
    throw "Snipe.exe not found in $build. Run scripts\windows\post-build-xp-mk2.ps1 -OutDir $OutDir first."
}

$version = $Script:ChromiumVersion
# Separate XP-MK2 staging root so Win10/11 payloads are left intact.
# The folder inside the zip / installer stays "Snipe" to match the installed product.
$payload = Join-Path $Script:ChromiumSrc "out\package\xp-mk2\Snipe"

Write-Host "Packaging SnipeBrowser $version (XP-MK2 x86)" -ForegroundColor Cyan
Write-Host "  source : $build"
Write-Host "  payload: $payload"

# Clean payload dir
if (Test-Path $payload) { Remove-Item -Recurse -Force $payload }
New-Item -ItemType Directory -Force -Path $payload | Out-Null

# Chrome's install layout: the launcher (+ proxy) live at the root, and EVERYTHING
# else lives in a <version>\ subfolder. The launcher manifest declares a side-by-side
# dependency on a private assembly named "<version>", whose manifest
# (<version>\<version>.manifest) maps the assembly to chrome_elf.dll. Without this
# versioned layout, CreateProcess fails to build the activation context and aborts
# with ERROR_SXS_CANT_GEN_ACTCTX (14001) before any DLL loads. So we MUST reproduce
# the versioned layout (same requirement as x64).
$verDir = Join-Path $payload $version
New-Item -ItemType Directory -Force -Path $verDir | Out-Null

# --- Root files (next to the version dir): launcher + proxy only ---
# chrome.exe is copied from Snipe.exe so users can also launch with the standard name.
$rootRequired = @("Snipe.exe")
$rootOptional = @("chrome_proxy.exe")

# --- Versioned files (must exist) ---
$verRequired = @(
    "chrome.dll",
    "chrome_elf.dll",
    "icudtl.dat",
    "snapshot_blob.bin",
    "v8_context_snapshot.bin",
    "chrome_100_percent.pak",
    "chrome_200_percent.pak",
    "resources.pak",
    "libEGL.dll",
    "libGLESv2.dll",
    "vk_swiftshader.dll",
    "vk_swiftshader_icd.json",
    "vulkan-1.dll",
    "d3dcompiler_47.dll"
)

# --- Versioned files (copy if present; not fatal if a given build omits them) ---
# Note: vcruntime140_1.dll is x64/ARM64-only and is intentionally absent on x86.
$verOptional = @(
    "chrome_wer.dll",
    "chrome_pwa_launcher.exe",
    "notification_helper.exe",
    "elevation_service.exe",
    "elevated_tracing_service.exe",
    "eventlog_provider.dll",
    "dxcompiler.dll",
    "dxil.dll",
    "vcruntime140.dll",
    "vcruntime140_1.dll",
    "msvcp140.dll",
    "vccorlib140.dll"
)

$missing = @()

foreach ($f in $rootRequired) {
    $srcF = Join-Path $build $f
    if (Test-Path $srcF) { Copy-Item -Force $srcF (Join-Path $payload $f) } else { $missing += $f }
}
foreach ($f in $rootOptional) {
    $srcF = Join-Path $build $f
    if (Test-Path $srcF) { Copy-Item -Force $srcF (Join-Path $payload $f) }
}
# Always ship a chrome.exe alias alongside Snipe.exe so anything that looks for chrome.exe works.
$snipeSrc = Join-Path $build "Snipe.exe"
if (Test-Path $snipeSrc) {
    Copy-Item -Force $snipeSrc (Join-Path $payload "chrome.exe")
    Write-Host "  bundled chrome.exe (copy of Snipe.exe)" -ForegroundColor Green
}

foreach ($f in $verRequired) {
    $srcF = Join-Path $build $f
    if (Test-Path $srcF) { Copy-Item -Force $srcF (Join-Path $verDir $f) } else { $missing += $f }
}
foreach ($f in $verOptional) {
    $srcF = Join-Path $build $f
    if (Test-Path $srcF) { Copy-Item -Force $srcF (Join-Path $verDir $f) }
}

if ($missing.Count -gt 0) {
    throw "Missing required runtime files: $($missing -join ', ')"
}

# Vista hard gate: Snipe.exe + chrome.dll must import pwrp_k32 (not raw KERNEL32 for
# K32* APIs). Bare packaging from an unpatched build tree ships a Vista-crashing PE.
foreach ($gateRel in @("Snipe.exe", "$version\chrome.dll")) {
    $gatePath = Join-Path $payload $gateRel
    $gateText = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($gatePath))
    if (([regex]::Matches($gateText, 'pwrp_k32\.dll')).Count -lt 1) {
        throw @"
Packaged $gateRel has no pwrp_k32.dll import.
Do not run this script alone after a build — use:
  .\scripts\windows\package-snipe-x86-xp-mk2-patched.ps1
(or build-installer-x86-xp-mk2.ps1, which calls the patched packager).
Raw KERNEL32 imports crash on XP/Vista: K32GetMappedFileNameW not found.
"@
    }
}
Write-Host "  Import gate OK: Snipe.exe + chrome.dll use pwrp_k32.dll" -ForegroundColor Green

# --- Version-assembly manifest: maps private assembly "<version>" -> chrome_elf.dll.
# This is what satisfies the launcher's SxS dependency. Mirrors Chromium's
# chrome/app/version_assembly/version_assembly_manifest.template.
#
# IMPORTANT: do NOT add processorArchitecture here. The launcher's embedded
# dependency reference omits it (Reference is "...type=win32,version=..."), and
# SxS requires an EXACT identity match. Adding processorArchitecture='x86' makes
# the definition differ from the reference and aborts with
# ERROR_SXS_CANT_GEN_ACTCTX (14001) / SideBySide event 35. Same manifest shape
# as the working x64 SKU.
$verManifest = Join-Path $verDir "$version.manifest"
@"
<assembly
  xmlns='urn:schemas-microsoft-com:asm.v1' manifestVersion='1.0'>
  <assemblyIdentity
      name='$version'
      version='$version'
      type='win32'/>
  <file name='chrome_elf.dll'/>
</assembly>
"@ | Set-Content -Path $verManifest -Encoding UTF8

# --- Runtime directories (into the version dir) ---
# locales\    : per-locale .pak strings
# resources\  : DIR_RESOURCES - includes bundled ublock-origin\ + ruffle\ extensions
foreach ($d in @("locales", "resources")) {
    $srcD = Join-Path $build $d
    if (-not (Test-Path $srcD)) { throw "Missing runtime directory: $d" }
    Copy-Item -Recurse -Force $srcD (Join-Path $verDir $d)
}
# Remove .pak.info sidecar files - they are build-system metadata not shipped by official Supermium.
Get-ChildItem (Join-Path $verDir "locales") -Recurse -Filter "*.pak.info" | Remove-Item -Force

# --- Official data directories: copy from the reference tree when present ---
# These are non-build-output data files that official Supermium ships in the versioned dir.
$offVer = 'F:\Dropbox\SnipeBrowser\third_party\supermium-official\v144-r5-x86\Supermium\144.0.7559.256'
if (Test-Path $offVer) {
    foreach ($d in @("MEIPreload", "IwaKeyDistribution", "PrivacySandboxAttestationsPreloaded", "Extensions", "VisualElements")) {
        $src = Join-Path $offVer $d
        if (Test-Path $src) {
            Copy-Item -Recurse -Force $src (Join-Path $verDir $d)
            Write-Host "  bundled $d\ (from official)" -ForegroundColor Green
        }
    }
} else {
    Write-Warning "Official reference tree not found at $offVer - skipping MEIPreload/IwaKeyDistribution etc."
}

# Sanity: bundled extensions present
foreach ($ext in @("resources\ublock-origin\manifest.json", "resources\ruffle\manifest.json")) {
    if (-not (Test-Path (Join-Path $verDir $ext))) {
        Write-Warning "Bundled extension missing from payload: $ext"
    }
}

$payloadSize = (Get-ChildItem $payload -Recurse -File | Measure-Object Length -Sum).Sum
Write-Host ('  payload size: {0:N1} MB' -f ($payloadSize / 1MB)) -ForegroundColor Green

# XP-MK2 launcher (Start Menu target): DEV launcher; production uses baked WinXP/2600 flags
$launcher = Join-Path $Script:SnipeRoot "xp\snipe-xp-mk2.cmd"
if (-not (Test-Path $launcher)) {
    $launcher = Join-Path $Script:SnipeRoot "xp\snipe-xp.cmd"
}
if (-not (Test-Path $launcher)) { throw "Missing XP-MK2 launcher: $launcher" }
Copy-Item -Force $launcher (Join-Path $payload "snipe-xp-mk2.cmd")
Write-Host "  bundled snipe-xp-mk2.cmd (optional DEV launcher; installer uses Snipe.exe)" -ForegroundColor Green

# Capture bat: drop next to Snipe.exe on Vista, run to collect both logs
$captureBat = Join-Path $Script:SnipeRoot "xp\vm-capture-xp-mk2.bat"
if (Test-Path $captureBat) {
    Copy-Item -Force $captureBat (Join-Path $payload "vm-capture-xp-mk2.bat")
    Write-Host "  bundled vm-capture-xp-mk2.bat (log collector)" -ForegroundColor Green
}

# Supermium Vista/XP API wrappers (official 32-bit package ships p_*.dll / pwrp_*.dll,
# not a single progwrp.dll on v144-r5).
$wrapperDirCandidates = @(
    (Join-Path $Script:SnipeRoot "third_party\supermium-progwrp\x86"),
    $Script:ProgwrpDir
)
$wrapperDir = $wrapperDirCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if ($wrapperDir) {
    $dlls = Get-ChildItem $wrapperDir -File -Filter "*.dll"
    foreach ($d in $dlls) {
        Copy-Item -Force $d.FullName (Join-Path $payload $d.Name)
    }
    Write-Host ('  bundled {0} wrapper DLL(s) from {1}' -f $dlls.Count, $wrapperDir) -ForegroundColor Green
} else {
    Write-Warning 'No supermium-progwrp x86 wrappers found - real Vista needs pwrp_k32.dll / p_ntd.dll etc.'
}

# --- Portable zip ---
if (-not $NoZip) {
    $distDir = Join-Path $Script:ChromiumSrc "out\package"
    $zipPath = Join-Path $distDir "SnipeBrowser-$version-win-x86-xp-mk2-portable.zip"
    if (Test-Path $zipPath) { Remove-Item -Force $zipPath }
    Write-Host "  zipping -> $zipPath"
    Compress-Archive -Path $payload -DestinationPath $zipPath -CompressionLevel Optimal
    $zipSize = (Get-Item $zipPath).Length
    Write-Host ('Portable zip: {0} ({1:N1} MB)' -f $zipPath, ($zipSize / 1MB)) -ForegroundColor Cyan
}

Write-Host ''
Write-Host "Payload ready: $payload" -ForegroundColor Green
Write-Host "Next: .\scripts\windows\build-installer-x86-xp-mk2.ps1"

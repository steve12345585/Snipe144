# SnipeBrowser - lean ReactOS portable zip (runtime only, not the 10GB out\ tree).
#
# Usage:
#   .\ReactOS\scripts\package-snipe-x86-reactos.ps1

[CmdletBinding()]
param(
    [string]$OutDir = "out\ReactOS",
    [switch]$NoZip
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-reactos.ps1"

$build = Join-Path $Script:ChromiumSrc $OutDir
if (-not (Test-Path $build)) { throw "Build output not found: $build" }

$snipeExe = Join-Path $build "Snipe.exe"
if (-not (Test-Path $snipeExe)) {
    $chrome = Join-Path $build "chrome.exe"
    if (-not (Test-Path $chrome)) { throw "No Snipe.exe / chrome.exe in $build" }
    Copy-Item -Force $chrome $snipeExe
}

$version = $Script:ChromiumVersion
$payload = Join-Path $Script:ChromiumSrc "out\package\reactos\Snipe"
$distDir = Join-Path $Script:ReactOSRoot "dist"
New-Item -ItemType Directory -Force -Path $distDir | Out-Null

Write-Host "Packaging SnipeBrowser $version (ReactOS x86) - lean runtime" -ForegroundColor Cyan
Write-Host "  source : $build"
Write-Host "  payload: $payload"

if (Test-Path $payload) { Remove-Item -Recurse -Force $payload }
New-Item -ItemType Directory -Force -Path $payload | Out-Null
$verDir = Join-Path $payload $version
New-Item -ItemType Directory -Force -Path $verDir | Out-Null

# Root: launcher only
Copy-Item -Force $snipeExe (Join-Path $payload "Snipe.exe")
Copy-Item -Force $snipeExe (Join-Path $payload "chrome.exe")
$proxy = Join-Path $build "chrome_proxy.exe"
if (Test-Path $proxy) { Copy-Item -Force $proxy (Join-Path $payload "chrome_proxy.exe") }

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
    "d3dcompiler_47.dll",
    "d3dcompiler_43.dll"
)
$verOptional = @(
    "chrome_wer.dll",
    "chrome_pwa_launcher.exe",
    "notification_helper.exe",
    "elevation_service.exe",
    "elevated_tracing_service.exe",
    "eventlog_provider.dll",
    "vcruntime140.dll",
    "msvcp140.dll",
    "vccorlib140.dll",
    "msvcp140_atomic_wait.dll"
)

$missing = @()
foreach ($f in $verRequired) {
    $srcF = Join-Path $build $f
    if (Test-Path $srcF) { Copy-Item -Force $srcF (Join-Path $verDir $f) } else { $missing += $f }
}
# RC83: sibling boot copy for post-BSOD LoadLibrary when chrome.dll is 0xB7-locked
# (CopyFileW under section-lock ASSERTed gle=0x80000003 on RC82).
$chromeDll = Join-Path $verDir "chrome.dll"
$chromeBoot = Join-Path $verDir "chrome_boot.dll"
if (Test-Path $chromeDll) {
    Copy-Item -Force $chromeDll $chromeBoot
    Write-Host "  staged chrome_boot.dll (RC83 reopen)" -ForegroundColor Green
}
foreach ($f in $verOptional) {
    $srcF = Join-Path $build $f
    if (Test-Path $srcF) { Copy-Item -Force $srcF (Join-Path $verDir $f) }
}
if ($missing.Count -gt 0) {
    throw "Missing required runtime files: $($missing -join ', ')"
}

# SxS version assembly (required or CreateProcess dies with 14001)
@"
<assembly
  xmlns='urn:schemas-microsoft-com:asm.v1' manifestVersion='1.0'>
  <assemblyIdentity
      name='$version'
      version='$version'
      type='win32'/>
  <file name='chrome_elf.dll'/>
</assembly>
"@ | Set-Content -Path (Join-Path $verDir "$version.manifest") -Encoding UTF8

foreach ($d in @("locales", "resources")) {
    $srcD = Join-Path $build $d
    if (-not (Test-Path $srcD)) { throw "Missing runtime directory: $d" }
    Copy-Item -Recurse -Force $srcD (Join-Path $verDir $d)
}
Get-ChildItem (Join-Path $verDir "locales") -Recurse -Filter "*.pak.info" -EA SilentlyContinue | Remove-Item -Force

# RC83: keep uBlock loaded (RC27 mandatory) but strip remote contentURL so
# filter CDN (yoyo/ublockorigin/jsdelivr) cannot storm after EXT-DEFER.
# Local assets\ublock\ + thirdparties\ lists remain; UBO still blocks.
$uboAssets = Join-Path $verDir "resources\ublock-origin\assets\assets.json"
if (Test-Path $uboAssets) {
    $raw = [IO.File]::ReadAllText($uboAssets)
    $before = ([regex]::Matches($raw, 'https://')).Count
    # Drop any https URL string entries in the JSON (contentURL / cdnURL / supportURL).
    $patched = [regex]::Replace($raw, '\s*"https://[^"]+"\s*,?', '')
    # Clean dangling commas before ] or }
    $patched = [regex]::Replace($patched, ',(\s*[}\]])', '$1')
    [IO.File]::WriteAllText($uboAssets, $patched)
    $after = ([regex]::Matches($patched, 'https://')).Count
    Write-Host ("  uBlock assets.json: stripped remote URLs ({0} to {1} https)" -f $before, $after) -ForegroundColor Green
    if ($after -gt 0) {
        Write-Warning "uBlock assets.json still has $after https URLs"
    }
} else {
    Write-Warning "uBlock assets.json missing - filter CDN storm may still fire"
}

# Optional data from official Supermium reference
$offVer = Join-Path $Script:SnipeRoot "third_party\supermium-official\v144-r5-x86\Supermium\$version"
if (Test-Path $offVer) {
    foreach ($d in @("MEIPreload", "IwaKeyDistribution", "PrivacySandboxAttestationsPreloaded", "Extensions", "VisualElements")) {
        $src = Join-Path $offVer $d
        if (Test-Path $src) {
            Copy-Item -Recurse -Force $src (Join-Path $verDir $d)
            Write-Host "  bundled $d\ (from official)" -ForegroundColor Green
        }
    }
}

# Hard gate: without pwrp_k32 import rewrite, ReactOS dies on AcquireSRWLockExclusive
# before any Snipe code runs. Use package-snipe-x86-reactos-patched.ps1.
foreach ($gateRel in @("Snipe.exe", "$version\chrome.dll")) {
    $gatePath = Join-Path $payload $gateRel
    $gateText = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($gatePath))
    if (([regex]::Matches($gateText, 'pwrp_k32\.dll')).Count -lt 1) {
        throw @"
Packaged $gateRel has no pwrp_k32.dll import.
Run: .\ReactOS\scripts\package-snipe-x86-reactos-patched.ps1
(raw KERNEL32 imports fail on ReactOS: AcquireSRWLockExclusive not found).
"@
    }
}
Write-Host "  Import gate OK: Snipe.exe + chrome.dll use pwrp_k32.dll" -ForegroundColor Green

# DEV launcher + OCA/progwrp wrappers (needed on ReactOS like XP)
$launcher = Join-Path $Script:ReactOSRoot "xp-sku\snipe-reactos.cmd"
if (Test-Path $launcher) {
    Copy-Item -Force $launcher (Join-Path $payload "snipe-reactos.cmd")
    Write-Host "  bundled snipe-reactos.cmd" -ForegroundColor Green
}

$wrapperDir = Join-Path $Script:SnipeRoot "third_party\supermium-progwrp\x86"
if (Test-Path $wrapperDir) {
    $dlls = Get-ChildItem $wrapperDir -File -Filter "*.dll"
    foreach ($d in $dlls) { Copy-Item -Force $d.FullName (Join-Path $payload $d.Name) }
    Write-Host ("  bundled {0} progwrp/OCA wrapper DLL(s)" -f $dlls.Count) -ForegroundColor Green
} else {
    Write-Warning "No progwrp wrappers - ReactOS may need them for missing APIs"
}

# RC68: reject junk HMODULE 0x70800000 at ALL pwrp TLS PE-walk sites (ebx+edi).
$pwrpPayload = Join-Path $payload "pwrp_k32.dll"
$pwrpPatch = Join-Path $PSScriptRoot "patch-pwrp-k32-tls-vista-skip.py"
if ((Test-Path $pwrpPayload) -and (Test-Path $pwrpPatch)) {
    $python = $null
    foreach ($candidate in @(
            "C:\chromium\depot_tools\python3.bat",
            "C:\depot_tools\python3.bat"
        )) {
        if (Test-Path $candidate) { $python = $candidate; break }
    }
    if (-not $python) { throw "Need depot_tools python3.bat to patch pwrp_k32.dll" }
    & $python $pwrpPatch $pwrpPayload
    if ($LASTEXITCODE -ne 0) { throw "patch-pwrp-k32-tls-vista-skip.py failed on payload pwrp_k32.dll" }
    Write-Host "  pwrp_k32 TLS junk-reject 0x70800000 (RC80) OK" -ForegroundColor Green
} elseif (Test-Path $pwrpPayload) {
    Write-Warning "pwrp_k32 present but patch script missing - NT5 TLS AV may still fire"
}

# RC69: settings sidebar still said "You and Google" (IDS_SETTINGS_PEOPLE).
# Patch en-US.pak in-place so branding ships without waiting on locale rebuild.
# "You and Snipe!" keeps the same UTF-8 byte length as "You and Google".
$localePak = Join-Path $verDir "locales\en-US.pak"
if (Test-Path $localePak) {
    $pakBytes = [IO.File]::ReadAllBytes($localePak)
    $old = [Text.Encoding]::UTF8.GetBytes('You and Google')
    $new = [Text.Encoding]::UTF8.GetBytes('You and Snipe!')
    if ($old.Length -ne $new.Length) { throw "branding patch length mismatch" }
    $hits = 0
    for ($i = 0; $i -le $pakBytes.Length - $old.Length; $i++) {
        $ok = $true
        for ($j = 0; $j -lt $old.Length; $j++) {
            if ($pakBytes[$i + $j] -ne $old[$j]) { $ok = $false; break }
        }
        if ($ok) {
            for ($j = 0; $j -lt $new.Length; $j++) { $pakBytes[$i + $j] = $new[$j] }
            $hits++
            $i += $old.Length - 1
        }
    }
    if ($hits -lt 1) {
        Write-Warning "en-US.pak: 'You and Google' not found (already patched or rebuilt locales?)"
    } else {
        [IO.File]::WriteAllBytes($localePak, $pakBytes)
        Write-Host ("  branding: You and Google -> You and Snipe! ({0} hit(s) in en-US.pak)" -f $hits) -ForegroundColor Green
    }
}

# No PDBs / no obj junk
Get-ChildItem $payload -Recurse -Include *.pdb,*.ilk,*.exp,*.lib -EA SilentlyContinue | Remove-Item -Force -EA SilentlyContinue

$payloadSize = (Get-ChildItem $payload -Recurse -File | Measure-Object Length -Sum).Sum
Write-Host ('  payload size: {0:N1} MB' -f ($payloadSize / 1MB)) -ForegroundColor Green

if (-not $NoZip) {
    # Migrate legacy unversioned zip once so RC history starts clean.
    $legacyZip = Join-Path $distDir "SnipeBrowser-$version-win-x86-reactos-portable.zip"
    if (Test-Path $legacyZip) {
        $legacyRc1 = Join-Path $distDir (Get-SnipeReactosZipName -Version $version -Rc 1)
        if (-not (Test-Path $legacyRc1)) {
            Rename-Item -LiteralPath $legacyZip -NewName (Split-Path $legacyRc1 -Leaf)
            Write-Host "  renamed legacy zip -> $(Split-Path $legacyRc1 -Leaf)" -ForegroundColor Yellow
        }
    }

    $rc = Get-SnipeReactosNextRcNumber -DistDir $distDir -Version $version
    if ($rc -gt 200) {
        Write-Warning "RC number $rc exceeds RC200 - still packaging with RC$rc"
    }
    $zipName = Get-SnipeReactosZipName -Version $version -Rc $rc
    $zipPath = Join-Path $distDir $zipName
    if (Test-Path $zipPath) { Remove-Item -Force $zipPath }
    Write-Host ("  zipping -> {0}  (RC{1:D2})" -f $zipPath, $rc)
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::CreateFromDirectory($payload, $zipPath, [System.IO.Compression.CompressionLevel]::Optimal, $true)
    $zipSize = (Get-Item $zipPath).Length
    Write-Host ('Portable zip: {0} ({1:N1} MB)' -f $zipPath, ($zipSize / 1MB)) -ForegroundColor Cyan
    $Script:LastReactosZipPath = $zipPath
    $Script:LastReactosRc = $rc
}

Write-Host ''
Write-Host "Payload ready: $payload" -ForegroundColor Green
Write-Host "Launch on ReactOS: extract zip, run snipe-reactos.cmd (or Snipe.exe)"

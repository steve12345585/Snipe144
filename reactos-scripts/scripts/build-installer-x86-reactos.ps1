# SnipeBrowser - ReactOS x86 packager: patched payload -> portable zip -> setup.exe.
#
# 1. Runs package-snipe-x86-reactos-patched.ps1 (pwrp import rewrite + zip).
# 2. Compiles ReactOS\installer\snipe-x86-reactos.iss with Inno Setup 5.6.1
#    (IS6 setup.exe will not run on ReactOS / NT 5.2).
#
# Usage:
#   .\ReactOS\scripts\build-installer-x86-reactos.ps1
#   .\ReactOS\scripts\build-installer-x86-reactos.ps1 -SkipPackage
#   .\ReactOS\scripts\build-installer-x86-reactos.ps1 -NameSuffix reactos

[CmdletBinding()]
param(
    [switch]$SkipPackage,
    [string]$NameSuffix = "reactos"
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-reactos.ps1"

$version = $Script:ChromiumVersion

if (-not $SkipPackage) {
    Write-Host "=== Assembling ReactOS x86 payload (with wrapper import patch) ===" -ForegroundColor Cyan
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "package-snipe-x86-reactos-patched.ps1")
    if ($LASTEXITCODE -ne 0) { throw "package-snipe-x86-reactos-patched.ps1 failed (exit $LASTEXITCODE)" }
}

$iscc = Join-Path $Script:InnoSetup5Dir "ISCC.exe"
if (-not (Test-Path $iscc)) {
    $setupInno = Join-Path $Script:SnipeRoot "scripts\windows\setup-inno5.ps1"
    $setupInnoMk2 = Join-Path $PSScriptRoot "setup-inno5-xp-mk2.ps1"
    if (Test-Path $setupInno) {
        Write-Host "Inno Setup 5 not found; running setup-inno5.ps1 ..." -ForegroundColor Yellow
        & powershell -NoProfile -ExecutionPolicy Bypass -File $setupInno
    } elseif (Test-Path $setupInnoMk2) {
        Write-Host "Inno Setup 5 not found; running setup-inno5-xp-mk2.ps1 ..." -ForegroundColor Yellow
        & powershell -NoProfile -ExecutionPolicy Bypass -File $setupInnoMk2
    }
    $iscc = Join-Path $Script:InnoSetup5Dir "ISCC.exe"
}
if (-not (Test-Path $iscc)) {
    throw "Inno Setup 5 ISCC.exe not found at $iscc (ReactOS SKU requires IS 5.6.1, not IS6)"
}

$iss = Join-Path $Script:ReactOSRoot "installer\snipe-x86-reactos.iss"
if (-not (Test-Path $iss)) { throw "Missing installer script: $iss" }

$payloadDir = Join-Path $Script:ChromiumSrc "out\package\reactos\Snipe"
$outputDir  = Join-Path $Script:ChromiumSrc "out\package"
if (-not (Test-Path $payloadDir)) {
    throw "Payload not found: $payloadDir. Run without -SkipPackage first."
}
if (-not (Test-Path (Join-Path $payloadDir "Snipe.exe"))) {
    throw "Payload missing Snipe.exe - run package-snipe-x86-reactos-patched.ps1"
}

# Hard gate: ReactOS dies on Vista+ KERNEL32 imports without pwrp rewrite.
$gateExe = Join-Path $payloadDir "Snipe.exe"
$gateDll = Join-Path $payloadDir "$version\chrome.dll"
foreach ($gate in @($gateExe, $gateDll)) {
    if (-not (Test-Path $gate)) { throw "Payload missing for import gate: $gate" }
    $gateText = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($gate))
    $pwrp = ([regex]::Matches($gateText, 'pwrp_k32\.dll')).Count
    if ($pwrp -lt 1) {
        throw @"
Payload $gate has no pwrp_k32.dll import rewrite.
Refusing to build installer.
Re-run without -SkipPackage so package-snipe-x86-reactos-patched.ps1 runs.
"@
    }
}
Write-Host "  Import gate OK: Snipe.exe + chrome.dll reference pwrp_k32.dll" -ForegroundColor Green

Write-Host "=== Compiling ReactOS x86 installer (Inno Setup 5) ===" -ForegroundColor Cyan
Write-Host "  iscc   : $iscc"
Write-Host "  script : $iss"
Write-Host "  payload: $payloadDir"
Write-Host "  version: $version"
Write-Host "  suffix : $NameSuffix"

& $iscc "/DSnipeVersion=$version" "/DPayloadDir=$payloadDir" "/DOutputDir=$outputDir" "/DNameSuffix=$NameSuffix" $iss
if ($LASTEXITCODE -ne 0) { throw "iscc failed (exit $LASTEXITCODE)" }

$setup = Join-Path $outputDir "SnipeBrowser-$version-win-x86-$NameSuffix-setup.exe"
if (Test-Path $setup) {
    $distDir = Join-Path $Script:ReactOSRoot "dist"
    New-Item -ItemType Directory -Force -Path $distDir | Out-Null
    $distSetup = Join-Path $distDir (Split-Path $setup -Leaf)
    Copy-Item -Force $setup $distSetup
    $mb = [math]::Round((Get-Item $distSetup).Length / 1MB, 1)
    Write-Host ("`nInstaller: {0} ({1} MB)" -f $distSetup, $mb) -ForegroundColor Green
    $Script:LastReactosSetupPath = $distSetup
} else {
    Write-Warning "iscc reported success but setup exe not found at expected path: $setup"
}

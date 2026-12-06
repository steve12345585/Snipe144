# SnipeBrowser - x86 payload for the Windows XP installer SKU.
#
# LEGACY (C:\chromium\src). For Supermium 144 XP experiment use:
#   .\scripts\windows\package-snipe-x86-xp-mk2-patched.ps1   (code tag: xp-mk2)
#
# Same runtime tree as package-snipe-x86.ps1, plus:
#   - xp\snipe-xp.cmd  (Start Menu target: --no-sandbox, GPU off, ocadll PATH)
#   - ocadll\          optional bundled One-Core-API DLLs (third_party\one-core-api\ocadll)
#
# Usage:
#   .\scripts\windows\package-snipe-x86-xp.ps1
#   .\scripts\windows\package-snipe-x86-xp.ps1 -Suffix win7bc27

[CmdletBinding()]
param(
    [string]$ChromeSrc = "",
    [string]$OutDir    = "out\Win32",
    [string]$Suffix    = "",
    [switch]$NoZip
)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-win.ps1"
if ($ChromeSrc) { $Script:ChromiumSrc = (Resolve-Path $ChromeSrc).Path }

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "package-snipe-x86.ps1") `
    -ChromeSrc $Script:ChromiumSrc -OutDir $OutDir -NoZip
if ($LASTEXITCODE -ne 0) { throw "package-snipe-x86.ps1 failed (exit $LASTEXITCODE)" }

$payload = Join-Path $Script:ChromiumSrc "out\package\x86\Snipe"
$launcher = Join-Path $Script:SnipeRoot "xp\snipe-xp.cmd"
if (-not (Test-Path $launcher)) { throw "Missing XP launcher: $launcher" }
Copy-Item -Force $launcher (Join-Path $payload "snipe-xp.cmd")

if (Test-Path $Script:SnipeOcaDllDir) {
    $ocaDest = Join-Path $payload "ocadll"
    if (Test-Path $ocaDest) { Remove-Item -Recurse -Force $ocaDest }
    Copy-Item -Recurse -Force $Script:SnipeOcaDllDir $ocaDest
    $count = (Get-ChildItem $ocaDest -File -Recurse).Count
    Write-Host "  bundled ocadll: $count file(s) from $($Script:SnipeOcaDllDir)" -ForegroundColor Green
} else {
    Write-Warning "No bundled OCA DLLs at $($Script:SnipeOcaDllDir) - installer will rely on system One-Core-API if present."
}

if (-not $NoZip) {
    $version = $Script:ChromiumVersion
    $distDir = Join-Path $Script:ChromiumSrc "out\package"
    $sfx = if ($Suffix) { "-$Suffix" } else { "" }
    $zipPath = Join-Path $distDir "SnipeBrowser-$version-win-x86$sfx-xp-portable.zip"
    if (Test-Path $zipPath) { Remove-Item -Force $zipPath }
    Write-Host "  zipping -> $zipPath"
    Compress-Archive -Path $payload -DestinationPath $zipPath -CompressionLevel Optimal
    $zipSize = (Get-Item $zipPath).Length
    Write-Host ("XP portable zip: {0} ({1:N1} MB)" -f $zipPath, ($zipSize / 1MB)) -ForegroundColor Cyan
}

Write-Host "`nXP payload ready: $payload" -ForegroundColor Green

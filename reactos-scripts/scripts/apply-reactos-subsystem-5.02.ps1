# SnipeBrowser ReactOS — force PE linker subsystem to NT 5.2 (5.02)
#
# ReactOS is Server 2003-tech (NT 5.2). Do not leave XP 5.01 or modern 6.00+.
#
# Usage:
#   .\ReactOS\scripts\apply-reactos-subsystem-5.02.ps1
#   .\ReactOS\scripts\apply-reactos-subsystem-5.02.ps1 -ChromiumSrc C:\supermium\src
#
# Idempotent where possible. Re-run after syncing/updating the Chromium tree.

param(
    [string]$ChromiumSrc = "C:\supermium\src"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $ChromiumSrc)) {
    throw "Chromium/Supermium tree not found: $ChromiumSrc"
}

$winBuild = Join-Path $ChromiumSrc "build\config\win\BUILD.gn"
if (-not (Test-Path $winBuild)) {
    throw "Missing $winBuild"
}

Write-Host "ReactOS subsystem lock: NT 5.2 (/SUBSYSTEM:*,5.02)"
Write-Host "  Tree: $ChromiumSrc"
Write-Host "  File: $winBuild"

$text = Get-Content -LiteralPath $winBuild -Raw
$orig = $text

# Common Chromium/Supermium patterns: /SUBSYSTEM:WINDOWS,5.01  or  ,6.00  etc.
# Force any /SUBSYSTEM:<name>,<major>.<minor> to 5.02
$text2 = [regex]::Replace(
    $text,
    '/SUBSYSTEM:([A-Za-z]+),([0-9]+\.[0-9]+)',
    '/SUBSYSTEM:${1},5.02'
)

# Some trees use a GN variable like windows_subsystem_version = "6.00"
$text2 = [regex]::Replace(
    $text2,
    '(windows_subsystem_version\s*=\s*")([0-9]+\.[0-9]+)(")',
    '${1}5.02${3}'
)
$text2 = [regex]::Replace(
    $text2,
    '(subsystem_version\s*=\s*")([0-9]+\.[0-9]+)(")',
    '${1}5.02${3}'
)

# Marker comment so re-runs are obvious
$marker = "# SNIPE_REACTOS_SUBSYSTEM_5_02"
if ($text2 -notmatch [regex]::Escape($marker)) {
    $text2 = $marker + "`r`n" + $text2
}

if ($text2 -eq $orig -or ($text2 -replace "`r`n","`n") -eq ($orig -replace "`r`n","`n")) {
    # Still ensure marker present even if already 5.02
    if ($orig -notmatch [regex]::Escape($marker)) {
        Set-Content -LiteralPath $winBuild -Value ($marker + "`r`n" + $orig) -NoNewline
        Write-Host "Marked BUILD.gn (already looked like 5.02 / no /SUBSYSTEM matches)."
    } else {
        Write-Host "Already marked; no further /SUBSYSTEM edits needed (or pattern not found)."
        Write-Host "If dumpbin still shows != 5.02, inspect BUILD.gn manually for ldflags."
    }
} else {
    Set-Content -LiteralPath $winBuild -Value $text2 -NoNewline
    Write-Host "Updated /SUBSYSTEM and/or subsystem_version strings to 5.02"
}

Write-Host ""
Write-Host "Next: rebuild, then verify with:"
Write-Host '  dumpbin /headers Snipe.exe | findstr /i subsystem'
Write-Host "Expect subsystem version 5.02"

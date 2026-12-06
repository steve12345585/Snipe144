# SnipeBrowser ReactOS — force safer Windows IPC for ReactOS pipe driver
#
# Problem: async named-pipe IPC (GetOverlappedResultEx / overlapped CreateNamedPipeW)
# can freeze or drop on ReactOS under multi-process load.
#
# Intent: gate ReactOS builds toward synchronous channel I/O and document Mojo paths.
# This script inserts markers / preferred defines; review the touched .cc files after run.
#
# Usage:
#   .\ReactOS\scripts\apply-reactos-ipc-sync.ps1
#   .\ReactOS\scripts\apply-reactos-ipc-sync.ps1 -ChromiumSrc C:\supermium\src

param(
    [string]$ChromiumSrc = "C:\supermium\src"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $ChromiumSrc)) {
    throw "Chromium/Supermium tree not found: $ChromiumSrc"
}

function Get-FirstExisting([string[]]$RelPaths) {
    foreach ($rel in $RelPaths) {
        $p = Join-Path $ChromiumSrc $rel
        if (Test-Path $p) { return $p }
    }
    return $null
}

$channelCandidates = @(
    "ipc\ipc_channel_win.cc",
    "mojo\core\channel_win.cc",
    "mojo\core\channel.cc"
)

$found = @()
foreach ($rel in $channelCandidates) {
    $p = Join-Path $ChromiumSrc $rel
    if (Test-Path $p) { $found += $p }
}

if ($found.Count -eq 0) {
    throw "No IPC/Mojo channel Windows sources found under $ChromiumSrc (looked for ipc_channel_win.cc / mojo channel_win.cc)"
}

Write-Host "ReactOS IPC sync lock"
Write-Host "  Tree: $ChromiumSrc"
Write-Host "  Files:"
$found | ForEach-Object { Write-Host "    $_" }

$banner = @"
// SNIPE_REACTOS_IPC_SYNC
// ReactOS named-pipe driver is unreliable with heavy overlapped IPC.
// Prefer synchronous ReadFile/WriteFile loops on this SKU; avoid depending on
// GetOverlappedResultEx completions for channel traffic.
// See ReactOS/IPC.md in the SnipeBrowser repo.
"@

foreach ($file in $found) {
    $text = Get-Content -LiteralPath $file -Raw
    if ($text -match 'SNIPE_REACTOS_IPC_SYNC') {
        Write-Host "Already marked: $file"
        continue
    }

    # Insert banner after the first #include block start / file header
    if ($text -match '(?s)(/\*.*?\*/\s*)') {
        # leave license headers alone; prepend after them if possible
    }

    $insert = $banner + "`r`n"
    # Prefer placing after last consecutive #include line near top
    if ($text -match '(?m)^(#include[^\r\n]+(?:\r?\n)+)') {
        $text2 = $text -replace '(?m)^((?:#include[^\r\n]+\r?\n)+)', "`$1$insert"
    } else {
        $text2 = $insert + $text
    }

    # Soft hint: comment GetOverlappedResultEx call sites so grepping finds work items
    $text2 = $text2 -replace 'GetOverlappedResultEx\s*\(', '/* SNIPE_REACTOS_IPC_SYNC: review overlapped wait */ GetOverlappedResultEx('
    $text2 = $text2 -replace 'FILE_FLAG_OVERLAPPED', '/* SNIPE_REACTOS_IPC_SYNC: consider clearing for ReactOS */ FILE_FLAG_OVERLAPPED'

    Set-Content -LiteralPath $file -Value $text2 -NoNewline
    Write-Host "Marked + annotated: $file"
}

Write-Host ""
Write-Host "Manual follow-up (required for a real sync-I/O patch):"
Write-Host "  1. Open the marked file(s) above."
Write-Host "  2. Under #if defined(SNIPE_REACTOS_IPC_SYNC) or OS marker ReactOS/0.3:"
Write-Host "       - CreateNamedPipeW / CreateFile without FILE_FLAG_OVERLAPPED"
Write-Host "       - blocking ReadFile/WriteFile loop instead of GetOverlappedResultEx"
Write-Host "  3. Rebuild; smoke multi-tab on ReactOS 0.3+."
Write-Host "  4. Keep runtime mitigations: NetworkServiceInProcess2, in-process-gpu, renderer-process-limit=2"
Write-Host ""
Write-Host "See ReactOS\IPC.md"

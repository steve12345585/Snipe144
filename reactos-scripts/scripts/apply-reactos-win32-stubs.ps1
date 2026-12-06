# SnipeBrowser ReactOS — Win32 GetProcAddress stubs (on top of OCA)
#
# Copies stub + early-log headers into the Supermium tree and annotates
# base/win + base/process call sites for SetThreadErrorMode,
# QueryFullProcessImageNameW, SetThreadGroupAffinity.
#
# Doc: ReactOS/WIN32-STUBS.md
#
# Usage:
#   .\ReactOS\scripts\apply-reactos-win32-stubs.ps1
#   .\ReactOS\scripts\apply-reactos-win32-stubs.ps1 -ChromiumSrc C:\supermium\src

param(
    [string]$ChromiumSrc = "C:\supermium\src"
)

$ErrorActionPreference = "Stop"

$ReactOSRoot = Split-Path $PSScriptRoot -Parent
$earlySrc = Join-Path $ReactOSRoot "patches\snipe_reactos_early_log_win.h"
$stubSrc = Join-Path $ReactOSRoot "patches\snipe_reactos_win32_stubs.h"

foreach ($f in @($earlySrc, $stubSrc)) {
    if (-not (Test-Path $f)) { throw "Missing: $f" }
}

if (-not (Test-Path $ChromiumSrc)) {
    throw "Chromium/Supermium tree not found: $ChromiumSrc"
}

$src = $ChromiumSrc
Write-Host "ReactOS Win32 stubs"
Write-Host "  Tree: $src"

# Install headers where chrome + base can include them
$earlyDsts = @(
    (Join-Path $src "chrome\common\snipe_reactos_early_log_win.h"),
    (Join-Path $src "base\snipe_reactos_early_log_win.h")
)
foreach ($dst in $earlyDsts) {
    $dir = Split-Path $dst -Parent
    if (Test-Path $dir) {
        Copy-Item -Force $earlySrc $dst
        Write-Host "  Copied early log -> $dst"
    }
}

$stubDsts = @(
    (Join-Path $src "chrome\common\snipe_reactos_win32_stubs.h"),
    (Join-Path $src "base\snipe_reactos_win32_stubs.h")
)
foreach ($dst in $stubDsts) {
    $dir = Split-Path $dst -Parent
    if (Test-Path $dir) {
        # base/ copy should include base/ early log path
        $text = Get-Content -LiteralPath $stubSrc -Raw
        if ($dst -match '\\base\\') {
            $text = $text.Replace(
                '#include "chrome/common/snipe_reactos_early_log_win.h"',
                '#include "base/snipe_reactos_early_log_win.h"')
        }
        Set-Content -LiteralPath $dst -Value $text -NoNewline
        Write-Host "  Wrote stubs -> $dst"
    }
}

$apis = @(
    'SetThreadErrorMode',
    'QueryFullProcessImageNameW',
    'QueryFullProcessImageNameA',
    'SetThreadGroupAffinity',
    'GetThreadGroupAffinity',
    'SetProcessInformation',
    'GetProcessInformation'
)

$searchRoots = @(
    (Join-Path $src "base\win"),
    (Join-Path $src "base\process")
) | Where-Object { Test-Path $_ }

$banner = @"
// SNIPE_REACTOS_WIN32_STUB
// Prefer snipe_reactos::Stub_* (GetProcAddress) over direct imports for
// SetThreadErrorMode / QueryFullProcessImageNameW / SetThreadGroupAffinity.
// See ReactOS/WIN32-STUBS.md
"@

$hitFiles = @()
foreach ($root in $searchRoots) {
    Get-ChildItem -LiteralPath $root -Recurse -Include *.cc,*.h -ErrorAction SilentlyContinue | ForEach-Object {
        $path = $_.FullName
        $raw = Get-Content -LiteralPath $path -Raw -ErrorAction SilentlyContinue
        if (-not $raw) { return }
        $matched = $false
        foreach ($api in $apis) {
            if ($raw -match "\b$api\b") {
                $matched = $true
                break
            }
        }
        if (-not $matched) { return }

        if ($raw -match 'SNIPE_REACTOS_WIN32_STUB') {
            Write-Host "Already marked: $path"
            $hitFiles += $path
            return
        }

        # Prefer include near other base includes
        $inc = if ($path -match '\\base\\') {
            '#include "base/snipe_reactos_win32_stubs.h"'
        } else {
            '#include "chrome/common/snipe_reactos_win32_stubs.h"'
        }

        $out = $raw
        if ($out -notmatch [regex]::Escape($inc)) {
            if ($out -match '(?m)^(#include[^\r\n]+\r?\n)') {
                $out = $out -replace '(?m)^((?:#include[^\r\n]+\r?\n)+)', "`$1$inc`r`n"
            } else {
                $out = "$inc`r`n$out"
            }
        }
        $out = $banner + "`r`n" + $out

        # Soft rewrite hints as comments next to direct calls (does not change semantics yet)
        foreach ($api in @('SetThreadErrorMode', 'QueryFullProcessImageNameW', 'SetThreadGroupAffinity')) {
            if ($out -match "\b$api\s*\(" -and $out -notmatch "Stub_$api") {
                $out = $out -replace "\b$api\s*\(", "/* TODO SNIPE_REACTOS_WIN32_STUB -> snipe_reactos::Stub_$api( */ $api("
            }
        }

        Set-Content -LiteralPath $path -Value $out -NoNewline
        Write-Host "Marked + include: $path" -ForegroundColor Green
        $hitFiles += $path
    }
}

Write-Host ""
Write-Host "Stub headers installed. Call sites marked: $($hitFiles.Count)" -ForegroundColor Cyan
Write-Host "Finish TODO rewrites to snipe_reactos::Stub_* then rebuild."
Write-Host "Also run: .\ReactOS\scripts\apply-reactos-breadcrumbs.ps1"

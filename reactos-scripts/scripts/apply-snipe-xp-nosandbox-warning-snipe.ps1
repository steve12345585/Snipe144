# SnipeBrowser - ReactOS fork: suppress --no-sandbox bad-flag infobar.
# Safe to re-run (idempotent). Marker: ReactOS/0.3 (ReactOS 0.3+)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-win.ps1"

$badFlags = Join-Path $Script:ChromiumSrc "chrome\browser\ui\startup\bad_flags_prompt.cc"
$buildGn = Join-Path $Script:ChromiumSrc "chrome\browser\ui\startup\BUILD.gn"

$marker = "SNIPE_REACTOS_REQUIRED_NO_SANDBOX"
$text = Get-Content -LiteralPath $badFlags -Raw
if ($text -notmatch [regex]::Escape($marker)) {
    $find = "    sandbox::policy::switches::kDisableSeccompFilterSandbox,`r`n    sandbox::policy::switches::kNoSandbox,"
    $replace = @"
    sandbox::policy::switches::kDisableSeccompFilterSandbox,
#if !defined(SNIPE_REACTOS_REQUIRED_NO_SANDBOX)
    // SnipeBrowser ReactOS: --no-sandbox is required (ReactOS 0.3+).
    sandbox::policy::switches::kNoSandbox,
#endif
"@
    if ($text -notmatch [regex]::Escape("kDisableSeccompFilterSandbox,`r`n    sandbox::policy::switches::kNoSandbox,")) {
        $find = "    sandbox::policy::switches::kDisableSeccompFilterSandbox,`n    sandbox::policy::switches::kNoSandbox,"
        $replace = $replace -replace "`r`n", "`n"
    }
    if ($text -notmatch [regex]::Escape($find.TrimEnd())) {
        throw "bad_flags_prompt.cc anchor not found"
    }
    $text = $text.Replace($find, $replace)
    Set-Content -LiteralPath $badFlags -Value $text -NoNewline
    Write-Host "bad_flags_prompt.cc patched"
} else {
    Write-Host "bad_flags_prompt.cc already patched"
}

$gn = Get-Content -LiteralPath $buildGn -Raw
if ($gn -notmatch 'snipe_args\.gni') {
    $gnFind = 'import("//rlz/buildflags/buildflags.gni")'
    $gnReplace = @'
import("//rlz/buildflags/buildflags.gni")

import("//components/embedder_support/snipe_args.gni")
'@
    if ($gn -notmatch [regex]::Escape($gnFind)) { throw "startup/BUILD.gn import anchor not found" }
    $gn = $gn.Replace($gnFind, $gnReplace)
    Set-Content -LiteralPath $buildGn -Value $gn -NoNewline
    Write-Host "startup/BUILD.gn snipe_args.gni import added"
} else {
    Write-Host "startup/BUILD.gn snipe_args.gni already imported"
}

if ($gn -notmatch 'snipe_forced_os_marker == "ReactOS/0.3"') {
    $gnFind = "source_set(`"impl`") {`r`n  sources = ["
    $gnReplace = @"
source_set("impl") {
  if (snipe_forced_os_marker == "ReactOS/0.3") {
    defines = [ "SNIPE_REACTOS_REQUIRED_NO_SANDBOX" ]
  }

  sources = [
"@
    if ($gn -notmatch [regex]::Escape($gnFind)) {
        $gnFind = "source_set(`"impl`") {`n  sources = ["
        $gnReplace = $gnReplace -replace "`r`n", "`n"
    }
    if ($gn -notmatch [regex]::Escape($gnFind.TrimEnd())) {
        throw "startup/BUILD.gn anchor not found"
    }
    $gn = $gn.Replace($gnFind, $gnReplace)
    Set-Content -LiteralPath $buildGn -Value $gn -NoNewline
    Write-Host "startup/BUILD.gn patched"
} else {
    Write-Host "startup/BUILD.gn already patched"
}

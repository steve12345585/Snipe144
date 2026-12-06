# SnipeBrowser - XP SKU User-Agent platform fix.
#
# OCA on XP reports NT 10.0 and often x64 architecture, so Chromium builds
# "Windows NT 10.0; Win64; x64". snipe_forced_os_marker handles WinXP/2600;
# this forces (Windows NT 10.0) with no Win64/WOW64 suffix on XP SKU builds.
#
# Safe to re-run (idempotent).

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\config-win.ps1"

$uaPath = Join-Path $Script:ChromiumSrc "components\embedder_support\user_agent_utils.cc"
$marker = "SnipeBrowser XP SKU: OCA version lie reports x64"
$text = Get-Content -LiteralPath $uaPath -Raw
if ($text -match [regex]::Escape($marker)) {
    Write-Host "user_agent_utils.cc XP UA platform fix already patched"
    exit 0
}

$find = @'
#elif BUILDFLAG(IS_WIN)
  base::win::OSInfo* os_info = base::win::OSInfo::GetInstance();
  if (os_info->IsWowX86OnAMD64()) {
    cpuinfo = "WOW64";
  } else {
    base::win::OSInfo::WindowsArchitecture windows_architecture =
        os_info->GetArchitecture();
    if (windows_architecture == base::win::OSInfo::X64_ARCHITECTURE) {
      cpuinfo = "Win64; x64";
    } else if (windows_architecture == base::win::OSInfo::IA64_ARCHITECTURE) {
      cpuinfo = "Win64; IA64";
    }
  }
'@

$replace = @'
#elif BUILDFLAG(IS_WIN)
#if defined(SNIPE_FORCED_OS_MARKER)
  // SnipeBrowser XP SKU: OCA version lie reports x64; native binary is x86.
  (void)cpuinfo;
#else
  base::win::OSInfo* os_info = base::win::OSInfo::GetInstance();
  if (os_info->IsWowX86OnAMD64()) {
    cpuinfo = "WOW64";
  } else {
    base::win::OSInfo::WindowsArchitecture windows_architecture =
        os_info->GetArchitecture();
    if (windows_architecture == base::win::OSInfo::X64_ARCHITECTURE) {
      cpuinfo = "Win64; x64";
    } else if (windows_architecture == base::win::OSInfo::IA64_ARCHITECTURE) {
      cpuinfo = "Win64; IA64";
    }
  }
#endif  // SNIPE_FORCED_OS_MARKER
'@

if ($text -notmatch [regex]::Escape($find)) {
    throw "BuildCpuInfo anchor not found in $uaPath"
}
$text = $text.Replace($find, $replace)
Set-Content -LiteralPath $uaPath -Value $text -NoNewline
Write-Host "user_agent_utils.cc patched (XP SKU: no Win64/x64 in UA platform)"

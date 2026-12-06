# SnipeBrowser ReactOS - THICK breadcrumbs for screenshot-only VM debugging
#
# Writes TWO logs beside the exe (via launcher SNIPE_BREADCRUMB):
#   snipe_reactos_breadcrumb.log   — full detail + pid/tid
#   snipe_reactos_crumb_short.log  — ONE short token per line (READ THIS IN SCREENSHOTS)
#
# Short token legend (keep Notepad open on crumb_short.log):
#   E0..E9 / Lx / OK:dll / MISS:dll / P:browser / CPAD-OFF / …
#
# Usage:
#   .\ReactOS\scripts\apply-reactos-breadcrumbs.ps1
#   .\ReactOS\scripts\apply-reactos-breadcrumbs.ps1 -ChromiumSrc C:\supermium\src

param(
    [string]$ChromiumSrc = "C:\supermium\src"
)

$ErrorActionPreference = "Stop"

$ReactOSRoot = Split-Path $PSScriptRoot -Parent
$headerSrc = Join-Path $ReactOSRoot "patches\snipe_reactos_early_log_win.h"
if (-not (Test-Path $headerSrc)) {
    throw "Missing breadcrumb header: $headerSrc"
}

if (-not (Test-Path $ChromiumSrc)) {
    throw "Chromium/Supermium tree not found: $ChromiumSrc"
}

$src = $ChromiumSrc
$incCommon = '#include "chrome/common/snipe_reactos_early_log_win.h"'
$incContent = '#include "content/app/snipe_reactos_early_log_win.h"'
$incBase = '#include "base/snipe_reactos_early_log_win.h"'
$incCrash = '#include "chrome/common/snipe_reactos_early_log_win.h"'

function Ensure-Include([string]$text, [string]$afterInclude, [string]$newInclude) {
    if ($text -match [regex]::Escape($newInclude)) { return $text }
    if ($text -match [regex]::Escape($afterInclude)) {
        return $text.Replace($afterInclude, "$afterInclude`r`n$newInclude")
    }
    return $null
}

function Ensure-IncludeAnywhere([string]$text, [string]$newInclude) {
    if ($text -match [regex]::Escape($newInclude)) { return $text }
    if ($text -match '(?m)^#include ') {
        return [regex]::Replace($text, '(?m)^(#include .+)$', "`$1`r`n$newInclude", 1)
    }
    return "$newInclude`r`n$text"
}

Write-Host "ReactOS THICK breadcrumbs (screenshot short log)"
Write-Host "  Tree: $src"
Write-Host "  Header: $headerSrc"

# Always refresh header copies
$dsts = @(
    (Join-Path $src "chrome\common\snipe_reactos_early_log_win.h"),
    (Join-Path $src "content\app\snipe_reactos_early_log_win.h"),
    (Join-Path $src "base\snipe_reactos_early_log_win.h")
)
foreach ($dst in $dsts) {
    $dir = Split-Path $dst -Parent
    if (Test-Path $dir) {
        Copy-Item -Force $headerSrc $dst
        Write-Host "  Copied -> $dst"
    } else {
        Write-Host "  SKIP copy (no dir): $dir" -ForegroundColor Yellow
    }
}

# --- E0 chrome_elf (thick) ---
$elfPath = Join-Path $src "chrome\chrome_elf\chrome_elf_main.cc"
if (Test-Path $elfPath) {
    $elfText = Get-Content -LiteralPath $elfPath -Raw
    $patched = Ensure-Include $elfText '#include "chrome/chrome_elf/chrome_elf_main.h"' $incCommon
    if ($null -eq $patched) { $patched = Ensure-IncludeAnywhere $elfText $incCommon }

    # Strip old thin E0 if present, reinject thick block
    $patched = $patched -replace '(?m)^\s*SnipeReactosEarlyLog\("E0 chrome_elf DllMain PROCESS_ATTACH"\);\r?\n', ''
    $patched = $patched -replace '(?m)^\s*SnipeReactosCrumb\("E0"[^\n]*\);\r?\n', ''
    $patched = $patched -replace '(?m)^\s*SnipeReactosCrumb\("E0a"[^\n]*\);\r?\n', ''
    $patched = $patched -replace '(?m)^\s*SnipeReactosCrumb\("E0b"[^\n]*\);\r?\n', ''
    $patched = $patched -replace '(?m)^\s*SnipeReactosCrumb\("E0c"[^\n]*\);\r?\n', ''

    $find = @'
  if (reason == DLL_PROCESS_ATTACH) {
    install_static::InitializeProductDetailsForPrimaryModule();
'@
    $repl = @'
  if (reason == DLL_PROCESS_ATTACH) {
    SnipeReactosCrumb("E0", "E0 chrome_elf DllMain PROCESS_ATTACH");
    install_static::InitializeProductDetailsForPrimaryModule();
    SnipeReactosCrumb("E0a", "E0a InitializeProductDetails done");
'@
    if ($patched -match [regex]::Escape($find.Trim())) {
        $patched = $patched.Replace($find, $repl)
    } else {
        Write-Host "WARN E0 product-details anchor soft" -ForegroundColor Yellow
    }

    if ($patched -match 'install_static::InitializeProcessType\(\);' -and
        $patched -notmatch 'E0b InitializeProcessType') {
        $patched = $patched.Replace(
            'install_static::InitializeProcessType();',
            "install_static::InitializeProcessType();`r`n    SnipeReactosCrumb(`"E0b`", `"E0b InitializeProcessType done`");")
    }

    if ($patched -match 'elf_security::EarlyBrowserSecurity\(\);' -and
        $patched -notmatch 'E0c EarlyBrowserSecurity') {
        $patched = $patched.Replace(
            'elf_security::EarlyBrowserSecurity();',
            "SnipeReactosCrumb(`"E0c`", `"E0c EarlyBrowserSecurity enter`");`r`n        elf_security::EarlyBrowserSecurity();`r`n        SnipeReactosCrumb(`"E0d`", `"E0d EarlyBrowserSecurity done`");")
    }

    if ($patched -match 'SignalInitializeCrashReporting\(\);' -and
        $patched -notmatch 'E0e SignalInitializeCrashReporting') {
        # Only first non-browser path in elf — annotate carefully
        $patched = [regex]::Replace(
            $patched,
            '(else if \(!install_static::IsCrashpadHandlerProcess\(\)\) \{\r?\n\s*)SignalInitializeCrashReporting\(\);',
            "`$1SnipeReactosCrumb(`"E0e`", `"E0e SignalInitializeCrashReporting`");`r`n      SignalInitializeCrashReporting();",
            1)
    }

    Set-Content -LiteralPath $elfPath -Value $patched -NoNewline
    Write-Host "OK   E0 thick chrome_elf_main.cc" -ForegroundColor Green
} else {
    Write-Host "SKIP E0 (no chrome_elf_main.cc)" -ForegroundColor Yellow
}

# --- E1 wWinMain thick trail ---
$exePath = Join-Path $src "chrome\app\chrome_exe_main_win.cc"
if (Test-Path $exePath) {
    $exeText = Get-Content -LiteralPath $exePath -Raw
    $patched = Ensure-Include $exeText '#include "chrome/app/chrome_exe_main_win.h"' $incCommon
    if ($null -eq $patched) { $patched = Ensure-IncludeAnywhere $exeText $incCommon }

    $patched = $patched -replace '(?m)^\s*SnipeReactosEarlyLog\("E1 wWinMain enter"\);\r?\n', ''
    $patched = $patched -replace '(?m)^\s*SnipeReactosCrumb\("E1"[^\n]*\);\r?\n', ''

    $find = @'
#endif  // !defined(WIN_CONSOLE_APP)
  SwitchToLFHeap();
'@
    # File may already have E1 before SwitchToLFHeap — normalize
    if ($patched -match 'SwitchToLFHeap\(\);' -and $patched -notmatch 'SnipeReactosCrumb\("E1"') {
        $patched = [regex]::Replace(
            $patched,
            '(#endif  // !defined\(WIN_CONSOLE_APP\)\r?\n)\s*(SwitchToLFHeap\(\);)',
            "`$1  SnipeReactosCrumb(`"E1`", `"E1 wWinMain enter`");`r`n  `$2`r`n  SnipeReactosCrumb(`"E1a`", `"E1a SwitchToLFHeap done`");",
            1)
    } elseif ($patched -match 'SwitchToLFHeap\(\);' -and $patched -notmatch 'E1a SwitchToLFHeap') {
        $patched = $patched.Replace(
            'SwitchToLFHeap();',
            "SwitchToLFHeap();`r`n  SnipeReactosCrumb(`"E1a`", `"E1a SwitchToLFHeap done`");")
        if ($patched -notmatch 'SnipeReactosCrumb\("E1"') {
            $patched = [regex]::Replace(
                $patched,
                '(#endif  // !defined\(WIN_CONSOLE_APP\)\r?\n)',
                "`$1  SnipeReactosCrumb(`"E1`", `"E1 wWinMain enter`");`r`n",
                1)
        }
    }

    if ($patched -match 'SetCwdForBrowserProcess\(\);' -and $patched -notmatch 'E1b SetCwd') {
        $patched = $patched.Replace(
            'SetCwdForBrowserProcess();',
            "SnipeReactosCrumb(`"E1b`", `"E1b SetCwdForBrowserProcess`");`r`n  SetCwdForBrowserProcess();")
    }
    if ($patched -match 'install_static::InitializeFromPrimaryModule\(\);' -and
        $patched -notmatch 'E1c InitializeFromPrimary') {
        $patched = $patched.Replace(
            'install_static::InitializeFromPrimaryModule();',
            "install_static::InitializeFromPrimaryModule();`r`n  SnipeReactosCrumb(`"E1c`", `"E1c InitializeFromPrimaryModule`");")
    }
    if ($patched -match 'base::CommandLine::Init\(0, nullptr\);' -and
        $patched -notmatch 'E1d CommandLine::Init') {
        $patched = $patched.Replace(
            'base::CommandLine::Init(0, nullptr);',
            "SnipeReactosCrumb(`"E1d`", `"E1d CommandLine::Init`");`r`n  base::CommandLine::Init(0, nullptr);`r`n  SnipeReactosCrumb(`"E1e`", `"E1e CommandLine::Init done`");")
    }
    if ($patched -match 'SignalChromeElf\(\);' -and $patched -notmatch 'E1f SignalChromeElf') {
        $patched = $patched.Replace(
            'SignalChromeElf();',
            "SnipeReactosCrumb(`"E1f`", `"E1f SignalChromeElf`");`r`n  SignalChromeElf();")
    }
    if ($patched -match 'VLOG\(1\) << "About to load main DLL\.";' -and
        $patched -notmatch 'E1g About to load main DLL') {
        $patched = $patched.Replace(
            'VLOG(1) << "About to load main DLL.";',
            "SnipeReactosCrumb(`"E1g`", `"E1g About to load main DLL`");`r`n  VLOG(1) << `"About to load main DLL.`";")
    }
    if ($patched -match 'MainDllLoader\* loader = MakeMainDllLoader\(\);' -and
        $patched -notmatch 'E1h MakeMainDllLoader') {
        $patched = $patched.Replace(
            'MainDllLoader* loader = MakeMainDllLoader();',
            "SnipeReactosCrumb(`"E1h`", `"E1h MakeMainDllLoader`");`r`n  MainDllLoader* loader = MakeMainDllLoader();")
    }
    if ($patched -match 'int rc = loader->Launch\(instance, exe_entry_point_ticks\);' -and
        $patched -notmatch 'E1i loader->Launch') {
        $patched = $patched.Replace(
            'int rc = loader->Launch(instance, exe_entry_point_ticks);',
            "SnipeReactosCrumb(`"E1i`", `"E1i loader->Launch enter`");`r`n  int rc = loader->Launch(instance, exe_entry_point_ticks);`r`n  SnipeReactosCrumb(`"E1j`", `"E1j loader->Launch returned`");")
    }

    Set-Content -LiteralPath $exePath -Value $patched -NoNewline
    Write-Host "OK   E1 thick chrome_exe_main_win.cc" -ForegroundColor Green
} else {
    Write-Host "SKIP E1" -ForegroundColor Yellow
}

# --- E2 chrome.dll load (fix OK-only-on-success) ---
$loaderPath = Join-Path $src "chrome\app\main_dll_loader_win.cc"
if (Test-Path $loaderPath) {
    $loaderText = Get-Content -LiteralPath $loaderPath -Raw
    $patched = Ensure-Include $loaderText '#include "chrome/app/main_dll_loader_win.h"' $incCommon
    if ($null -eq $patched) { $patched = Ensure-IncludeAnywhere $loaderText $incCommon }

    # Remove prior thin/broken E2 lines
    $patched = $patched -replace '(?m)^\s*SnipeReactosEarlyLog\("E2 chrome\.dll[^\"]*"\);\r?\n', ''
    $patched = $patched -replace '(?m)^\s*SnipeReactosCrumb\("E2[^\"]*"[^\n]*\);\r?\n', ''

    if ($patched -match 'HMODULE dll = LoadModuleWithDirectory' -and
        $patched -notmatch 'E2a LoadModuleWithDirectory') {
        $patched = $patched.Replace(
            'HMODULE dll = LoadModuleWithDirectory(*module, cmd_line, is_browser,
                                        preread_begin_ticks, preread_end_ticks);',
            "SnipeReactosCrumb(`"E2a`", `"E2a LoadModuleWithDirectory enter`");`r`n  HMODULE dll = LoadModuleWithDirectory(*module, cmd_line, is_browser,`r`n                                        preread_begin_ticks, preread_end_ticks);")
    }

    # Wrap LoadLibraryExW in LoadModuleWithDirectory
    if ($patched -match 'HMODULE handle = ::LoadLibraryExW\(module\.value\(\)\.c_str\(\)' -and
        $patched -notmatch 'E2b LoadLibraryExW chrome.dll') {
        $patched = $patched.Replace(
            'HMODULE handle = ::LoadLibraryExW(module.value().c_str(), nullptr,
                                    LOAD_WITH_ALTERED_SEARCH_PATH);',
            "SnipeReactosCrumb(`"E2b`", `"E2b LoadLibraryExW chrome.dll`");`r`n  HMODULE handle = ::LoadLibraryExW(module.value().c_str(), nullptr,`r`n                                    LOAD_WITH_ALTERED_SEARCH_PATH);`r`n  if (handle) {`r`n    SnipeReactosCrumb(`"E2c`", `"E2c LoadLibraryExW handle OK`");`r`n  } else {`r`n    SnipeReactosCrumb(`"E2FAIL`", `"E2FAIL LoadLibraryExW returned null`");`r`n  }")
    }

    if ($patched -match 'if \(!dll\) \{' -and $patched -match 'Failed to load Chrome DLL') {
        $patched = [regex]::Replace(
            $patched,
            '(if \(!dll\) \{\r?\n)',
            "`$1    SnipeReactosCrumb(`"E2FAIL`", `"E2 chrome.dll LoadLibrary FAILED`");`r`n",
            1)
        # Ensure success crumb only after the failure block
        if ($patched -notmatch 'E2OK chrome.dll loaded') {
            $patched = [regex]::Replace(
                $patched,
                '(if \(!dll\) \{[\s\S]*?\n  \})(\r?\n  return dll;)',
                "`$1`r`n  SnipeReactosCrumb(`"E2OK`", `"E2 chrome.dll loaded OK`");`$2",
                1)
        }
    }

    Set-Content -LiteralPath $loaderPath -Value $patched -NoNewline
    Write-Host "OK   E2 thick main_dll_loader_win.cc" -ForegroundColor Green
} else {
    Write-Host "SKIP E2" -ForegroundColor Yellow
}

# --- B1 / PROC CommonEarlyInitialization ---
$delegatePath = Join-Path $src "chrome\app\chrome_main_delegate.cc"
if (Test-Path $delegatePath) {
    $dText = Get-Content -LiteralPath $delegatePath -Raw
    $patched = Ensure-Include $dText '#include "chrome/common/buildflags.h"' $incCommon
    if ($null -eq $patched) { $patched = Ensure-IncludeAnywhere $dText $incCommon }

    if ($dText -match 'PROC enter' -or $dText -match 'SnipeReactosLogProcess' -or $dText -match 'P:browser') {
        # Upgrade EarlyLog-style to Crumb if needed
        if ($patched -match 'SnipeReactosEarlyLog\(buf\)' -and $patched -match 'PROC enter') {
            $patched = $patched.Replace(
                'SnipeReactosEarlyLog(buf);',
                'SnipeReactosLogProcess("enter", process_type.empty() ? "browser" : process_type.c_str());')
            # Remove the old wsprintf block if now duplicated — soft leave as-is if complex
        }
        Write-Host "OK   B1 already present (refresh include)" -ForegroundColor Green
    } else {
        $find = @'
void ChromeMainDelegate::CommonEarlyInitialization() {
  const base::CommandLine* const command_line =
      base::CommandLine::ForCurrentProcess();
  std::string process_type =
      command_line->GetSwitchValueASCII(switches::kProcessType);
  bool is_browser_process = process_type.empty();
'@
        $repl = @'
void ChromeMainDelegate::CommonEarlyInitialization() {
  const base::CommandLine* const command_line =
      base::CommandLine::ForCurrentProcess();
  std::string process_type =
      command_line->GetSwitchValueASCII(switches::kProcessType);
  bool is_browser_process = process_type.empty();
#if BUILDFLAG(IS_WIN)
  SnipeReactosLogProcess("enter",
                         process_type.empty() ? "browser" : process_type.c_str());
  SnipeReactosCrumb("B1", "B1 CommonEarlyInitialization");
#endif
'@
        if ($patched -match [regex]::Escape($find.Trim())) {
            $patched = $patched.Replace($find, $repl)
            Write-Host "OK   B1 chrome_main_delegate.cc" -ForegroundColor Green
        } else {
            Write-Host "WARN B1 CommonEarlyInitialization anchor not found" -ForegroundColor Yellow
        }
    }
    Set-Content -LiteralPath $delegatePath -Value $patched -NoNewline
} else {
    Write-Host "SKIP B1" -ForegroundColor Yellow
}

# --- Crashpad skip crumb ---
$cpad = Join-Path $src "components\crash\core\app\crashpad_win.cc"
if (Test-Path $cpad) {
    $cText = Get-Content -LiteralPath $cpad -Raw
    if ($cText -match 'SNIPE_DISABLE_CRASHPAD' -and $cText -notmatch 'CPAD-OFF') {
        $patched = Ensure-IncludeAnywhere $cText $incCrash
        # Prefer chrome/common path; crashpad may not like chrome include — use base copy instead
        $patched = $patched.Replace($incCrash, '#include "base/snipe_reactos_early_log_win.h"')
        if ($patched -notmatch 'base/snipe_reactos_early_log_win.h') {
            $patched = Ensure-IncludeAnywhere $cText '#include "base/snipe_reactos_early_log_win.h"'
        }
        $patched = [regex]::Replace(
            $patched,
            '(if \(env_early->HasVar\("SNIPE_DISABLE_CRASHPAD"\)\) \{\r?\n)',
            "`$1    SnipeReactosCrumb(`"CPAD-OFF`", `"CPAD-OFF SNIPE_DISABLE_CRASHPAD`");`r`n",
            1)
        Set-Content -LiteralPath $cpad -Value $patched -NoNewline
        Write-Host "OK   CPAD-OFF crashpad_win.cc" -ForegroundColor Green
    } elseif ($cText -match 'CPAD-OFF') {
        Write-Host "OK   CPAD-OFF already present"
    } else {
        Write-Host "WARN crashpad disable env not found" -ForegroundColor Yellow
    }
}

# --- DLL: base/native_library_win.cc ---
$natPath = Join-Path $src "base\native_library_win.cc"
if (Test-Path $natPath) {
    $nText = Get-Content -LiteralPath $natPath -Raw
    if ($nText -match 'SNIPE_REACTOS_DLL') {
        # Refresh wrappers if still raw LoadLibrary
        $patched = $nText
        if ($patched -notmatch [regex]::Escape($incBase)) {
            $patched = Ensure-IncludeAnywhere $patched $incBase
        }
        Copy-Item -Force $headerSrc (Join-Path $src "base\snipe_reactos_early_log_win.h")
        if ($patched -match 'LoadLibraryExW' -and $patched -notmatch 'SnipeReactosLoadLibraryExW') {
            $patched = [regex]::Replace($patched, '(?<!SnipeReactos)(::)?LoadLibraryExW\(', 'SnipeReactosLoadLibraryExW(')
            $patched = [regex]::Replace($patched, '(?<!SnipeReactos)(::)?LoadLibraryW\(', 'SnipeReactosLoadLibraryW(')
        }
        Set-Content -LiteralPath $natPath -Value $patched -NoNewline
        Write-Host "OK   DLL native_library refreshed" -ForegroundColor Green
    } else {
        $patched = $nText
        if ($patched -notmatch [regex]::Escape($incBase)) {
            if ($patched -match '(?m)^#include "base/native_library\.h"') {
                $patched = $patched -replace '(?m)^(#include "base/native_library\.h")', "`$1`r`n$incBase"
            } else {
                $patched = "$incBase`r`n$patched"
            }
        }
        $dllBanner = "// SNIPE_REACTOS_DLL - log every LoadNativeLibrary path (ReactOS/BREADCRUMBS.md)`r`n"
        if ($patched -notmatch 'SNIPE_REACTOS_DLL') {
            $patched = $dllBanner + $patched
        }
        if ($patched -match 'LoadLibraryExW' -and $patched -notmatch 'SnipeReactosLoadLibraryExW') {
            $patched = [regex]::Replace($patched, '(?<!SnipeReactos)(::)?LoadLibraryExW\(', 'SnipeReactosLoadLibraryExW(')
            $patched = [regex]::Replace($patched, '(?<!SnipeReactos)(::)?LoadLibraryW\(', 'SnipeReactosLoadLibraryW(')
        }
        Set-Content -LiteralPath $natPath -Value $patched -NoNewline
        Write-Host "OK   DLL native_library_win.cc wrapped" -ForegroundColor Green
    }
} else {
    Write-Host "SKIP DLL native_library_win.cc" -ForegroundColor Yellow
}

# --- content_main_runner ---
$cmr = Join-Path $src "content\app\content_main_runner_impl.cc"
if (Test-Path $cmr) {
    $cText = Get-Content -LiteralPath $cmr -Raw
    $patched = Ensure-IncludeAnywhere $cText $incContent
    if ($patched -match 'PROC content_main' -or $patched -match 'CM-RUN') {
        if ($patched -match 'SnipeReactosEarlyLog\("PROC content_main Run"\)') {
            $patched = $patched.Replace(
                'SnipeReactosEarlyLog("PROC content_main Run");',
                'SnipeReactosCrumb("CM-RUN", "PROC content_main Run");')
        }
        Write-Host "OK   content_main refreshed" -ForegroundColor Green
    } else {
        if ($patched -match 'ContentMainRunnerImpl::Run' -and $patched -notmatch 'CM-RUN') {
            $patched = $patched -replace `
                '(int ContentMainRunnerImpl::Run\([^\)]*\) \{)', `
                "`$1`r`n#if BUILDFLAG(IS_WIN)`r`n  SnipeReactosCrumb(`"CM-RUN`", `"PROC content_main Run`");`r`n#endif"
            Write-Host "OK   content_main_runner_impl.cc" -ForegroundColor Green
        } else {
            Write-Host "WARN content_main Run anchor soft-miss" -ForegroundColor Yellow
        }
    }
    Set-Content -LiteralPath $cmr -Value $patched -NoNewline
}

Write-Host ""
Write-Host "Thick breadcrumbs applied." -ForegroundColor Cyan
Write-Host "  FULL:  logs\snipe_reactos_breadcrumb.log"
Write-Host "  SHORT: logs\snipe_reactos_crumb_short.log  <-- screenshot THIS"
Write-Host "Also run: .\ReactOS\scripts\apply-reactos-win32-stubs.ps1"

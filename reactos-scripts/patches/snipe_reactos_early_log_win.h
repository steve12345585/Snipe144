// Copyright 2026 SnipeBrowser
// ReactOS early breadcrumb log — safe before base::Logging init.
// Prefer %SNIPE_BREADCRUMB%, else <exe>\logs\, else %TEMP%.
//
// TWO files (screenshot-friendly on ReactOS Notepad):
//   snipe_reactos_breadcrumb.log  — full detail
//   snipe_reactos_crumb_short.log — ONE short token per line (read this in screenshots)

#ifndef SNIPE_REACTOS_EARLY_LOG_WIN_H_
#define SNIPE_REACTOS_EARLY_LOG_WIN_H_

#include <windows.h>

static inline void SnipeReactosWriteLine(const wchar_t* path,
                                         const char* prefix,
                                         const char* msg) {
  if (!path || !path[0] || !msg) {
    return;
  }
  // IMPORTANT (ReactOS): FILE_APPEND_DATA often does NOT append — each write
  // restarts at offset 0 and clobbers prior crumbs (leaves garbage tails like
  // "1100 dnsapi.dll"). Use GENERIC_WRITE + explicit seek-to-EOF instead.
  HANDLE file =
      CreateFileW(path, GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE,
                  nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (file == INVALID_HANDLE_VALUE) {
    return;
  }
  SetFilePointer(file, 0, nullptr, FILE_END);
  // RC54 dump: truncated short tokens like "-THROT!" / "-REG" — concurrent
  // seek-EOF + WriteFile races across processes (GENERIC_WRITE). Prefer one
  // WriteFile for the whole line so a single write is less likely to leave a
  // mid-token fragment. FILE_APPEND_DATA is atomic on Win32 but historically
  // restarts at offset 0 on ReactOS — do not switch without VM re-check.
  DWORD written = 0;
  char line[768];
  line[0] = 0;
  if (prefix && prefix[0]) {
    lstrcpynA(line, prefix, (int)sizeof(line) - 4);
  }
  if (msg && msg[0]) {
    const int used = lstrlenA(line);
    lstrcpynA(line + used, msg, (int)sizeof(line) - used - 3);
  }
  {
    const int used = lstrlenA(line);
    if (used + 2 < (int)sizeof(line)) {
      line[used] = '\r';
      line[used + 1] = '\n';
      line[used + 2] = 0;
      WriteFile(file, line, (DWORD)(used + 2), &written, nullptr);
    }
  }
  // RC39: FlushFileBuffers on every EXT-URL crumb starved the UI thread on
  // ReactOS (hundreds of filter-list loads → open/write/flush/close ×2).
  // Flush periodically so crashes still capture recent crumbs.
  static LONG s_writes = 0;
  if ((InterlockedIncrement(&s_writes) % 40) == 0) {
    FlushFileBuffers(file);
  }
  CloseHandle(file);
}

// LOAD_LIBRARY_SEARCH_* (0x100/0x1000/0x800 etc.) need Vista+. On ReactOS/NT5
// they can misbehave; strip them and use plain LoadLibraryEx flags.
static inline bool SnipeReactosOsIsVistaOrNewer() {
  OSVERSIONINFOW vi;
  ZeroMemory(&vi, sizeof(vi));
  vi.dwOSVersionInfoSize = sizeof(vi);
  if (!GetVersionExW(&vi)) {
    return false;
  }
  return vi.dwMajorVersion >= 6;
}

static inline DWORD SnipeReactosSanitizeLoadFlags(DWORD flags) {
  if (SnipeReactosOsIsVistaOrNewer()) {
    return flags;
  }
  const DWORD kSearchFlags =
      0x00000100u |  // LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR
      0x00001000u |  // LOAD_LIBRARY_SEARCH_DEFAULT_DIRS
      0x00000800u |  // LOAD_LIBRARY_SEARCH_SYSTEM32
      0x00000200u |  // LOAD_LIBRARY_SEARCH_APPLICATION_DIR
      0x00000400u;   // LOAD_LIBRARY_SEARCH_USER_DIRS
  return flags & ~kSearchFlags;
}

static inline void SnipeReactosResolveLogPaths(wchar_t* full_path,
                                               wchar_t* short_path) {
  full_path[0] = 0;
  short_path[0] = 0;

  wchar_t base[MAX_PATH + 64];
  base[0] = 0;

  DWORD n = GetEnvironmentVariableW(L"SNIPE_BREADCRUMB", base, MAX_PATH);
  if (n > 0 && n < MAX_PATH) {
    // Launcher sets full breadcrumb path; derive short sibling.
    lstrcpynW(full_path, base, MAX_PATH);
    lstrcpynW(short_path, base, MAX_PATH);
    wchar_t* slash = wcsrchr(short_path, L'\\');
    if (slash) {
      *(slash + 1) = 0;
      lstrcatW(short_path, L"snipe_reactos_crumb_short.log");
    } else {
      short_path[0] = 0;
    }
    return;
  }

  n = GetModuleFileNameW(nullptr, base, MAX_PATH);
  if (n > 0 && n < MAX_PATH) {
    wchar_t* slash = wcsrchr(base, L'\\');
    if (slash) {
      *(slash + 1) = 0;
      lstrcatW(base, L"logs\\");
      CreateDirectoryW(base, nullptr);
      lstrcpynW(full_path, base, MAX_PATH);
      lstrcatW(full_path, L"snipe_reactos_breadcrumb.log");
      lstrcpynW(short_path, base, MAX_PATH);
      lstrcatW(short_path, L"snipe_reactos_crumb_short.log");
      return;
    }
  }

  n = GetTempPathW(MAX_PATH, base);
  if (n > 0 && n < MAX_PATH) {
    lstrcpynW(full_path, base, MAX_PATH);
    lstrcatW(full_path, L"snipe_reactos_breadcrumb.log");
    lstrcpynW(short_path, base, MAX_PATH);
    lstrcatW(short_path, L"snipe_reactos_crumb_short.log");
  }
}

// RC50: after first paint, full density. Before: keep milestones/fails/GPU
// trail (~enough to spot regressions) and thin the rest to ~10%.
inline LONG* SnipeReactosFirstPaintSeenStorage() {
  static LONG seen = 0;
  return &seen;
}

inline bool SnipeReactosFirstPaintSeen() {
  return InterlockedCompareExchange(SnipeReactosFirstPaintSeenStorage(), 0,
                                    0) != 0;
}

static inline bool SnipeReactosTokStarts(const char* tok, const char* pref) {
  if (!tok || !pref) {
    return false;
  }
  while (*pref) {
    if (*tok++ != *pref++) {
      return false;
    }
  }
  return true;
}

static inline bool SnipeReactosTokHas(const char* tok, const char* needle) {
  if (!tok || !needle || !needle[0]) {
    return false;
  }
  for (const char* p = tok; *p; ++p) {
    const char* a = p;
    const char* b = needle;
    while (*a && *b && (*a == *b)) {
      ++a;
      ++b;
    }
    if (!*b) {
      return true;
    }
  }
  return false;
}

// RC72 SOP: only protected short tokens (PROTECTED-BREADCRUMBS.md) plus new
// SK- (socket loss) and MEM- (memory spin) probes. Silences pre-RC67 noise
// (UI-P/EXT-URL/RPL/GPL/…) without deleting every call site.
static inline bool SnipeReactosIsProtectedOrProbeCrumb(const char* short_tok) {
  if (!short_tok || !short_tok[0]) {
    return false;
  }
  if (SnipeReactosTokStarts(short_tok, "SK-") ||
      SnipeReactosTokStarts(short_tok, "MEM-") ||
      SnipeReactosTokStarts(short_tok, "NS-") ||
      SnipeReactosTokStarts(short_tok, "VEH-") ||
      SnipeReactosTokStarts(short_tok, "UI-HB") ||
      SnipeReactosTokStarts(short_tok, "DISP-") ||
      SnipeReactosTokStarts(short_tok, "OW-FIX") ||
      SnipeReactosTokStarts(short_tok, "OW-UNREG") ||
      SnipeReactosTokStarts(short_tok, "OW-CB") ||
      SnipeReactosTokStarts(short_tok, "P:")) {
    return true;
  }
  static const char* kExact[] = {
      "BAKE",         "CMDLEN",      "CM-RUN",       "PAINT-OK",
      "PAINT-BLIT",   "FP-ARM",      "UT-ENTER",     "NAV-NET",
      "NAV-THROT",    "NAV-THROT!",  "NAV-MOJO",     "NAV-MOJO!",
      "NAV-STALL",    "NAV-HSTALL",  "NAV-REQFAIL",  "NAV-FAILREQ",
      "E0",           "E1",          "E2a",          "E2-NOPR",
      "E2OK",         "E2FAIL",      "B1",           "B1!",
  };
  for (size_t i = 0; i < sizeof(kExact) / sizeof(kExact[0]); ++i) {
    if (lstrcmpA(short_tok, kExact[i]) == 0) {
      return true;
    }
  }
  return false;
}

// Legacy name — now aliases the RC72 protect/probe gate.
static inline bool SnipeReactosPreFpAlwaysKeep(const char* short_tok) {
  return SnipeReactosIsProtectedOrProbeCrumb(short_tok);
}

static inline bool SnipeReactosShouldWriteCrumb(const char* short_tok) {
  // RC72: filter always (pre- and post-FP), not only pre-first-paint.
  return SnipeReactosIsProtectedOrProbeCrumb(short_tok);
}

// Full detail + optional short token (keep short <= ~24 chars for Notepad wrap).
// Callers must pass a NUL-terminated short_tok (wsprintfA into a fixed buffer
// that fits + always set short_tok[sizeof-1]=0 after format).
static inline void SnipeReactosEarlyLogEx(const char* msg, const char* short_tok) {
  if (!msg) {
    return;
  }
  if (!SnipeReactosShouldWriteCrumb(short_tok)) {
    return;
  }
  // Local copy so concurrent callers cannot race a shared stack buffer while
  // we are writing (and guarantees trailing NUL even if caller forgot).
  char tok_copy[48];
  tok_copy[0] = 0;
  if (short_tok && short_tok[0]) {
    lstrcpynA(tok_copy, short_tok, (int)sizeof(tok_copy));
    tok_copy[sizeof(tok_copy) - 1] = 0;
  }
  OutputDebugStringA("SNIPE_REACTOS ");
  OutputDebugStringA(msg);
  OutputDebugStringA("\n");
  if (tok_copy[0]) {
    OutputDebugStringA("SNIPE_REACTOS_S ");
    OutputDebugStringA(tok_copy);
    OutputDebugStringA("\n");
  }

  wchar_t full_path[MAX_PATH + 64];
  wchar_t short_path[MAX_PATH + 64];
  SnipeReactosResolveLogPaths(full_path, short_path);

  char prefix[96];
  wsprintfA(prefix, "SNIPE_REACTOS pid=%u tid=%u ",
            (unsigned)GetCurrentProcessId(), (unsigned)GetCurrentThreadId());
  prefix[sizeof(prefix) - 1] = 0;

  if (full_path[0]) {
    SnipeReactosWriteLine(full_path, prefix, msg);
  }
  if (short_path[0] && tok_copy[0]) {
    // Short file: NO pid prefix — one token per line for screenshot reading.
    SnipeReactosWriteLine(short_path, nullptr, tok_copy);
  }
}

inline void SnipeReactosMarkFirstPaint(const char* why) {
  if (InterlockedExchange(SnipeReactosFirstPaintSeenStorage(), 1) == 0) {
    char buf[160];
    wsprintfA(buf, "first paint seen why=%.100s", why ? why : "?");
    // Flag already set → full density from here (including this crumb).
    SnipeReactosEarlyLogEx(buf, "FP-ARM");
  }
}

static inline void SnipeReactosEarlyLog(const char* msg) {
  SnipeReactosEarlyLogEx(msg, nullptr);
}

static inline void SnipeReactosCrumb(const char* short_tok, const char* detail) {
  SnipeReactosEarlyLogEx(detail ? detail : short_tok, short_tok);
}

// RC49 mega: process-wide arm + UI-tid-only pump/RunTask crumbs.
// RC46 bug: header `static LONG` was per-TU. RC48 bug: cap 800 killed ENTER
// while EXIT spam from all threads flooded the log.
inline LONG* SnipeReactosUiPumpArmedStorage() {
  static LONG armed = 0;
  return &armed;
}
inline DWORD* SnipeReactosUiPumpTidStorage() {
  static DWORD tid = 0;
  return &tid;
}
inline LONG* SnipeReactosUiPumpNStorage() {
  static LONG n = 0;
  return &n;
}
inline LONG* SnipeReactosUiTaskNStorage() {
  static LONG n = 0;
  return &n;
}
inline LONG* SnipeReactosPdbNStorage() {
  static LONG n = 0;
  return &n;
}

inline void SnipeReactosArmUiPumpTrace(const char* why) {
  const LONG prev = InterlockedExchange(SnipeReactosUiPumpArmedStorage(), 1);
  if (prev == 0) {
    InterlockedExchange(SnipeReactosUiPumpNStorage(), 0);
    InterlockedExchange(SnipeReactosUiTaskNStorage(), 0);
    InterlockedExchange(SnipeReactosPdbNStorage(), 0);
    *SnipeReactosUiPumpTidStorage() = GetCurrentThreadId();
    char buf[192];
    wsprintfA(buf, "UI pump trace ARMED why=%.100s tid=%lu", why ? why : "?",
              static_cast<unsigned long>(GetCurrentThreadId()));
    SnipeReactosCrumb("UI-PUMP-ARM", buf);
  }
}

inline bool SnipeReactosUiPumpTraceArmed() {
  return InterlockedCompareExchange(SnipeReactosUiPumpArmedStorage(), 0, 0) !=
         0;
}

inline bool SnipeReactosOnArmedUiThread() {
  if (!SnipeReactosUiPumpTraceArmed()) {
    return false;
  }
  const DWORD want = *SnipeReactosUiPumpTidStorage();
  return want != 0 && GetCurrentThreadId() == want;
}

// Soft-freeze laser retired (OW-FIX-NT5 fixed it). Keep UI-PUMP-ARM / UI-HB only.
inline void SnipeReactosUiPumpCrumb(const char* /*phase*/,
                                    const char* /*detail*/) {}

// Soft-freeze RunTask laser retired — was ~20k lines/session.
inline void SnipeReactosUiTaskCrumb(bool /*is_exit*/,
                                    const char* /*file*/,
                                    int /*line*/,
                                    const char* /*func*/) {}

// ProtoDatabase / LevelDB mega crumbs: see snipe_reactos_pdb_crumb.h/.cc
// (out-of-line so headers never pull Windows.h).

// High-volume paths (UBO filter lists) must not crumb every hit.
static inline bool SnipeReactosCrumbSample(int* counter,
                                           int keep_first,
                                           int every_n) {
  if (!counter) {
    return true;
  }
  ++(*counter);
  if (*counter <= keep_first) {
    return true;
  }
  return every_n > 0 && ((*counter) % every_n) == 0;
}

static inline void SnipeReactosLogDll(const char* phase, const char* name) {
  char buf[512];
  wsprintfA(buf, "DLL %s %s", phase ? phase : "?", name ? name : "(null)");

  // Basename-only short token: L:dnsapi / OK:dnsapi / MISS:dnsapi
  char short_tok[48];
  short_tok[0] = 0;
  const char* base = name ? name : "";
  const char* slash = nullptr;
  for (const char* p = base; *p; ++p) {
    if (*p == '\\' || *p == '/') {
      slash = p;
    }
  }
  if (slash) {
    base = slash + 1;
  }
  char leaf[32];
  lstrcpynA(leaf, base, 28);
  // strip .dll
  char* dot = nullptr;
  for (char* p = leaf; *p; ++p) {
    if (*p == '.') {
      dot = p;
    }
  }
  if (dot) {
    *dot = 0;
  }
  if (phase && phase[0] == 'l' && phase[1] == 'o' && phase[2] == 'a' &&
      phase[3] == 'd' && phase[4] == 0) {
    wsprintfA(short_tok, "L:%s", leaf[0] ? leaf : "?");
  } else if (phase && (lstrcmpA(phase, "loaded") == 0)) {
    wsprintfA(short_tok, "OK:%s", leaf[0] ? leaf : "?");
  } else if (phase && (lstrcmpA(phase, "MISSING") == 0)) {
    wsprintfA(short_tok, "MISS:%s", leaf[0] ? leaf : "?");
  } else if (phase && phase[0] == 'l' && phase[1] == 'o' && phase[2] == 'a' &&
             phase[3] == 'd' && phase[4] == 'E') {
    wsprintfA(short_tok, "Lx:%s", leaf[0] ? leaf : "?");
  } else {
    wsprintfA(short_tok, "D:%s", leaf[0] ? leaf : "?");
  }

  SnipeReactosEarlyLogEx(buf, short_tok);
}

static inline void SnipeReactosLogProcess(const char* phase, const char* name) {
  char buf[512];
  wsprintfA(buf, "PROC %s %s", phase ? phase : "?", name ? name : "(null)");
  char short_tok[48];
  wsprintfA(short_tok, "P:%s", name && name[0] ? name : "?");
  SnipeReactosEarlyLogEx(buf, short_tok);
}

// Basename of a LoadLibrary path (ASCII), lowercased into out (max out_chars).
static inline void SnipeReactosDllBasenameLower(const char* path,
                                                char* out,
                                                int out_chars) {
  out[0] = 0;
  if (!path || out_chars < 2) {
    return;
  }
  const char* base = path;
  for (const char* p = path; *p; ++p) {
    if (*p == '\\' || *p == '/') {
      base = p + 1;
    }
  }
  int i = 0;
  for (; base[i] && i < out_chars - 1; ++i) {
    char c = base[i];
    if (c >= 'A' && c <= 'Z') {
      c = (char)(c - 'A' + 'a');
    }
    out[i] = c;
  }
  out[i] = 0;
}

// Win10+ / enterprise probes ReactOS will never satisfy — fail closed,
// no real LoadLibrary (crumbs: STUB-MDM / STUB-DXC).
static inline bool SnipeReactosShouldStubSkipDll(const char* path_narrow) {
  char leaf[64];
  SnipeReactosDllBasenameLower(path_narrow, leaf, (int)sizeof(leaf));
  if (!leaf[0]) {
    return false;
  }
  if (lstrcmpA(leaf, "mdmregistration.dll") == 0) {
    SnipeReactosCrumb("STUB-MDM", "skip MDMRegistration.dll (no ROS/Win10 MDM)");
    return true;
  }
  if (lstrcmpA(leaf, "dxcore.dll") == 0) {
    SnipeReactosCrumb("STUB-DXC", "skip DXCore.dll (no ROS DXCore)");
    return true;
  }
  return false;
}

static inline HMODULE SnipeReactosLoadLibraryW(LPCWSTR path) {
  char narrow[420];
  narrow[0] = 0;
  if (path) {
    WideCharToMultiByte(CP_ACP, 0, path, -1, narrow, (int)sizeof(narrow) - 1,
                        nullptr, nullptr);
    narrow[sizeof(narrow) - 1] = 0;
  }
  if (SnipeReactosShouldStubSkipDll(narrow)) {
    SetLastError(ERROR_MOD_NOT_FOUND);
    return nullptr;
  }
  SnipeReactosLogDll("load", narrow[0] ? narrow : "(null)");
  HMODULE mod = ::LoadLibraryW(path);
  if (!mod) {
    char gle[64];
    wsprintfA(gle, "LoadLibraryW GLE=%u", (unsigned)GetLastError());
    SnipeReactosEarlyLog(gle);
  }
  SnipeReactosLogDll(mod ? "loaded" : "MISSING", narrow[0] ? narrow : "(null)");
  return mod;
}

static inline HMODULE SnipeReactosLoadLibraryExW(LPCWSTR path,
                                                HANDLE file,
                                                DWORD flags) {
  char narrow[420];
  narrow[0] = 0;
  if (path) {
    WideCharToMultiByte(CP_ACP, 0, path, -1, narrow, (int)sizeof(narrow) - 1,
                        nullptr, nullptr);
    narrow[sizeof(narrow) - 1] = 0;
  }
  if (SnipeReactosShouldStubSkipDll(narrow)) {
    SetLastError(ERROR_MOD_NOT_FOUND);
    return nullptr;
  }
  DWORD use_flags = SnipeReactosSanitizeLoadFlags(flags);
  if (use_flags != flags) {
    SnipeReactosCrumb("LL-NT5", "stripped LOAD_LIBRARY_SEARCH_* flags");
  }
  char phase[48];
  wsprintfA(phase, "loadEx flags=0x%08X", (unsigned)use_flags);
  SnipeReactosLogDll(phase, narrow[0] ? narrow : "(null)");
  HMODULE mod = ::LoadLibraryExW(path, file, use_flags);
  if (!mod) {
    char gle[80];
    wsprintfA(gle, "LoadLibraryExW GLE=%u", (unsigned)GetLastError());
    SnipeReactosEarlyLog(gle);
  }
  SnipeReactosLogDll(mod ? "loaded" : "MISSING", narrow[0] ? narrow : "(null)");
  return mod;
}

// Catch EXCEPTION_BREAKPOINT (CHECK/ImmediateCrash) and AV before DrWtsn —
// write eip + code so the crumb log names the death even without Appcrash.
static LONG WINAPI SnipeReactosVeh(EXCEPTION_POINTERS* info) {
  if (!info || !info->ExceptionRecord) {
    return EXCEPTION_CONTINUE_SEARCH;
  }
  const DWORD code = info->ExceptionRecord->ExceptionCode;
  if (code != EXCEPTION_BREAKPOINT && code != EXCEPTION_ACCESS_VIOLATION &&
      code != 0xC0000409 /* STATUS_STACK_BUFFER_OVERRUN */ &&
      code != 0x80000003) {
    return EXCEPTION_CONTINUE_SEARCH;
  }
  void* eip = info->ExceptionRecord->ExceptionAddress;
  static LONG n = 0;
  const LONG i = InterlockedIncrement(&n);
  // AV storms (RC62: 3k× same eip) bury the real trail — keep first 8 +
  // every 100th, always keep breakpoints.
  const bool keep = (code == EXCEPTION_BREAKPOINT || code == 0x80000003) ||
                    (i <= 8) || ((i % 100) == 0);
  if (!keep) {
    return EXCEPTION_CONTINUE_SEARCH;
  }
  char detail[128];
  if (code == EXCEPTION_ACCESS_VIOLATION &&
      info->ExceptionRecord->NumberParameters >= 2) {
    wsprintfA(detail, "VEH AV eip=%p acc=%p n=%ld", eip,
              reinterpret_cast<void*>(
                  info->ExceptionRecord->ExceptionInformation[1]),
              static_cast<long>(i));
  } else {
    wsprintfA(detail, "VEH code=0x%08lX eip=%p n=%ld",
              static_cast<unsigned long>(code), eip, static_cast<long>(i));
  }
  // Direct write — may run while logging is half-dead.
  SnipeReactosEarlyLog(detail);
  SnipeReactosCrumb("VEH-CRASH", detail);
  // First few AVs: regs + [esp] (RC63: pwrp TLS walk, junk ebx=0x70800000).
  if (code == EXCEPTION_ACCESS_VIOLATION && info->ContextRecord && i <= 3) {
#if defined(_M_IX86)
    CONTEXT* ctx = info->ContextRecord;
    void* ret = nullptr;
    if (ctx->Esp && (ctx->Esp & 3) == 0) {
      ret = *reinterpret_cast<void**>(ctx->Esp);
    }
    char regs[220];
    wsprintfA(regs,
              "VEH-REG ebx=%p esi=%p edi=%p eax=%p esp=%p ret=%p n=%ld",
              reinterpret_cast<void*>(ctx->Ebx),
              reinterpret_cast<void*>(ctx->Esi),
              reinterpret_cast<void*>(ctx->Edi),
              reinterpret_cast<void*>(ctx->Eax),
              reinterpret_cast<void*>(ctx->Esp), ret, static_cast<long>(i));
    SnipeReactosEarlyLog(regs);
    SnipeReactosCrumb("VEH-REG", regs);
#endif
  }
  return EXCEPTION_CONTINUE_SEARCH;
}

static inline void SnipeReactosInstallVeh() {
  static LONG once = 0;
  if (InterlockedCompareExchange(&once, 1, 0) != 0) {
    return;
  }
  if (::AddVectoredExceptionHandler(1, SnipeReactosVeh)) {
    SnipeReactosCrumb("VEH-ON", "AddVectoredExceptionHandler installed");
  } else {
    SnipeReactosCrumb("VEH-ON!", "AddVectoredExceptionHandler failed");
  }
}

#endif  // SNIPE_REACTOS_EARLY_LOG_WIN_H_

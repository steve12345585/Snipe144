// Copyright 2026 SnipeBrowser
// ReactOS Win32 API stubs — on top of OCA / progwrp.
// GetProcAddress probe: present → call real; missing → safe success + breadcrumb.

#ifndef SNIPE_REACTOS_WIN32_STUBS_H_
#define SNIPE_REACTOS_WIN32_STUBS_H_

#include <windows.h>

#include "chrome/common/snipe_reactos_early_log_win.h"

#ifndef ERROR_SUCCESS
#define ERROR_SUCCESS 0L
#endif

namespace snipe_reactos {

inline HMODULE Kernel32() {
  return GetModuleHandleW(L"kernel32.dll");
}

// Returns: 1 = present, 0 = missing. Logs once per API name.
inline bool ProbeExport(const char* name, FARPROC* out) {
  static char logged[16][64];
  static int logged_n = 0;

  FARPROC p = GetProcAddress(Kernel32(), name);
  bool already = false;
  for (int i = 0; i < logged_n; ++i) {
    if (lstrcmpA(logged[i], name) == 0) {
      already = true;
      break;
    }
  }
  if (!already && logged_n < 16) {
    lstrcpynA(logged[logged_n++], name, 64);
    char buf[160];
    if (p) {
      wsprintfA(buf, "STUB present %s", name);
    } else {
      wsprintfA(buf, "STUB missing %s -> safe no-op", name);
    }
    SnipeReactosEarlyLog(buf);
  }
  if (out) {
    *out = p;
  }
  return p != nullptr;
}

// --- SetThreadErrorMode ---
typedef BOOL(WINAPI* SetThreadErrorMode_fn)(DWORD, LPDWORD);
inline BOOL Stub_SetThreadErrorMode(DWORD mode, LPDWORD old_mode) {
  FARPROC raw = nullptr;
  if (!ProbeExport("SetThreadErrorMode", &raw)) {
    if (old_mode) {
      *old_mode = 0;
    }
    return TRUE;
  }
  return reinterpret_cast<SetThreadErrorMode_fn>(raw)(mode, old_mode);
}

// --- QueryFullProcessImageNameW ---
typedef BOOL(WINAPI* QueryFullProcessImageNameW_fn)(HANDLE, DWORD, LPWSTR, PDWORD);
inline BOOL Stub_QueryFullProcessImageNameW(HANDLE process,
                                            DWORD flags,
                                            LPWSTR exe_name,
                                            PDWORD size) {
  FARPROC raw = nullptr;
  if (!ProbeExport("QueryFullProcessImageNameW", &raw)) {
    // Fall back to GetModuleFileNameEx-style best effort via GetModuleFileNameW
    // for the current process only.
    if (process == GetCurrentProcess() && exe_name && size && *size > 0) {
      DWORD n = GetModuleFileNameW(nullptr, exe_name, *size);
      if (n > 0 && n < *size) {
        *size = n;
        return TRUE;
      }
    }
    SetLastError(ERROR_NOT_SUPPORTED);
    return FALSE;
  }
  return reinterpret_cast<QueryFullProcessImageNameW_fn>(raw)(process, flags,
                                                              exe_name, size);
}

// --- SetThreadGroupAffinity (opaque pointers — avoid GROUP_AFFINITY/KAFFINITY deps) ---
typedef BOOL(WINAPI* SetThreadGroupAffinity_fn)(HANDLE, const void*, void*);
inline BOOL Stub_SetThreadGroupAffinity(HANDLE thread,
                                        const void* new_affinity,
                                        void* old_affinity) {
  FARPROC raw = nullptr;
  if (!ProbeExport("SetThreadGroupAffinity", &raw)) {
    return TRUE;  // safe success — affinity hints are optional
  }
  return reinterpret_cast<SetThreadGroupAffinity_fn>(raw)(thread, new_affinity,
                                                          old_affinity);
}

// --- Power / job helpers often missing or half-implemented on ReactOS ---
typedef BOOL(WINAPI* SetSuspendState_fn)(BOOL, BOOL, BOOL);
inline BOOL Stub_SetSuspendState(BOOL hibernate, BOOL force, BOOL wakeup) {
  HMODULE powr = LoadLibraryW(L"powrprof.dll");
  SnipeReactosLogDll(powr ? "loaded" : "MISSING", "powrprof.dll");
  if (!powr) {
    return TRUE;
  }
  auto fn = reinterpret_cast<SetSuspendState_fn>(
      GetProcAddress(powr, "SetSuspendState"));
  if (!fn) {
    SnipeReactosEarlyLog("STUB missing SetSuspendState -> TRUE");
    return TRUE;
  }
  return fn(hibernate, force, wakeup);
}

}  // namespace snipe_reactos

#endif  // SNIPE_REACTOS_WIN32_STUBS_H_

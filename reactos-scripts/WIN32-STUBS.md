# ReactOS Win32 API stubs (on top of OCA / progwrp)

## Intent

Keep **OCA / `pwrp_k32.dll`** as the primary compatibility layer.

**Additionally**, Chromium code in `base/win/` and `base/process/` must probe risky exports with `GetProcAddress` and:

| Probe result | Behaviour |
|--------------|-----------|
| **present** | Call the real API; log `STUB present <name>` once |
| **missing** | Do **not** call; return safe `TRUE` / `ERROR_SUCCESS` (or documented fallback); log `STUB missing <name>` |
| **unsupported** | Treat like missing if call fails with unexpected status |

This stops crashes when ReactOS `kernel32.dll` lacks or mishandles:

- `SetThreadErrorMode`
- `QueryFullProcessImageNameW`
- `SetThreadGroupAffinity`
- power / job-object helpers (e.g. via `powrprof.dll`)

## Files

| Path | Role |
|------|------|
| `patches/snipe_reactos_win32_stubs.h` | Probe + stub helpers + breadcrumb logs |
| `patches/snipe_reactos_early_log_win.h` | Shared early log (also used by breadcrumbs) |
| `scripts/apply-reactos-win32-stubs.ps1` | Copy headers into Supermium tree + mark call sites |

## Apply

```powershell
.\ReactOS\scripts\apply-reactos-win32-stubs.ps1
```

Then finish call-site rewrites in marked `base/win/*` and `base/process/*` files (script annotates common API names).

## Relationship to OCA

```
ReactOS kernel32  →  OCA / progwrp (import shim)
                  →  Chromium Stub_*(GetProcAddress)  →  real call or safe no-op
                  →  breadcrumb: present | missing
```

OCA tries to *provide* APIs. Stubs make Chromium *survive* when they are not really there.

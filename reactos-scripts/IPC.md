# ReactOS IPC — Named pipes / async I/O

## Problem

Chromium’s Windows IPC path uses **asynchronous named pipes** (`CreateNamedPipeW` + overlapped I/O, often `GetOverlappedResultEx`) between browser / renderer / utility / GPU / network processes.

On **ReactOS**, the pipe driver can:

- freeze under heavy multi-process traffic
- drop or stall overlapped completions

XP SKU **softens** this load (fewer processes) but does **not** rewrite the pipe I/O mode. ReactOS needs an explicit channel fix.

## Fix (locked intent)

Patch IPC channel Windows code to:

1. **Prefer synchronous I/O loops** on ReactOS builds (no overlapped completion wait that ReactOS mishandles), **or**
2. Keep **single-process / in-process fallbacks** so fewer named-pipe channels are created.

Primary source target (classic path):

```text
ipc/ipc_channel_win.cc
```

Also check Mojo-era equivalents in Chromium 144 / Supermium (may be the real channel):

```text
mojo/core/channel_win.cc
mojo/core/embedder/**
```

Apply when the tree is present:

```powershell
.\ReactOS\scripts\apply-reactos-ipc-sync.ps1
```

## Runtime mitigations (already inherited from XP — keep on ReactOS)

These reduce pipe churn; they are **not** a substitute for the sync-I/O patch:

| Flag / behavior | Why |
|-----------------|-----|
| `--enable-features=NetworkServiceInProcess2` | Network service not a separate pipe-heavy process |
| `--in-process-gpu` | GPU process IPC removed |
| `--process-per-site` / `--renderer-process-limit=2` | Fewer renderer channels |
| `--disable-site-isolation-trials` | Fewer process boundaries |
| `--no-sandbox` | Avoids sandbox-related process/job complexity |

Launcher reference: `xp-sku/snipe-reactos.cmd`

## Verify

After rebuild:

1. Boot on ReactOS 0.3+ with multi-tab smoke (open 5–10 sites).
2. Confirm no hard freeze during navigation / extension load.
3. Optional: Process Explorer / ReactOS debug — watch named pipe handles; with sync patch + in-process flags, channel count should stay modest.

## Related

- UA: `UA.md` → `ReactOS/0.3`
- PE subsystem: `SUBSYSTEM.md` → `5.02`
- Sandbox / GDI: covered by XP stack (see README)

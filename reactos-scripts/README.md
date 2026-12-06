# SnipeBrowser — ReactOS journey

Fork of the **Windows XP SKU** pipeline. Starting point for a ReactOS-targeted SnipeBrowser build.

The original XP materials under `../xp/`, `../scripts/*xp*`, `../flags/args-x86-xp*.gn`, and `../installer/snipe-x86-xp*.iss` are **unchanged**. This folder is a full local copy to evolve independently.

---

## UA (locked)

| | Value |
|--|--|
| Product wording | **ReactOS 0.3+** |
| Build / UA token | `ReactOS/0.3` |
| GN flag | `snipe_forced_os_marker = "ReactOS/0.3"` |

## PE subsystem (locked)

| | Value |
|--|--|
| Tech base | Windows Server 2003 / **NT 5.2** |
| Linker | **`/SUBSYSTEM:WINDOWS,5.02`** (and CONSOLE 5.02 where used) |
| Installer MinVersion | **`5.2.3790`** |
| Apply script | `scripts/apply-reactos-subsystem-5.02.ps1` |
| Doc | `SUBSYSTEM.md` |

Do **not** use XP’s `5.01` subsystem on this fork.

## IPC named pipes (locked intent)

| | Value |
|--|--|
| Problem | ReactOS pipe driver freezes / drops under async overlapped IPC |
| Source fix | Sync I/O (or gated fallback) in `ipc/ipc_channel_win.cc` / Mojo `channel_win` |
| Apply script | `scripts/apply-reactos-ipc-sync.ps1` |
| Runtime soften | `NetworkServiceInProcess2`, `in-process-gpu`, low renderer limit |
| Doc | `IPC.md` |
| DEV launcher | `xp-sku/snipe-reactos.cmd` |

XP already reduces process count; it does **not** replace the ReactOS sync-IPC source patch.

## Win32 stubs (on top of OCA)

| | Value |
|--|--|
| Layer | OCA / `pwrp_k32.dll` **plus** Chromium `GetProcAddress` stubs |
| APIs | `SetThreadErrorMode`, `QueryFullProcessImageNameW`, `SetThreadGroupAffinity`, … |
| Behaviour | present → call real; missing → safe no-op + breadcrumb |
| Apply | `scripts/apply-reactos-win32-stubs.ps1` |
| Doc | `WIN32-STUBS.md` |

## Breadcrumbs (crash tracing)

| | Value |
|--|--|
| Log | `%TEMP%\snipe_reactos_breadcrumb.log` (+ `OutputDebugString`) |
| Logs | every process enter (browser/gpu/renderer/…) + DLL load attempts + stub probes |
| Apply | `scripts/apply-reactos-breadcrumbs.ps1` |
| Doc | `BREADCRUMBS.md` |
| Launcher | stamps crumb file at start (`xp-sku/snipe-reactos.cmd`) |

Canonical ReactOS args file: `flags/args-x86-reactos.gn`  
(Copied XP flag files under `flags/args-x86-xp*.gn` were also retargeted to the same UA marker.)

Example UA fragment:

```text
… Chrome/… Snipe/… ReactOS/0.3 Safari/537.36
```

Do **not** keep `WinXP/2600` on this fork.

---

## What we're dragging against (ReactOS browser field)

Community / listed Chromium-on-ReactOS reality check — use this when judging
whether an RC is “ahead” or still losing:

| Bar | Rough stability | Notes |
|-----|-----------------|-------|
| **Chromium 4.0** | **Truly stable** (only one commonly listed as such) | Ancient; proves ReactOS can host a Chrome-family browser end-to-end |
| **Chromium 49** | Newest **stable-with-tweaks** | Last era where a tuned build is widely treated as reliably usable |
| **Chromium ~120 Supermium forks** (tweaked) | **~60% stable** (~90% of such forks land here) | Modern enough to hurt; still BSOD / net / GPU flaky under real use |
| **SnipeBrowser 144** (this tree) | *TBD — RC trail* | Same class as 120+ forks, harder: newer TLS, viz, Mojo, extensions |

We are not racing Chromium 4. A fair comparison is **49 (stable-with-tweaks)** for
“does it usable-browse?” and **tweaked ~120 Supermium forks (~60%)** for “modern
Chrome on ReactOS without melting.” RC dumps should be read against those bars,
not against desktop Chrome on Windows 10/11.

---

## What was copied (2026-09-07)

| Path in this folder | Source |
|---------------------|--------|
| `xp-sku/` | Entire `xp/` SKU folder (args, launchers, ISS template, XP-MK2 notes) |
| `scripts/` | All `scripts/*xp*` build / patch / package / installer scripts (15 files) |
| `flags/` | `args-x86-xp.gn`, `args-x86-xp-mk2.gn` |
| `installer/` | `snipe-x86-xp.iss`, `snipe-x86-xp-mk2.iss` |
| `xp2-notes/` | Notes / screenshot from `xp2/` (UA / shim context) |

---

## Scripts inventory

```
scripts/
  apply-reactos-subsystem-5.02.ps1
  apply-reactos-ipc-sync.ps1
  apply-reactos-win32-stubs.ps1
  apply-reactos-breadcrumbs.ps1
  config-xp-mk2.ps1
  apply-snipe-xp-ua-snipe.ps1
  apply-snipe-xp-nosandbox-warning-snipe.ps1
  apply-xp-mk2-baked-flags.ps1
  apply-xp-mk2-baked-flags.py
  build-x86-xp-mk2.ps1
  build-deploy-x86-xp.ps1
  build-deploy-x86-xp-mk2.ps1
  build-installer-x86-xp.ps1
  build-installer-x86-xp-mk2.ps1
  package-snipe-x86-xp.ps1
  package-snipe-x86-xp-mk2.ps1
  package-snipe-x86-xp-mk2-patched.ps1
  post-build-xp-mk2.ps1
  setup-inno5-xp-mk2.ps1
```

Filenames still say `xp` / `xp-mk2` on purpose — this is a literal fork snapshot. Rename/retarget as the ReactOS pipeline takes shape.

---

## Important: paths still point at the XP layout

Copied scripts currently assume repo-root locations such as:

- `$SnipeRoot\flags\args-x86-xp-mk2.gn`
- `$SnipeRoot\scripts\...` (parent of `scripts\`)
- Chromium / Supermium trees under `C:\supermium\src`, etc.

Before building from **this** folder you will want to:

1. Point `config-*.ps1` at `ReactOS\flags\...` and `ReactOS\installer\...`
2. Wire scripts to `flags/args-x86-reactos.gn` (UA already `ReactOS/0.3`)
3. On the Supermium tree run, in order:
   - `scripts/apply-reactos-subsystem-5.02.ps1`
   - `scripts/apply-reactos-ipc-sync.ps1`
   - `scripts/apply-reactos-breadcrumbs.ps1`
   - `scripts/apply-reactos-win32-stubs.ps1`
4. Keep One-Core-API / OCA the same way XP does; finish stub TODOs to `snipe_reactos::Stub_*`

---

## Suggested next steps

1. Read `xp-sku/README.md` and `xp-sku/XP-MK2.md` (baseline XP story)
2. Create `config-reactos.ps1` from `scripts/windows/config-xp-mk2.ps1` → out dir `out\ReactOS`
3. Bake `ReactOS/0.3` the same way XP baked `WinXP/2600`
4. Finish sync-I/O body in marked `ipc_channel_win.cc` / Mojo channel files (`IPC.md`)
5. Finish stub call-site TODOs (`WIN32-STUBS.md`) and any DLL log TODOs (`BREADCRUMBS.md`)
6. Smoke-test on a ReactOS 0.3+ VM; after crash, pull `%TEMP%\snipe_reactos_breadcrumb.log`

---

## Isolation rule

Same spirit as the XP SKU: work in `ReactOS/` should not break Win7+ / Vista / XP pipelines. Prefer editing copies here; only promote shared changes deliberately.

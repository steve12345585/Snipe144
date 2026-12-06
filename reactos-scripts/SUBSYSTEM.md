# ReactOS PE subsystem — NT 5.2

ReactOS is built on **Windows Server 2003 / NT 5.2** technology.
SnipeBrowser ReactOS binaries must therefore link with PE subsystem **5.02**, not XP’s **5.01** and not a modern 6.00+ floor.

| Item | Value |
|------|--------|
| OS family | NT 5.2 (Server 2003 tech) |
| Linker subsystem | **`WINDOWS,5.02`** (and `CONSOLE,5.02` where used) |
| Installer MinVersion | **`5.2.3790`** |
| UA token | `ReactOS/0.3` (see `UA.md`) |

## Why 5.02 not 5.01

| SKU | PE subsystem | Meaning |
|-----|--------------|---------|
| Windows XP | 5.01 | NT 5.1 |
| Windows Server 2003 / ReactOS baseline | **5.02** | NT 5.2 |
| Vista+ | 6.00+ | too new |

XP SKU docs in this repo often say “5.00-era floor” (Supermium inheritance). **ReactOS is explicitly 5.02.**

## How to apply (when Chromium/Supermium tree is present)

```powershell
cd F:\Dropbox\SnipeBrowser\ReactOS
.\scripts\apply-reactos-subsystem-5.02.ps1
```

Default tree: `C:\supermium\src` (override with `-ChromiumSrc`).

## How to verify a built EXE

```bat
dumpbin /headers Snipe.exe | findstr /i subsystem
```

Expect something like:

```text
             2 subsystem (Windows GUI)
             5.02 operating system version
             5.02 subsystem version
```

(Exact dumpbin wording varies; **subsystem version must be 5.02**.)

## Related files

- `flags/args-x86-reactos.gn` — documents the requirement next to the UA marker
- `installer/snipe-x86-reactos.iss` — `MinVersion=5.2.3790`
- `scripts/apply-reactos-subsystem-5.02.ps1` — forces linker `/SUBSYSTEM:*,5.02`

# ReactOS UA

Product wording: **ReactOS 0.3+**  
Build / User-Agent token: **`ReactOS/0.3`**

Set via:

```
snipe_forced_os_marker = "ReactOS/0.3"
```

in `flags/args-x86-reactos.gn` (and the retargeted `args-x86-xp*.gn` copies in this folder).

Example:

```
Mozilla/5.0 (Windows NT 10.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/… Snipe/… ReactOS/0.3 Safari/537.36
```

Do not use `WinXP/2600` on this fork.

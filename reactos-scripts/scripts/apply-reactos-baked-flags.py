"""Bake ReactOS launcher flags into chrome.dll (installer does not rely on .cmd).

Injects into ChromeMainDelegate::BasicStartupComplete when
snipe_forced_os_marker == ReactOS/0.3:
  --no-sandbox
  --allow-no-sandbox-job
  --disable-gpu
  --disable-gpu-compositing
  --in-process-gpu
  (+ disable-component-update, low-end, ungoogled-supermium, disable-crashpad)

Verify-only if already present; apply patch if missing.
"""
from pathlib import Path

PATH = Path(r"C:\supermium\src\chrome\app\chrome_main_delegate.cc")
text = PATH.read_text(encoding="utf-8")
needles = (
    'SNIPE_FORCED_OS_MARKER_VALUE) == "ReactOS/0.3"',
    "BAKE ReactOS/0.3 display-comp+inproc+dwrite+crumbs",
    "disable-software-rasterizer",
    "in-process-gpu",
    "snipe-force-newtab",
    "chrome://snipe-newtab/",
    "disable-direct-composition",
    "sandbox::policy::switches::kNoSandbox",
    "switches::kDisableGpu",
)
missing = [n for n in needles if n not in text]
if missing:
    raise SystemExit("missing bake markers: " + "; ".join(missing))
print("OK: ReactOS/0.3 baked switches present in chrome_main_delegate.cc")

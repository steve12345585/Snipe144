"""Force XP-MK2 bake log marker XP_MK2_MARK_A3 (USB bisect)."""
from pathlib import Path
import re

PATH = Path(r"C:\supermium\src\chrome\app\chrome_main_delegate.cc")
text = PATH.read_text(encoding="utf-8")
if "XP_MK2_MARK_A3" in text:
    print("already: XP_MK2_MARK_A3")
else:
    raise SystemExit("XP_MK2_MARK_A3 missing from chrome_main_delegate.cc")
print("source OK")

import sys
import os

sys.path.insert(0, os.path.join("tools", "clang", "scripts"))
from update import GetDefaultHostOs, GetPlatformUrlPrefix, CLANG_REVISION

RUST_REVISION = "11339a0ef5ed586bb7ea4f85a9b7287880caac3a"
RUST_SUB_REVISION = 1
ver = f"{RUST_REVISION}-{RUST_SUB_REVISION}-{CLANG_REVISION}"
url = GetPlatformUrlPrefix(GetDefaultHostOs()) + f"rust-toolchain-{ver}.tar.xz"
print(url)
out = r"C:\chromium\rust_url.txt"
with open(out, "w", encoding="utf-8") as f:
    f.write(url + "\n" + ver + "\n")

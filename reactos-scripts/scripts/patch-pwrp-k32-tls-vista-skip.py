#!/usr/bin/env python3
# RC68/RC80: pwrp_k32 — reject bad HMODULE before TLS PE-walk (e_lfanew).
#
# Three copies of GetVersion(); cmp al,6; jae; mov eax,[reg+3Ch]:
#   ebx site + two edi sites.
#
# RC68: cmp reg, 0x70800000; je vista  (known junk VA)
# RC78: test reg, 0xFFFF; jnz vista   (64KB align) — REGRESSION: 0x70800000
#       is aligned, so the walk ran again → VEH AV storm, zero paint (RC79).
# RC80: restore junk-VA reject. Unaligned junk (RC77 0x207CEC18) remains
#       covered by E2SKIP→E2COPY (don't LoadLibrary the locked path).
#
# Usage:
#   python patch-pwrp-k32-tls-vista-skip.py path\to\pwrp_k32.dll [...]

from __future__ import annotations

import struct
import sys
from pathlib import Path

PREFIX = bytes.fromhex("FF1534D002103C060F83")  # call GetVersion; cmp al,6; jae

SAFE_EBX_JUNK = bytes.fromhex("81FB00008070")  # cmp ebx, 0x70800000
SAFE_EDI_JUNK = bytes.fromhex("81FF00008070")  # cmp edi, 0x70800000
SAFE_EBX_ALIGN = bytes.fromhex("F7C3FFFF0000")  # test ebx, 0xFFFF (RC78 bad)
SAFE_EDI_ALIGN = bytes.fromhex("F7C7FFFF0000")


def _build_junk_block(modrm: int, vista: int, hit: int) -> bytes | str:
    if modrm == 0x43:
        cmp_op = SAFE_EBX_JUNK
        mov = bytes.fromhex("8B433C")
    elif modrm == 0x47:
        cmp_op = SAFE_EDI_JUNK
        mov = bytes.fromhex("8B473C")
    else:
        return f"FAIL unknown-modrm=0x{modrm:02X}"
    je_rel = vista - (hit + 12)
    if not (-0x80000000 <= je_rel <= 0x7FFFFFFF):
        return "FAIL je-rel"
    block = cmp_op + b"\x0F\x84" + struct.pack("<i", je_rel) + b"\x90\x90" + mov
    if len(block) != 17:
        return f"FAIL block-len={len(block)}"
    return block


def _modrm_from_align_or_junk(data: bytearray, k: int) -> int | None:
    """Return modrm (0x43/0x47) if k starts a 17-byte safe block ending in mov [reg+3Ch]."""
    if k + 17 > len(data):
        return None
    if data[k + 14] != 0x8B or data[k + 16] != 0x3C:
        return None
    return data[k + 15]


def patch_one(path: Path) -> str:
    data = bytearray(path.read_bytes())

    # Upgrade/revert RC78 align sites → RC68 junk reject.
    reverted = 0
    for align_pref, modrm in ((SAFE_EBX_ALIGN, 0x43), (SAFE_EDI_ALIGN, 0x47)):
        j = 0
        while True:
            k = data.find(align_pref, j)
            if k < 0:
                break
            if (
                k + 17 <= len(data)
                and data[k + 6] == 0x0F
                and data[k + 7] == 0x85  # jnz
                and data[k + 14] == 0x8B
                and data[k + 16] == 0x3C
            ):
                jnz_rel = struct.unpack_from("<i", data, k + 8)[0]
                vista = k + 12 + jnz_rel
                block = _build_junk_block(modrm, vista, k)
                if isinstance(block, str):
                    return f"{block} @0x{k:X} {path}"
                data[k : k + 17] = block
                reverted += 1
            j = k + 1

    hits: list[tuple[int, int]] = []
    idx = 0
    while True:
        i = data.find(PREFIX, idx)
        if i < 0:
            break
        if i + 17 <= len(data) and data[i + 14] == 0x8B and data[i + 16] == 0x3C:
            hits.append((i, data[i + 15]))
        idx = i + 1

    n_junk = 0
    for pref in (SAFE_EBX_JUNK, SAFE_EDI_JUNK):
        j = 0
        while True:
            k = data.find(pref, j)
            if k < 0:
                break
            n_junk += 1
            j = k + 1

    patched = 0
    for hit, modrm in hits:
        jae_rel = struct.unpack_from("<i", data, hit + 10)[0]
        vista = hit + 14 + jae_rel
        block = _build_junk_block(modrm, vista, hit)
        if isinstance(block, str):
            return f"{block} @0x{hit:X} {path}"
        data[hit : hit + 17] = block
        patched += 1

    if patched or reverted:
        path.write_bytes(data)
        return (
            f"OK junk-reject new={patched} reverted-align={reverted} "
            f"junk-sites~={n_junk + patched + reverted} {path}"
        )
    if n_junk >= 3:
        return f"OK already-junk-all sites={n_junk} {path}"
    return f"FAIL no-sites junk={n_junk} {path}"


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(
            "usage: patch-pwrp-k32-tls-vista-skip.py <pwrp_k32.dll>...",
            file=sys.stderr,
        )
        return 2
    rc = 0
    for a in argv[1:]:
        p = Path(a)
        if not p.is_file():
            print(f"FAIL missing {p}")
            rc = 1
            continue
        msg = patch_one(p)
        print(msg)
        if msg.startswith("FAIL"):
            rc = 1
    return rc


if __name__ == "__main__":
    sys.exit(main(sys.argv))

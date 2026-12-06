#!/usr/bin/env python3
# Copyright 2026 Snipe Group Limited
# Copies the staged uBlock Origin extension tree into the build output resources dir.

import argparse
import os
import shutil
import sys


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--srcdir", required=True)
    parser.add_argument("--dstdir", required=True)
    parser.add_argument("--stamp", required=True)
    args = parser.parse_args()

    srcdir = os.path.abspath(args.srcdir)
    dstdir = os.path.abspath(args.dstdir)
    if not os.path.isdir(srcdir):
        print(f"source missing: {srcdir}", file=sys.stderr)
        return 1

    if os.path.isdir(dstdir):
        shutil.rmtree(dstdir)
    os.makedirs(os.path.dirname(dstdir), exist_ok=True)
    shutil.copytree(srcdir, dstdir)

    os.makedirs(os.path.dirname(args.stamp), exist_ok=True)
    with open(args.stamp, "w", encoding="utf-8") as stamp_file:
        stamp_file.write("ok\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())

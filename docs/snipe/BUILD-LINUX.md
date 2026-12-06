# Building SnipeBrowser for Linux

## Tree layout

This repository is the unified source for all SnipeBrowser architectures.
The tree is a Supermium/Chromium 144-LTS base with SnipeBrowser modifications.
Nested dependency repositories (v8, angle, ffmpeg, skia, webrtc, etc.) are
fetched at the exact commits pinned in `DEPS` — they are unmodified upstream
content, verified during the 144.0.7559.256 release audit.

## Requirements

- Linux build environment (the reference builds use a Debian trixie i386
  container with an amd64 glibc sidecar for x86_64 host tooling)
- depot_tools, gn, ninja, clang as fetched by the standard chromium workflow
- Sysroots: `build/linux/debian_bullseye_i386-sysroot` (32-bit) and
  `build/linux/debian_bullseye_amd64-sysroot` (64-bit)

## Configurations

- `docs/snipe/args-linux32.gn` — Linux i386 release configuration
- `docs/snipe/args-linux64.gn` — Linux x86_64 release configuration

Copy the appropriate file to `out/<arch>/args.gn`, then:

```
gn gen out/Linux64
ninja -C out/Linux64 -j2 chrome
```

## Host toolchain notes (x86_64 on i386 container)

Host binaries built during the compile are x86_64 and need real system
libraries. Install into the amd64 sidecar root from trixie debs:
`libglib2.0-0t64`, `libpcre2-8-0`, `libffi8`, `libatomic1` — extract with
`dpkg -x` into `/opt/amd64-root` and run `ldconfig`. Never source runtime
libraries from the bullseye sysroot: they are stub artifacts incompatible
with the host glibc generation. `gperf` and `pkg-config` must be installed
via apt. git requires `safe.directory` configuration for the tree path.

## Packaging

`.deb` assembly mirrors the layout documented in the release notes:
`/opt/snipe<arch>/` payload, `/usr/bin/snipe<arch>` launcher,
desktop entry, and hicolor icon.

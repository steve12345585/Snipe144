# SnipeBrowser

SnipeBrowser is a multi-architecture web browser built on the Supermium/Chromium
144 LTS line, developed by Snipe Group Limited.

## What makes it different

- **Mesh-native networking.** SnipeBrowser speaks the `.dht` namespace directly:
  names typed in the omnibox resolve through the distributed mesh rather than
  legacy DNS, with certificate trust anchored in signed mesh records (Ed25519
  SPKI pinning) instead of the certificate authority system.
- **Manifest V2 fully restored.** Extensions built on the MV2 platform work
  natively — no deprecation clock, no neutered webRequest. uBlock Origin ships
  embedded, running at full capability.
- **Flash lives.** Ruffle is embedded — Flash content runs out of the box,
  no plugin hunting, no legacy browser required.
- **Multi-architecture.** Built for Linux i386 and x86_64 from a single unified
  tree, alongside the Windows lineage inherited from the Supermium project.
- **De-googled by construction.** Domain substitution applied tree-wide;
  upstream service endpoints are neutered at the source level.

## Repository layout

This repository is a fork of [win32ss/supermium](https://github.com/win32ss/supermium)
carrying the SnipeBrowser modifications on the `snipe/144` branch. The full
corresponding source for all released binaries is published here in compliance
with the licenses of the constituent components.

## Building

Build documentation, toolchain wiring, `args.gn` configurations for each
architecture, and packaging scripts are included in `docs/snipe/`.

## License

SnipeBrowser modifications are offered under the same terms as the upstream
project. Chromium is BSD-licensed; individual components carry their own
licenses as documented in their respective directories.

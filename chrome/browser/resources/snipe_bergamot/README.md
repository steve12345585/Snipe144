# Bergamot translate bundle for SnipeBrowser

SnipeBrowser ships [Bergamot](https://browser.mt) -- the same offline,
WASM-based translation engine Mozilla integrates into Firefox -- as the
default translate backend. No phone-home, no Google Translate API, no
account, no telemetry.

This folder contains the **policy** (default language pair list, pin notes,
licence summary). The actual runtime + model binaries are fetched into
`third_party/bergamot/` by `scripts/common/fetch_bergamot.ps1` and are not committed.

## What's bundled

The runtime is `bergamot-translator-worker.{wasm,js}` from
[`browsermt/bergamot-translator`](https://github.com/browsermt/bergamot-translator),
pinned per Chromium milestone.

The default language packs (`default-packs.txt`) are the pairs we ship with
the browser image. Users install additional pairs at runtime from
`chrome://settings/languages`. Order matters only cosmetically.

| Pair | Approx size | Notes |
|------|-------------|-------|
| `en-fr` / `fr-en` | ~6 MB each | High-quality, Bergamot's flagship pair |
| `en-de` / `de-en` | ~6 MB each | High-quality |
| `en-es` / `es-en` | ~5 MB each | High-quality |
| `en-it` / `it-en` | ~5 MB each | Good |
| `en-pt` / `pt-en` | ~5 MB each | Good |
| `en-nl` / `nl-en` | ~5 MB each | Good |

Net: roughly **45-65 MB** added to the install image. Users can prune the
default set in `default-packs.txt` before building if they want a smaller
footprint, or pass `-OnlyEnglishPairs` to the fetch script.

Pairs deliberately **not** bundled (still installable at runtime):

- Cyrillic-script targets (`en-ru`, `en-uk`, `en-bg`) -- ~12 MB each, not
  needed in the default UK/EU build.
- Asian targets (`en-ja`, `en-zh`, `en-ko`) -- still maturing in Bergamot
  v3; quality below the offline-default bar.
- All non-English source pairs that aren't the reverse of a bundled English
  target (e.g. no `de-fr` direct -- Bergamot does it as German→English→French
  in two hops automatically when both halves are installed).

## Pin policy

Like Bitwarden and uBO: pin to a tag, not "latest". Re-pin per Chromium
milestone with a smoke test of:

1. The Bergamot WASM loads in the patched browser without console errors.
2. A round-trip translation (`en-fr` then `fr-en`) of a known string works.
3. The Settings UI lets the user install one extra pair at runtime.

The pin lives in `scripts/common/fetch_bergamot.ps1` `$RuntimeTag`. The model
registry URL also lives in that script; the registry itself is content-hashed
so we don't pin per-pack (the registry timestamp goes into `VERSION.txt`).

## Optional LibreTranslate backend

If a user enters a LibreTranslate server URL in Settings, Bergamot stays the
default for installed pairs. Languages **not** in the user's installed pack
list are routed to the LibreTranslate server instead of failing.

If the server URL is empty (default), unsupported languages just show a
"Language pack not available, install one in Settings" message. Nothing is
sent to any third party.

The example URL in the Settings copy is `translate.snipesearch.net`. That's
parked at Snipe Group Limited's DNS for now -- see §6.1 of the top-level
README. We do not ship a default server URL.

## Licences

| Component | Licence | Redistribution OK? |
|-----------|---------|--------------------|
| Bergamot runtime | MIT | Yes, with `LICENSE` preserved |
| Bergamot models v3 | Apache 2.0 | Yes, with attribution per pack |
| WASM blobs | Inherits component licence above | Yes |

`fetch_bergamot.ps1` writes a combined `LICENCES.txt` into
`third_party/bergamot/` for inclusion in the build's About page.

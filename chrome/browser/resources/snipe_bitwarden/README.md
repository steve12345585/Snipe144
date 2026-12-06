# Bitwarden bundle for SnipeBrowser

SnipeBrowser ships the official Bitwarden Chromium extension as a
**pre-installed-but-disabled** regular extension. The user can enable it from
`chrome://settings/passwords` (see `settings-copy.md` for exact UI strings) or
remove it entirely from `chrome://extensions`.

This folder contains:

- `README.md` — this file.
- `settings-copy.md` — exact wording for the Settings toggle, kept in sync with
  the patch in `chrome/browser/resources/settings/autofill_page/passwords_section.html`.

The actual extension payload is fetched into `third_party/bitwarden/` by
`scripts/fetch_bitwarden.ps1` and is **not** committed to the repo (we don't
re-distribute the binary, we just bundle a known release at build time).

## Pin policy

Use a **pinned tag** -- not "latest". Bitwarden's manifest, permissions, and
minimum Chromium version change between releases. Re-pin every Chromium
milestone bump in `scripts/fetch_bitwarden.ps1` after a smoke test.

Pin lives in two places that must agree:

1. `scripts/fetch_bitwarden.ps1` `$Tag` default
2. The `expected_version` constant in `0009-bundle-bitwarden-disabled.patch`

If they disagree the build refuses to start (sanity check in the patch).

## Default server

| Setting | Value | Why |
|---------|-------|-----|
| Server URL | `https://vault.bitwarden.com` | Bitwarden Inc.'s SOC 2 Type 2 instance. Works out of the box for users who enable the extension. |
| Self-host hint (UI copy) | `vault.snipesearch.net` | Owned by Snipe Group Limited. Currently a parking page that explains self-hosting and points users at Bitwarden's official self-host docs / Vaultwarden. **Not a live vault.** |

We deliberately do not ship a default override pointing at `vault.snipesearch.net`
-- only the example string in the Settings copy. Users who want self-hosting set
the URL themselves in Bitwarden's options.

## Why GPLv3 is fine

Bitwarden's client is GPLv3. SnipeBrowser is a derivative of Chromium (BSD-3),
and we're shipping the Bitwarden client as a **separate extension package**, not
statically linking it into the browser binary. Each licence applies to its own
component:

- `chrome.exe` / `snipe.exe` -- Chromium licences (BSD-3 + assorted)
- Bundled Bitwarden CRX -- GPLv3, redistributed under that licence with
  `LICENSE` preserved

If we ever started modifying the Bitwarden source we'd need to also publish our
fork under GPLv3, but as a clean re-distribution this is exactly what Bitwarden
ships and there's no licence collision.

## Hardening the built-in vault

Independent of Bitwarden, patch `0008-strip-google-password-services.patch`
disables the Google-side password services that ungoogled-chromium leaves
half-connected:

- `kPasswordLeakDetectionEnabled` defaulted to `false`
- Password Checkup UI hidden (the "Check passwords" entry in Settings)
- Account-bound storage / "Sign in to sync passwords" prompt removed
- `enable_password_manager_credential_provider = false` in `args.gn`

`chrome://settings/passwords` and the local DPAPI-encrypted vault remain fully
functional -- this only strips outgoing calls to Google.

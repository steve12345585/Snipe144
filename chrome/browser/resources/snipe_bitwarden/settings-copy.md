# Settings UI copy — Bitwarden card on chrome://settings/passwords

This is the exact copy that the patch `0009-bundle-bitwarden-disabled.patch`
inserts into `chrome/browser/resources/settings/autofill_page/passwords_section.html`.
Keep this file authoritative; the patch reads from here at codegen time so the
two never drift.

## Card layout

```
┌──────────────────────────────────────────────────────────────┐
│  Bitwarden Password Manager                                  │
│                                                              │
│  Bundled with SnipeBrowser. Free, open-source password       │
│  manager with cross-device sync. Disabled by default.        │
│                                                              │
│  [ Enable Bitwarden  ◯───   ]   [ Configure ]                │
│                                                              │
│  Server: vault.bitwarden.com                                 │
│  Self-hosted? Set your own Bitwarden or Vaultwarden URL in   │
│  Bitwarden's settings. Example: vault.snipesearch.net        │
└──────────────────────────────────────────────────────────────┘
```

## String table

| Key | English (en) |
|-----|--------------|
| `IDS_SNIPE_BITWARDEN_TITLE` | `Bitwarden Password Manager` |
| `IDS_SNIPE_BITWARDEN_BLURB` | `Bundled with SnipeBrowser. Free, open-source password manager with cross-device sync. Disabled by default.` |
| `IDS_SNIPE_BITWARDEN_TOGGLE` | `Enable Bitwarden` |
| `IDS_SNIPE_BITWARDEN_CONFIGURE` | `Configure` |
| `IDS_SNIPE_BITWARDEN_SERVER_LABEL` | `Server` |
| `IDS_SNIPE_BITWARDEN_SERVER_VALUE` | `vault.bitwarden.com` |
| `IDS_SNIPE_BITWARDEN_SELF_HOST_HINT` | `Self-hosted? Set your own Bitwarden or Vaultwarden URL in Bitwarden's settings. Example: vault.snipesearch.net` |
| `IDS_SNIPE_BITWARDEN_REMOVE_HINT` | `Don't want it bundled? Remove it from chrome://extensions.` |

## Behaviour

- **Toggle off (default)** — Bitwarden is registered but `disabled: true`. No
  extension icons, no popups, no autofill suggestions.
- **Toggle on** — calls `chrome.management.setEnabled(BITWARDEN_ID, true)`.
  Equivalent to flipping the per-extension switch in `chrome://extensions`.
- **Configure** — opens `chrome-extension://<BITWARDEN_ID>/popup/index.html#/settings`
  in a new tab (Bitwarden's own settings page, where the server URL field lives).
- **Removed via `chrome://extensions`** — card hides itself; SnipeBrowser does
  not re-install on next launch (we honour user removal).

## Locale strategy (deferred)

For now ship English only. The string keys above are namespaced
`IDS_SNIPE_BITWARDEN_*` so when we add localisation in a later milestone the
strings drop into Chromium's existing `.grd` translation pipeline cleanly.

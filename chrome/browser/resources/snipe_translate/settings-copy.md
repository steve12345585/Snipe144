# Settings UI copy — Translate panel on chrome://settings/languages

This is the exact copy that the patches `0010-strip-google-translate.patch`
+ `0011-bundle-bergamot-translate.patch` insert into the Languages settings
page. The patches read from this file at codegen time so README, code, and
UI never drift.

## Card layout

```
┌──────────────────────────────────────────────────────────────────┐
│  Translate                                                       │
│                                                                  │
│  SnipeBrowser uses Bergamot for offline translation.             │
│  Translations happen on your device. Nothing leaves your         │
│  computer unless you set a self-hosted server below.             │
│                                                                  │
│  Installed language packs                                        │
│  ┌────────────────────────────────────────────────┐             │
│  │ English ↔ French   [Remove]                    │             │
│  │ English ↔ German   [Remove]                    │             │
│  │ English ↔ Spanish  [Remove]                    │             │
│  │ ...                                            │             │
│  └────────────────────────────────────────────────┘             │
│  [ + Install another language ]                                  │
│                                                                  │
│  Self-hosted backend (optional)                                  │
│  Server URL: [___________________________________]               │
│  Empty by default. If set, languages that aren't installed       │
│  above are routed to your LibreTranslate or compatible server.   │
│  Example: translate.snipesearch.net                              │
└──────────────────────────────────────────────────────────────────┘
```

## String table

| Key | English (en) |
|-----|--------------|
| `IDS_SNIPE_TRANSLATE_TITLE` | `Translate` |
| `IDS_SNIPE_TRANSLATE_BLURB` | `SnipeBrowser uses Bergamot for offline translation. Translations happen on your device. Nothing leaves your computer unless you set a self-hosted server below.` |
| `IDS_SNIPE_TRANSLATE_PACKS_HEADER` | `Installed language packs` |
| `IDS_SNIPE_TRANSLATE_INSTALL_BTN` | `Install another language` |
| `IDS_SNIPE_TRANSLATE_REMOVE_BTN` | `Remove` |
| `IDS_SNIPE_TRANSLATE_SERVER_HEADER` | `Self-hosted backend (optional)` |
| `IDS_SNIPE_TRANSLATE_SERVER_LABEL` | `Server URL` |
| `IDS_SNIPE_TRANSLATE_SERVER_HINT` | `Empty by default. If set, languages that aren't installed above are routed to your LibreTranslate or compatible server. Example: translate.snipesearch.net` |
| `IDS_SNIPE_TRANSLATE_PACK_NA` | `Language pack not available. Install one above, or set a self-hosted server.` |

## Behaviour

- **Default state** — Bergamot enabled, default packs installed (see
  `resources/bergamot/default-packs.txt`), server URL empty.
- **Right-click menu** — "Translate to <UI language>" entry uses Bergamot if
  the source-target pair is installed, otherwise:
  - If server URL is set: routes through that LibreTranslate server.
  - If server URL is empty: shows a toast "Language pack not available" and
    does nothing (no fallback to Google).
- **Auto-translate banner** — appears when page language differs from UI
  language and the pair is installed. Hidden if the pair isn't installed
  and no server URL is set.
- **Install a language** — downloads from the pinned Bergamot model registry
  (`data.statmt.org/bergamot-models`). Same registry the build-time fetch
  script uses; runtime installs go into the user profile dir, not
  `third_party/`.
- **Remove a language** — deletes the per-pair folder from the profile dir.
  Default packs cannot be removed (greyed out) -- they live in
  `third_party/bergamot/models/` which is the read-only build dir.

## What's removed (by `0010-strip-google-translate.patch`)

Restated for clarity:

- "Google Translate" checkbox in `chrome://settings/languages` -- gone.
- The auto-translate banner's Google integration -- gone.
- `translate.googleapis.com` in `components/translate/core/browser/translate_url_*` -- gone.
- The Translate Web App preference set -- gone.
- `translate.googleapis.com` added to the static block list in
  `services/network/blocked_hosts.cc` (defence in depth).

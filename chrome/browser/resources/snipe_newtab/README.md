# New-tab splash (preview)

Bundled as `chrome://newtab` after patch `0003-newtab-snipe-homepage.patch`.

## Preview on this machine

`tiles.json` is loaded via `fetch()`, which browsers block for `file://` URLs. Use either:

**Option A — Python (if installed):**

```powershell
cd C:\Users\Admin\Dropbox\SnipeBrowser\resources\newtab
python -m http.server 8765
```

Open http://localhost:8765/

**Option B — VS Code / Cursor “Live Preview”** on `index.html` (must serve the folder, not open file directly).

## Files

| File | Role |
|------|------|
| `index.html` | Layout, search box, footer |
| `style.css` | Dark + neon Snipe theme |
| `snipe.js` | Renders sections from `tiles.json`; reads icons from `icons/` only |
| `tiles.json` | 17 curated links (4 sections) |
| `icons/` | Pre-fetched favicons per host (no third-party calls at runtime) |
| `excluded.json` | Reference only; not shown on splash |

## Refresh icons

```powershell
.\scripts\fetch-tile-icons.ps1
```

Hosts that don't expose a public favicon are filled with the SnipeBrowser mark (`branding/chromium/product_logo_64.png`).

## Privacy invariant

The new-tab page makes **zero third-party requests**. Every favicon is bundled. If a tile lookup ever needs a network call we'll add a separate, opt-in setting — not a default behaviour.

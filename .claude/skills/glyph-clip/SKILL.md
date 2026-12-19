---
name: glyph-clip
description: Glyph clipboard history (clip/Clip.qml) - cliphist list with preview, filters, pinning. Use when changing clipboard UI.
---

# Clip (`config/quickshell/glyph/clip/Clip.qml`)

`Super+V` (`shell:clip`). Launcher-family panel but wider: left = `cliphist` history rows, right = the whole selected entry. Search pill with red caret; filter chips (Tab): all / text / links / images. Row: 48px circle (type glyph / dotted thumbnail / the colour itself), one-line text, Doto number; selected = white pill. Enter copies to the clipboard (you paste yourself with Ctrl+V); `fire()`, `move(d)`, `hold()` (pin; only protects from delete, cliphist `max-items` still evicts), `burn()` (delete).
- `kind(t)` classifies (code guessed from brackets/commands; misses show as text); image meta parsed from `[[ binary data 340 KiB png 1920x1080 ]]` via `img(e)`; colours `#RRGGBBAA` -> Qt `#AARRGGBB` via `rgb`.
- Image thumbs are cached in `XDG_RUNTIME_DIR` (tmpfs, shared with Demon's Shot, cleared at logout), decoded when a row first shows, written through a temp file so the preview never reads a half file. Holding an arrow doesn't call cliphist per row; binary entries aren't decoded.
- Previews are PlainText only (clipboard can contain html). Deps: `cliphist`, `wl-clipboard`.

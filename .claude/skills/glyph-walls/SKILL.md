---
name: glyph-walls
description: Glyph wallpaper picker (wall/Walls.qml, components/Wall.qml, Theme wall cache) - dotted wallpaper preview, looks, per-screen apply. Use when changing wallpaper handling.
---

# Walls (`config/quickshell/glyph/wall/Walls.qml`)

`Super+Shift+W` or Prefs -> look. The screen IS the preview: the selected picture assembles as dots with a wave from a ribbon at the bottom (circular dotted thumbnails, selected one centred in a ring that lights proportionally to position, red dot under the live one). First circle = NOTHING (no picture: grid + orb).
Keys: Left/Right/wheel browse, Tab look (dots / coloured dots / grey photo / colour -> `wallLook` 0..3), Up/Down dot pitch (`wallPitch`), Shift+Up/Down brightness (`wallBright`), Enter or click on selected = apply, Esc = revert.
- Source dir `Theme.state.wallDir` (default `~/Pictures/Wallpapers`). Pictures are resized by ImageMagick into `Theme.wallCache` (`~/.cache/glyph/walls/<name>.jpg`, physical pixels of the main monitor, `Theme.ref`, with margin) once; `Theme.wallSrc(path)` maps original -> copy (originals can be 40 MB PNGs). No copy (cache wiped) -> empty grid/orb until the picker is opened.
- Preview loads only after browsing stops (each image = decode + ~20 MB VRAM); ribbon moves immediately via a single animation (`pos` chases `sel`, `size(d)`: selected 190, neighbours 128, then -12, min 64; `off(d)` centres up to 9).
- Multi-monitor: apply to all (shared; per-screen ones are cleared) or just this screen (`Theme.setScr(name,"wall",...)`; "" = own "no wallpaper").
- `components/Wall.qml` renders with `shaders/wall.frag` using two textures (current/incoming) swapped when the wave arrives; `Sys` flags the picker open so Home changes wallpaper without a wave.
- Wallpaper colour tones: ColorQuantizer in shell.qml -> `Theme.pick(cols)` (juicy colours, chroma > 0.12, hue groups +-15deg, up to 3 more >= 30deg apart) -> `state.tones`; used by Style "wall".

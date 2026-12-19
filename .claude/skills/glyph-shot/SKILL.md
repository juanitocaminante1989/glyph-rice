---
name: glyph-shot
description: Glyph screenshot/recording tool (shot/Shot.qml, Editor.qml, Pill.qml, Chip.qml) - frozen-frame overlay, region frame, loupe, timer, annotation editor. Use when changing screenshots.
---

# Shot (`config/quickshell/glyph/shot/`)

`Print` / `Super+Shift+S` (`shell:shot`) or Quick's capture tile. Screen is frozen with `grim` to a file (frame sits under the overlay) and dimmed; region = 1px white frame with corner dots and Doto size; magnifier = pixels x12 as dots (13x13, pixel grid aligned with dot grid, colour read from a hidden 1x1 canvas). Modes are chips in a bottom pill (Pill.qml/Chip.qml). Layout is in 1920x1080 px (`Stage`); logical = x `Theme.s`, frame px = x k.
- `fire()`: overlay vanishes instantly; no timer -> crop the frozen frame (what you saw is what you get); with timer -> capture the live screen. Cropping uses libvips (crashes on a frame edge 1px outside the image -> clamp fractional scale). Flash = white frame (recording = red outer frame, no fill so it isn't in the capture); the shot is already in clipboard and folder; a card slides into bottom-right (radius 40, image 24, concentric); click = Editor.
- Recording uses `Sys.toggleRec()`/`recArgs()` (gpu-screen-recorder, options from Quick's Rec).
- `Editor.qml`: nearly black screen, shot framed with corner dots; tool chips, ink circles, thickness dots; marks live in snapshot pixels; Enter bakes marks (`grabToImage` at native size) over the file (original overwritten) and copies. Blur tool = big-pixel patch. Ink red is content, not UI. Known O(n^2) stroke copy per step.
- Optional deps: `hyprpicker`, `swappy`, `imagemagick`, `libvips`.

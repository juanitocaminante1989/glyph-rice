---
name: glyph-quick
description: Glyph quick settings panel (quick/Quick.qml, Picker.qml, Rec.qml, Hot.qml) - Super+A or right-edge hover; wifi/bluetooth lists, power modes, game mode, recording, player, notifications. Use when editing quick toggles.
---

# Quick (`config/quickshell/glyph/quick/`)

470px panel on the right edge, pinned to the bottom, slides from the right; windows behind dim 35 %. Opens with `Super+A` (`shell:quick`, also `Super+N`), tray click, or **hover** on the right edge (`Hot.qml`: 2px strip over the lower 80 %, `peek()`). A peeked panel takes no keyboard and closes itself 500 ms after the cursor leaves (hover zone = panel + strip to the edge; panel nested inside the zone because a button's HoverHandler kills a sibling's hover but not an ancestor's); any click inside `pin()`s it. Hyprland gives no cursor for a fresh surface until the mouse moves (`seen` flag).

Signals: `powerRequested`, `settingsRequested`, `portalRequested`, `mirrorRequested` (webcam mirror tile), `shotRequested` (Shot freezes the screen with grim, so the panel must be gone first).

Content: clock, Wi-Fi/Bluetooth pills (right click = list in `Picker`), round tiles (night, airplane, mic, record, capture...), sliders (volume, brightness; filled = white pill, empty = dots), Nothing/CMF earbuds ANC cells (`Sys.ear`), power modes (4 cells: saver/balanced/performance + ultra = 60 Hz, no animation/blur/shadows; via `Rules.setMode`) with game mode on the right (`Rules.store.game`: no animations/blur/shadows/gaps, tearing), mini player, notification cards (newest first, scrollable; click = default action + dismiss).
- `Picker.qml` (`kind` "wifi"|"bt"): networks sorted own, saved, by signal; unnamed (address-only) hidden; new secured network asks a PSK (no EAP; `nmcli` in demonshot Settings for that); right click on saved = forget; NM secret failure re-asks. Bluetooth: paired click = connect/disconnect, unknown = pair, and only mark `trusted` after pairing succeeds. Scans only while open.
- Recording: the record tile's right click (`picked`) slides `Rec` open by height inside `recWrap` (lazy `Loader`, animated only when `Rules.moving`); the panel stays open when starting a full-screen recording or stopping one (it closes only when an area selection is needed). Stopping/detecting gpu-screen-recorder matches the process by its truncated `comm` (15 chars).
- Peek: clicking controls keeps the auto-close behaviour of a peeked panel.
- `Rec.qml`: recording options (area, audio, fps, quality, cursor) stored in `Theme.state`, consumed by `Sys.recArgs()` (gpu-screen-recorder); red dot while recording is the only red on the panel.
- Max height = screen minus rest of panel, header sticky (the body scrolls, `bodyMax`) so lists never push the header off screen.
- Sliders: brightness, keyboard backlight (`Sys.hasKbl`, `Sys.kbl`) and volume; tiles: dnd, night, airplane, caffeine, mic, record, vpn, dark, shot.

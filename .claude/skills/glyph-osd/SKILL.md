---
name: glyph-osd
description: Glyph OSD / edge lights (glyph/Glyph.qml, Lit.qml) - volume, brightness, notification island, power notices, progress strip, keyboard-lock notices. Use when changing notifications or OSD behaviour.
---

# Glyph edges (`config/quickshell/glyph/glyph/`)

Replaces OSDs/popups with LED-like strips at screen edges (toggle `Theme.state.edges`). Fade out after 3 s.
- **Right edge**: volume / brightness / keyboard backlight (`level(k,v)`; Sys.vol/muted, Sys.bri, KbdLight.moved) bottom->top.
- **Top**: notification flash (critical = red) + "island" stack (`push(c, ref)`: snapshot fields `app, summary, body, icon, glyph, crit`; the live notification object kept in `refs` for actions; max `most`, oldest alive leaves). Positioned under the bar when the bar is on top of the focused screen. Action button text = "default" action or the only one.
- **Bottom**: progress of long tasks (notifications with hint `value`) and the focus timer (`Focus.qml`).
- Power notices (plugged/unplugged, fully charged, 15 % warn, 5 % red) are island pills bypassing notification history; `armed` avoids firing at startup. On plug state change it calls `Rules.setMode(UPower.onBattery ? 0 : 3)` (ultra on battery, performance on AC).
- Keyboard notices: Caps/Num lock and layout from Hyprland (`Theme.state.notifyCapsLock/NumLock/Layout/Power/LowBattery/Fullscreen`), DND via `Theme.state.dnd` (critical always shows), per-app muting `mutedNoteApps`.
- `Lit.qml`: segmented scale (`n`, `f`, `vertical`); lit segments glow, unlit ones are drawn separately without the effect.
- Prefs -> notifications UI is `prefs/NoticePrefs.qml`.

---
name: glyph-cal
description: Glyph calendar and focus timer (cal/Cal.qml, Focus.qml) - opens from the bar clock; month grid and dotted timer ring. Use when editing calendar or timer.
---

# Cal + Focus (`config/quickshell/glyph/cal/Cal.qml`, `Focus.qml`)

Click the bar clock (`Bar.clockClicked` -> `cal.toggle()`); Esc or click outside closes. 440px panel next to the bar (on the screen side), centred opposite the clock, slides out of the bar (offset = bar inner edge 14+64 plus 14 gap). Month 7x6 grid (today = white circle), arrows and Left/Right page, click month title = back to today. Below: timer ring of dots filling clockwise, minute presets, start/pause (Space), reset.
`Focus.qml` (singleton at shell root) counts against an end timestamp, not ticks (no drift): `set(m)`, `reset()`, `toggle()`, `mmss(ms)`, `done` signal. While running, **Glyph fills the bottom strip** (progress). It lives in memory: a shell restart resets it (to persist, move into `Theme.state`).

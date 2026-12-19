---
name: glyph-deck
description: Glyph Deck dashboard (deck/Deck.qml) - bottom-edge panel with clock, weather, system rings, network matrix, player. Use when editing deck sections.
---

# Deck (`config/quickshell/glyph/deck/Deck.qml`)

Dashboard sliding up from the bottom edge, centered. Open: `Super+Space` (`shell:altar`, `toggle()` picks the focused monitor's screen) or cursor held 150 ms in a 2px bottom strip; leaves 300 ms after the cursor goes. No scrim, no keyboard: peek and leave. One window per screen, at most one open (`on`). The 2px hover strip is a separate window without blur: while the deck is closed the big `glyph-deck` window must not be mapped in Hyprland.

Sections = `Theme.state.deck` ordered ids (from `Theme.decks`), columns separated by dot columns (36 px) with 52 px margins. Sections: clock/date/ISO week + daylight segments sunrise->sunset; weather now + 4 days (glyphs through dot mask); resources (cpu/mem/gpu rings with temps, top processes as segments, per-core matrix with white top dot); network (rx/tx Doto + 40 s matrix, rx grows up, tx grey down; scale = window peak, >= 10 kb/s); player (spinning dotted cover; firefox sends no length).
- Opening sets `Sys.deckOpen` -> SysStats runs detailed polling (also used by Home when idle).
- Height budget `root.h = 232`: ring 109 + 18 gap + 19 label -> matrix <= 86. Avoid width<->size binding loops (use the stable column width 126).
- Reorder/edit in Prefs -> DECK (drag sections; the miniature shows deck at bottom and Quick at right). Glass part: `deck`.

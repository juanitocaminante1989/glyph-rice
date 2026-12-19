---
name: glyph-power
description: Glyph power menu (power/Power.qml) - Super+Esc fullscreen word list with uptime ring. Use when editing the power menu.
---

# Power (`config/quickshell/glyph/power/Power.qml`)

`Super+Esc` (`shell:power`, also `vars.kbSession`/`kbPower`) or the bar power piece / Quick. Screen almost black; left a column of Doto words (selected one large with a red dot, others Mute; Up/Down grows/shrinks smoothly); right a 60-dot ring = **uptime** as a fraction of a 6 h shift. `open()`, `close()`, `accept()` runs the action. Prefs uses the same word-column pattern. Not to be confused with *power modes* (saver/balanced/performance/ultra) which live in Quick + `Rules.setMode` and idle times per mode in Prefs -> IDLE.

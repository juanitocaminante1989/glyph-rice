---
name: glyph-launcher
description: Glyph launcher (launcher/Launcher.qml) - tap Super; apps grid, style picker, tray apps, calculator, fuzzy search. Use when changing launcher modes or search.
---

# Launcher (`config/quickshell/glyph/launcher/Launcher.qml`)

Tap Super (release without any Super+key; `launcherArm`/`launcherInterrupt` shortcuts) or `XF86Search`. 860px centred panel, screen dims to 74 %. Search pill with red caret; **modes as chips (Tab)**: `apps | style | tray | calc`. Appears like Charms/Clip: rise 24 + fade. Selected cell = white circle; icons are theme icons as dots in circles (`icon(name)` falls back to application-x-executable).
- **apps**: no query -> "recent" + all apps in a 6-column grid with an alphabet rail on the right. Fuzzy `match(s,q)` (subsequence; word start/consecutive ranks higher; `hl` = matched indices). Blocks `{head, sub, items}`; each cell has row/col for arrow navigation; `move(dr,dc)`, `launch()`. `DesktopEntries` adds ~160 entries one by one at startup: rebuild only after values go quiet (`appsT` debounce) or the UI freezes. Cells are indexed, not rebuilt per keystroke.
- **style**: where colour comes from (nothing / wallpaper tones + variants / palettes), then theme; same data as Prefs STYLE (`Theme.styles`). Circles = samples, dot = current; Enter applies and does NOT close. Search also matches palette group ("catppuccin").
- **tray**: background apps from SystemTray (discord, telegram...): click = their window, hover = their menu card under the circle. Built only while this mode is open (otherwise each tooltip count change rebuilds). Name = tooltip (discord title is empty); `onlyMenu` items keep launcher open.
- **calc**: `libqalculate` answer big, Enter copies.
- Pinning Super+D (telegram), Super+M (spotify) etc. are hypr binds, not launcher.

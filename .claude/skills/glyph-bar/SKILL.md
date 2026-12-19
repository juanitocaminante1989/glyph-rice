---
name: glyph-bar
description: Glyph top/left bar (bar/Bar.qml, App.qml, AppState.qml, Card.qml, ClaudeCard.qml, Chip.qml) - tray pieces, groups, pinned apps, privacy pill, battery card chart, Claude usage card. Use when changing the bar or its hover cards.
---

# Bar (`config/quickshell/glyph/bar/`)

Pill at the left edge or top (`Theme.state.barAt`, `vert = barAt !== "top"`; everything vertical on the side, row on top). One `Bar` window per screen, shown if `Theme.scr(name,"bar")`.

Order: mark (16-dot ring = launcher click, centre goes red while recording/mic) -> workspace dots (current stretches to a 28px white pill, occupied grey, empty line; 6..10 shown) -> window title (optional) -> Doto clock (click -> Cal) -> tray.

Signals to shell.qml: `markClicked` (launcher), `trayClicked` (quick), `powerClicked`, `clockClicked` (cal).

## Tray
`Theme.state.bar` = ordered ids; `Theme.state.barSplit` = groups opened into their members; `Theme.state.barApps` = pinned apps (Prefs -> BAR APPS). `barParts` expands groups (`apps` -> `app:<key>`). `parts` maps id -> component (layout, wifi, bluetooth, sound (wheel = volume), notes, battery, mode (power mode folded into battery), power, cat (RunCat, speed follows CPU), claude, steam, discord, privacy, vpn, clean, sys, apps...). Ids not in the "own click" list open Quick on click.
- Adding a tray piece: add the component, register in `parts`, add it to Prefs' tray palette (prefs/Tray.qml, section + glyph maps in Prefs.qml) and, if it must not open Quick, to the exclusion list in `part.quick`.
- **Privacy** pill: red while mic/camera/screen capture is active (`services/Privacy`); on a top bar, hover expands to app names.
- **Cards**: `Card.qml` is the hover popover (props `barHot`, `at`, `cw`; children go in a margin-26 column). `Chip.qml` = pill button (`on`, `warn`, `small`, `tapped`). Used by sys/apps/conn groups and the battery card (chart with live / 1 h / 24 h views and hover readout, data from `services/BatteryHistory`: one sample/min of UPower in `~/.cache/glyph/battery-history.json`, live 1 s watts only while viewed). Health/cycles/temp from `services/Battery` (sysfs, polled 5 s only while `active`).
- **ClaudeCard**: two rings (5 h and week), today and session; data from `services/ClaudeUsage` which reads `~/.cache/claude-usage/state.json` (written by `claude-usage-statusline`); red from 80 %, grey after 300 s idle; icon hidden if `claude` is not installed; buttons: new session, settings (config.toml in kitty).
- **App / AppState**: pinned apps. `AppState` (no drawing) = status per key: preset (`Theme.appPresets`: steam, discord with quit commands/clients) or a .desktop id. States: dark grey = not running, grey = window exists but not on screen (minimised/special workspace), white = on screen; `running` via `pgrep -x` every 4 s (tray-only apps). Click = show, else launch; right-click menu focus/quit (`pkill` by comm or `quitCommand`).
- Sys group (cpu/mem/disk) turns red when hot/full (disk alert).

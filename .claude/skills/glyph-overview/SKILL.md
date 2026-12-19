---
name: glyph-overview
description: Glyph Mission-Control style overview (overview/Overview.qml, OverviewPanel.qml, WinTile.qml, WsThumb.qml) - workspaces strip and live window captures. Use when editing overview.
---

# Overview (`config/quickshell/glyph/overview/`)

`Ctrl+Super+Up` opens, `Ctrl+Super+Down` or Esc closes (`shell:overview`, `shell:overviewClose`).
- `Overview.qml` = hub shared by all monitors (state + actions: `open/close/toggle`, `commit(id,address)`, `send(address,id)` move window, `closeWindow`). `commit` must close first, wait for focus release, then switch: while open the panel holds exclusive keyboard focus and Hyprland returns focus to the last window on close, which would roll the switch back.
- `OverviewPanel.qml` = one per monitor: top strip of that monitor's workspaces (empty hidden except current/selected; special ws id < 0 excluded), windows of the selected workspace below as a grid choosing the column count that makes tiles biggest, last row centred. Keys: Left/Right select workspace, Enter go. Strip rises from below; windows zoom from their real position (`start*` in WinTile). Uses the workspace's own ObjectModel (not `.values`, which would recreate all tiles and restart all captures).
- `WinTile.qml`: `ScreencopyView` live capture only while open, icon + title below, click = go, x / middle click = close, drag onto a thumbnail = move to that workspace (card drags, zoom group offsets). Workaround: Hyprland may end screencopy ("Ending recording due to screencopy failure") and ScreencopyView won't resume; if no frame while open, re-attach up to 12 times every 0.25 s.
- `WsThumb.qml`: workspace thumbnail drawn as rectangles at the windows' monitor positions (not captures), click = select, `DropArea` takes dropped windows.

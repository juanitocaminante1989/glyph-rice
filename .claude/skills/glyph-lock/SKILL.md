---
name: glyph-lock
description: Glyph lock screen (lock.qml, lock/LockSurface.qml, pam/lock) - separate process, Doto clock, dotted password field. Use when changing the lock screen or PAM auth.
---

# Lock (`config/quickshell/glyph/lock.qml`, `lock/LockSurface.qml`, `pam/lock`)

Separate process (`qs -p .../glyph/lock.qml`, launched by `rice lock`, `Super+L`; `Super+Alt+L` raises it again if it died). If the shell crashes the lock survives; if the lock crashes Hyprland keeps the screen closed. Exits on unlock. Uses `WlSessionLock` (hot reload recreates it: the old process hangs with no screen); in quickshell 0.3.2 `lockedChanged` isn't emitted after `locked = false`, so it exits on `secure` dropping.

Look: full-width Doto clock, date + weather labels, corners with layout (from Hyprland `activelayout`)/network/battery/unread count (`Theme.state.unread`). Bottom: avatar (`~/.face` as dots, else gradient `Art`) in a ring of dots, name, pill field: typed chars = white dots, red caret, up to six unlit after caret. Wrong password -> everything red, field shakes (`shake`). While PAM thinks a wave runs along the dots. Reveal choreography: `t` 0->1 linear, per-element phase `ph(a,b)` ease-out-quart; on accept `auth.leaving` runs it backwards faster.
Theme: loads `Theme` and uses ready-made wallpaper tones from glyph.json (no quantizer) so there is no red flash. PAM service file: `pam/lock`.

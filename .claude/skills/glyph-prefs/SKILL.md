---
name: glyph-prefs
description: Glyph settings app (prefs/*.qml, 1800-line Prefs.qml) - sections, search, drag layouts for home/deck/bar, idle per power mode, region, apps, audio, notifications. Use when adding or changing a setting.
---

# Prefs (`config/quickshell/glyph/prefs/`)

`Super+I` (`shell:settings`). Not a form: a left column of Doto words (selected one large with a red dot, like Power), the live section on the right. Keys: Up/Down sections, Tab items, Left/Right change, typing = search (`PrefsSearch.qml`), Esc closes. The last section is remembered. Panel takes keyboard Exclusive on a single screen; with several monitors it is on-demand (click elsewhere steals, click here returns). Everything applies live: `Theme.state` (glyph.json) and `Rules.store` (rules.json shared with Demon's Shot) + the matching apply; window gaps/border/blur/shadows go through `Theme.apply()` (calling `Rules.windows()` would restore Demon's Shot look).

Files: `Prefs.qml` (main, sections, layout editors), `Toggle` (pill), `Dial` (dot ring: drag around, wheel), `Pick`, `Swatch` (style mockup), `Desk` (DISPLAY/windows desktop mock-up), `Tray` (bar tray palette; ids come from `Theme.bars`, their section and glyph maps are in `Prefs.qml`), `BarApps` (pin your own apps: BAR APPS), `AppPrefs` (default apps + shortcuts; "Follow system default", "Use Hyprland config"; system defaults via `system-apps.py`), `Audio`, `NoticePrefs`, `RegionPrefs` (weather location, clock, locale), `PrefsSearch`.
Sections include: look (wallpaper, Style, Lucent glass), home (3x3 bento editor, drag to swap, overflow shown pale), deck, bar (edge picker, drag tray order, split groups, sections), windows (gaps/rounding/corners), display (per-screen scale/Hz via `Rules`), idle/IDLE (minute scales for lock / screen off / sleep, **per power mode**: `idleMode` picks 0 saver / 1 balanced / 2 performance, default current), notifications, region, apps, audio, shell switch (only if other shells with `rice.json` sit alongside).

How to add a setting: add the property to the JsonAdapter in `Theme.qml` (`st`), a control in the right section (Toggle/Dial/etc.), register it in `PrefsSearch` so typing finds it, and wire consumers via `Connections` on `Theme.state` (see shell.qml `onRoundingChanged`...). For list-type settings copy the array, modify, reassign (JsonAdapter writes on assignment). Per-screen items use `Theme.setScr`.

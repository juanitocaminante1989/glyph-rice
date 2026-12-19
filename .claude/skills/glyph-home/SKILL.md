---
name: glyph-home
description: Glyph home screen (home/Home.qml, Back.qml, Gif.qml) - clock, greeting, 3x3 bento widgets, dot grid and orb background, cava matrix, cat gif tile. Use when editing desktop widgets or wallpaper backdrop.
---

# Home (`config/quickshell/glyph/home/`)

Two windows per screen:
- `Back.qml` - background layer: dot grid, halftone orb, wallpaper shader (`components/Wall`). Only redraws on wave/view change/orb breathing; stops when an image covers everything.
- `Home.qml` - transparent `bottom` layer above it: Doto clock, greeting (`Theme.state.name`, else `$USER`), bento of widgets. Frequent repaints (blinking colon = 2 fps timer, rings, spinning cover) live here on purpose.

Visibility: home is "alive" only when the screen's active workspace has no windows (`idle(screen)`); `covered` = a non-floating window exists -> Stage hidden so SysStats/RunCat don't repaint 2880x1800 for nothing. Floating dialogs leave it visible. `homes` = screens with home visible, shared values so Bindings of neighbouring homes don't fight.

Widgets: `Theme.state.widgets` (per-screen override possible), laid out left->right, top->bottom in 3 rows x 3; what doesn't fit is dropped. Kinds: weather (`services/Weather`, Open-Meteo, `weatherPlace` or `DEMONSHOT_LATLON` or ipinfo), calendar, rings (cpu, ram, gpu, disk, battery), health (battery wear; needs `Battery.dir`), player (spinning dotted cover, `services/Media`), buds (Bluetooth battery ring, else volume), cat (gif as dot matrix through the wall shader, `services/Gifs`, `Gif.qml`: click = next, wheel = browse, wave transition between two AnimatedImages), cava (round "Glyph Matrix": bass centre, highs out, runs only while home visible; `services/Cava`, `cava.conf`), system (cpu history matrix, 34 columns).
Adding a widget kind: implement in Home.qml, register in `Theme.widgets/kinds` and in Prefs' HOME section (glyph/size tables in Prefs.qml).
Settings: `grid`, `orb`, wallpaper options (`wall`, `wallDir`, `wallLook`, `wallPitch`, `wallBright`), `clock24`, `blink`, `gif`, `gifDir` (default `~/Pictures/Gifs`).

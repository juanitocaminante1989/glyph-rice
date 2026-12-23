---
name: glyph-home
description: Glyph home screen (home/Home.qml, Back.qml, Gif.qml) - clock, greeting, 3x3 bento widgets, dot grid and orb background, cava matrix, cat gif tile. Use when editing desktop widgets or wallpaper backdrop.
---

# Home (`config/quickshell/glyph/home/`)

Two windows per screen:
- `Back.qml` - background layer: dot grid, halftone orb, wallpaper shader (`components/Wall`). Only redraws on wave/view change/orb breathing; stops when an image covers everything.
- `Home.qml` - transparent `bottom` layer above it: Doto clock, greeting (`Theme.state.name`, else `$USER`), bento of widgets. Frequent repaints (blinking colon = 2 fps timer, rings, spinning cover) live here on purpose.

Window: `wantWindow` = enabled and not covered; 6 s after a tiled/fullscreen window covers it the whole 2880x1800 window is unmapped (`unmapT`) to free its render thread and VRAM.
Visibility: home is "alive" only when the screen's active workspace has no windows (`idle(screen)`); `covered` = a non-floating window exists -> Stage hidden so SysStats/RunCat don't repaint 2880x1800 for nothing. Floating dialogs leave it visible. `homes` = screens with home visible, shared values so Bindings of neighbouring homes don't fight.

Widgets: `Theme.state.widgets` (per-screen override possible; still a `string[]`, `""` = an empty width-1 cell) packed into a 3x3 grid by `bento.js` (`Home.bentoLayout`, memoised per `widgetKey`; widgets that do not fit are not shown). Without a battery (`Battery.dir === ""`) `health` is filtered out before packing. Kinds: weather (`services/Weather`, Open-Meteo, `weatherPlace` or `DEMONSHOT_LATLON` or ipinfo), calendar, rings (cpu, ram, gpu, disk, battery), health (battery wear; needs `Battery.dir`), player (spinning dotted cover, `services/Media`), buds (Bluetooth battery ring, else volume), cat (gif as dot matrix through the wall shader, `services/Gifs`, `Gif.qml`: click = next, wheel = browse, wave transition between two AnimatedImages), cava (round "Glyph Matrix": bass centre, highs out, runs only while home visible; `services/Cava`, `cava.conf`), system (cpu history matrix, 34 columns).
Adding a widget kind: implement the component in Home.qml, map it in the Loader `sourceComponent` table, register its width in `Theme.kinds` and its glyph/size in Prefs' HOME section (tables in Prefs.qml). Bindings that feed `SysStats`/`Media`/`Cava`/`Battery` use `Theme.shownWidgets(screen)` so a widget that does not fit does not poll.
Settings: `grid`, `orb`, wallpaper options (`wall`, `wallDir`, `wallLook`, `wallPitch`, `wallBright`), `clock24`, `blink`, `gif`, `gifDir` (default `~/Pictures/Gifs`).

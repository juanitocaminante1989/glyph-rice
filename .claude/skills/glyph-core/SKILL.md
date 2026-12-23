---
name: glyph-core
description: Conventions and shared infrastructure of the Glyph rice (Hyprland + Quickshell, Nothing OS look). Use before touching any QML under config/quickshell/glyph - Theme singleton, state file glyph.json, Sys, Rules, components, global shortcuts, install/symlinks.
---

# Glyph core

Rice for **Hyprland (Lua config) + Quickshell 0.3.x**, Nothing OS look: black, white dots, ONE red (`#D71921`). Code comments are mostly Russian (some Spanish/English); keep the local language of the file you edit.

## Layout
- `config/quickshell/glyph/` is the shell (symlinked to `~/.config/quickshell/glyph`). `shell.qml` is the `ShellRoot`: instantiates every module (Launcher, Quick, Power, Prefs, Glyph, Buds, Cal, Clip, Note, Charms, Deck, Shot, Vpn, Walls, Overview, Mirror) and, per screen (`Variants` over `Quickshell.screens`), `Back`, `Home`, `Hot`, `Bar`.
- Heavy popups are `LazyPanel { id; url }` in shell.qml (launcher, quick, power, prefs, cal, clip, note, charms, shot, mirror/webcam, walls): a URL `LazyLoader` created on first `open()/toggle()/peek()`, unloaded `unloadDelay` (350 ms, launcher 60 s) after it hides; `keepAlive` holds it while busy (prefs authorizing, note busy, shot visible). The panel root must expose `open()/close()/toggle()` and `visible`; signals are wired through a `Connections` on `<id>.item` (`ignoreUnknownSignals`). Module subfolders still need their `import "dir"` in shell.qml (QML type registration). **A running qs does not see NEW .qml files (hot reload only covers edited ones): restart qs after adding a file.**
- `bento.js` (`Theme.packWidgets/shownWidgets`): pure 3x3 bento packing shared by Home and Prefs HOME; `Theme.kinds` holds the width of every widget.
- `lock.qml` is a SEPARATE process (`qs -p .../lock.qml`, called by `rice lock`); it loads Theme too, so Theme must not depend on shell-only things (that's why the wallpaper ColorQuantizer lives in shell.qml).
- `components/` reusable pieces (Glass, Wall, Notch, Orb, Ring, Seg, Dm, Lb, Num, Icon, Art, Stage, Pile, Controls, GifDots, GlassWall) + `shaders/*.frag` with prebuilt `.qsb` (recompile with `qsb` after editing a `.frag`; both are versioned).
- `services/` headless singletons (SysStats samples by flags: `detailed` deck/performance, `home`/`homeGpu`/`homeDisk` widgets on screen, `cat` RunCat, `bar` sys/net/disk pieces; cheap cpu-only path otherwise): Backlight, Battery, BatteryHistory, Cava, ClaudeUsage, Dev (git repos, focused repo, CI), Gifs, KbdLight, Media, Privacy, Security (system checks, ports), SysStats, Weather. Dev and Security poll only under flags the bar binds: `watch` (its piece is in the bar) and `active` (its card is open).
- `settings/Rules.qml`: hypr rules store (`~/.config/demonshot/rules.json`, shared with Demon's Shot): monitor, input, motion, night light, hypridle, power modes.
- `settings/Rules.qml` also has `moving` (= motion on and not ultra/game): animations, timers and shaders that only decorate check it (bar, home, battery pulse), so game/ultra stop the repaints.
- `Sys.qml`: audio, brightness, keyboard layout/locks, rec, night, airplane, mic, Nothing earbuds (`ear`), bluetooth reconnect.
- `term/`: terminal/GTK/Qt themes copied/linked to `~/.config` (colored copies in `~/.local/state/rice/glyph`; edit `term/`, not the copies).
- `rice.json` + `config/quickshell/rice/` = shell switcher (`rice switch <name>`).

## Theme singleton (`Theme.qml`)
- Palette roles `greys[0..6]`: `bg, s1(bar/panels), s2(tiles/off), s3(lines/unlit dots), mute, grey(labels), fg(text/on)`; `ink` = text on white tile; `accent` = at most ONE live thing on screen; `red` = alarm only (battery, critical, wrong password). Light theme = same layout, greys reversed, red unchanged.
- Fonts: `Theme.dot` Doto (digits/short words, never < 26px), `ui` Ndot 55 (bundled, `config/fonts/Ndot55-Regular.otf`), `mono` Space Mono (CAPS labels), `nf` JetBrainsMono Nerd Font (icons). Kitty does not follow `Theme.mono`: `Theme.apply()` writes it Noto Sans Mono.
- Layout canvas is 1920x1080; `Theme.s` is the scale to the reference screen `Theme.ref` = the main monitor (`Rules.mon`, remembered in `store.main`), falling back to `Quickshell.screens[0]`. Do not take scale or sizes from `screens[0]` (fine as a last fallback): screen order depends on startup, and a 4K TV coming first doubled the scale. `Stage` scales layouts.
- Motion: `Theme.glide` = ease-out-quart bezier, `Theme.t` = 350 ms. No overshoot (except Buds spring).
- Colour source: `paint` "" (nothing) | "wall" (wallpaper tones x Material-You `variant`, `schemes.js`) | "scheme" (Catppuccin, Rose Pine, Gruvbox, Nord, Dracula, Tokyo Night, Everforest, Kanagawa). `Theme.make(o)` computes a palette for preview.
- Glass ("Lucent"): `isGlass(part)`, `surf(part)`, `tile(part)`, `rim(part)`; parts: bar, deck, widgets, term, quick, panels, island. `corner(px)` honours the corners setting.
- State: `Theme.state` (alias of a JsonAdapter on `glyph.json` in the rice state dir). Writing a property persists it. Rule: copy-modify-assign arrays/objects (`const a = [...]; st.x = a`), never mutate in place. Per-screen overrides: `Theme.scr(name,key)`, `setScr`, keyed by monitor model (`sid`).
- `Theme.apply()` repaints hypr borders/rounding/kitty; `Theme.apps()` repaints GTK/Qt. shell.qml re-applies after `configreloaded` and on palette change (300 ms debounce).

## Global shortcuts
Hyprland binds `hl.dsp.global("shell:<name>")` in `config/hypr/hyprland/keybinds.lua`; the shell registers `GlobalShortcut { appid: "shell"; name: ... }` in shell.qml. Names: launcher/launcherArm/launcherInterrupt (tap Super; any Super+key interrupts), altar (deck), quick, ward, settings, power, shot, pact (vpn), clip, note, charms, mirror (Super+Ctrl+M webcam), wall, overview/overviewClose, game, keyboardLocks, briUp/Down, kblUp/Down/Toggle. Adding a hotkey = add the `Shortcut` in shell.qml + the bind in keybinds.lua. User overrides go in `hypr/user.lua` (gitignored).

## Gotchas
- Hyprland 0.56 Lua: `Hyprland.dispatch('hl.dsp.focus({ workspace = "N" })')` takes Lua expressions.
- Do NOT add new inline `component` types in files that must hot-reload (breaks hot reload until qs restart): use a separate .qml (see bar/App.qml, bar/Card.qml).
- Destroyed `Binding` returns no value: keep Bindings outside delegates.
- Panels follow a family look: pill search with red caret, chips switched with Tab, selected row = white pill with black text.
- Install: `install.sh` (Arch pkgs incl. `qt6-multimedia` + `qt6-multimedia-ffmpeg` for Mirror, services, symlinks; it and `rice`/`Theme.apps()` never replace symlinks that point elsewhere), `--links` (symlinks only), `--sddm`. `rice start/restart/switch` run qs under a `rice watch` supervisor (pid in `~/.local/state/rice/watch`) that restarts it when hypr drops its wayland connection; `rice kill`/`stop` stops the supervisor first. `rice list` = folders with `rice.json`. No automated tests except `tests/test_ear.py` (`python -m unittest`). Contribution flow: branch from `dev`, PR into `dev`; say how it was tested in a live session.
- Test a change live: save the file (quickshell hot-reloads) and watch `qs log`/journal; `hyprctl reload` triggers `configreloaded` and shell re-applies its overrides.

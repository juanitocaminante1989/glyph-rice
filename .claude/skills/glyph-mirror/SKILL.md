---
name: glyph-mirror
description: Glyph webcam mirror (mirror/Mirror.qml) - Super+Ctrl+M or the camera tile in Quick; floating live camera preview with flip, crop, size and camera choice. Use when editing the mirror or its saved preferences.
---

# Mirror (`config/quickshell/glyph/mirror/Mirror.qml`)

Overlay layer window (`glyph-mirror`, no keyboard focus) showing a live webcam preview, like a mirror. Opens with `Super+Ctrl+M` (`shell:mirror` GlobalShortcut, `webcam.toggle()`) or the camera tile in Quick (`Quick.mirrorRequested`, which closes Quick first). It is a `LazyPanel` (id `webcam`) in shell.qml; the shell hands it `Theme.state` as `settings`. If it fails to load, shell.qml shows a notify-send asking for `qt6-multimedia` and a backend (`qt6-multimedia-ffmpeg`, both in install.sh).

- Needs QtMultimedia (`MediaDevices`, `Camera`). Virtual cameras (dummy video, v4l2loopback, virtualcam) are skipped when choosing the default; `bestFormat()` picks the camera format. The stream stops on `close()`.
- Controls (shown on hover): camera chip (cycles inputs, only if there is more than one), `16:10 / Native / 1:1` crop, `Flip` (mirrored by default), `×` close. The frame is dragged with the mouse, the wheel resizes it (180..720 px).
- Preferences live in `Theme.state.mirrorPrefs` = `{ crop, flipped, size, camera (device description), x, y }`, written on `close()`; `open()` restores them. Without `settings` (standalone preview) nothing is saved.
- Adding an option: add the property, read it in `open()`, include it in the `next` object in `close()`, and add a chip.

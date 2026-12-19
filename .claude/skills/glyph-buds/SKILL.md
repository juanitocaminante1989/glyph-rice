---
name: glyph-buds
description: Glyph Nothing/CMF earbuds support (buds/Buds.qml card, glyph/ear RFCOMM helper, tests/test_ear.py, Sys.ear, Quick ANC cells). Use when touching earbud battery/ANC.
---

# Buds (`config/quickshell/glyph/buds/Buds.qml`, `ear`, `tests/test_ear.py`)

- **Card**: when Nothing/CMF buds connect (`Sys.buds`) a card springs up from the bottom (like AirPods); device appears as a dot "Glyph" silhouette that resolves into a photo; charge rings (L, R, case when buds are in the case; one ring for over-ear/neckband) light in a wave. Click dismisses, auto-hides after 6 s, hover holds it. Skipped at shell start if already connected (`armed`). Animation vars: `t` card, `lit` silhouette, `pop`, `res`. Photo: `buds/<slug>.png` where `slug(name)` = lowercase, non-alphanumerics -> single hyphen (e.g. `nothing-ear-3.png`); Glyph tries Bluetooth alias, then hardware name, else a headphones icon.
- **`ear`** (python3 executable, no extension): `ear MAC` -> JSON `{"mode":4,"l":100,"r":95,"case":80}` (`case` only if in case; full-size/neckband give one `bat`; no ANC models have no `mode`); `ear MAC mode N` sets and returns the same. Modes: 1 high, 2 mid, 3 low, 4 adaptive, 5 off, 7 transparency. Protocol from Gadgetbridge `NothingProtocol.java`: RFCOMM channel looked up via SDP (service CTRL, RFCOMM uuid16 0003), frame `55, control, command, length, number, data, crc` with CRC-16/MODBUS; reply command has bit 0x8000 cleared. Battery payload: count then pairs (2 left, 3 right, 4 case, 6 single; level & 0x7f).
- **Sys.ear** polls on opening Quick; after connect the channel isn't ready so it retries every 2 s; recognises devices by name (non-Nothing look-alikes get polled while connected - known). `setAnc(m)` updates optimistically then `earRun(["mode", m])`; per-model mode sets mirror BudsLink `deviceConfigs`, unknown models get the full set.
- Tests: `python -m unittest tests/test_ear.py` (mocks sockets, no hardware).

---
name: glyph-vpn
description: Glyph VPN panel (vpn/Vpn.qml) - controls Clash Verge via its tray, profiles.yaml and mihomo socket; captive portal handling. Use when editing the VPN panel.
---

# Vpn (`config/quickshell/glyph/vpn/Vpn.qml`)

`Super+P` (`shell:pact`). 1040px centred panel. Left: 60-dot ring = tunnel (lit while System proxy or TUN is on, red centre dot = alive), pills System/TUN, mode chips, profile. Right: Doto speed, traffic matrix, nodes with latency segments, selected = white.
Everything comes from **Clash Verge** (like Demon's Shot): toggles, mode, nodes and ping are pressed through its **tray menu** (SystemTray items); profile from its `profiles.yaml`; traffic/connections from the mihomo core socket.
- **Language dependency**: tray items are found by English labels (`child(op, pre)` by `startsWith`) - Verge must be set to English; to support another language change the strings here (`modeNames`, "Test Latency", ...).
- Helpers: `checked`, `press(label...)` (sequential presses: Verge rebuilds the menu after each), `go(i)`/`route(i)`/`ping()`, `flip()` (turn both off; on restores the previous ones), `way(e)` parses a node item like `TCP PL <flag>-NODE | 48ms` into country/name/ping.
- Captive portals: tunnel and kill switch don't self-disable (a spoofed AP could claim "portal" any time). Instead a notification; clicking it disables the tunnel and opens the portal; when NM reports Full connectivity it re-enables. `Quick.portalRequested` -> `vpn.requestSignIn()`. Wifi network comes from `Vpn { wifiNetwork: quick.net }`.
- Uptime counts from shell start if the tunnel was already up.

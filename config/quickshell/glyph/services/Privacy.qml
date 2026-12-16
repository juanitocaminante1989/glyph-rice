pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick

// who is using the microphone, the camera or the screen right now, by app name — for the red privacy pill in the bar.
// Microphone and screen come from PipeWire links (no polling). The camera is mostly opened straight through V4L2
// (browsers, Zoom), past PipeWire: inotifywait sees /dev/video* opened or closed, then fuser says by whom
Singleton {
    id: root

    // ---- microphone: streams linked to the default source; glyph's own level meter (prefs → audio) doesn't count ----
    PwNodeLinkTracker { id: micLinks; node: Pipewire.defaultAudioSource }
    readonly property var mic: names(micLinks.linkGroups.map(g => g.target))

    // ---- screen: xdg-desktop-portal-hyprland makes one Video/Source node per share, named xdph-streaming-N ----
    readonly property var shares: Pipewire.nodes.values.filter(n => n.type === PwNodeType.VideoSource && (n.name ?? "").startsWith("xdph"))
    PwNodeLinkTracker { id: shareLinks; node: root.shares[0] ?? null }
    readonly property var shareApps: names(shareLinks.linkGroups.map(g => g.target))
    readonly property var screen: shares.length ? (shareApps.length ? shareApps : ["screen"]) : []

    // ---- camera: through PipeWire (the v4l2/libcamera source node linked) or straight through /dev/video* ----
    readonly property var camNode: Pipewire.nodes.values.find(n => n.type === PwNodeType.VideoSource && !(n.name ?? "").startsWith("xdph")) ?? null
    PwNodeLinkTracker { id: camLinks; node: root.camNode }
    property var camDirect: []
    readonly property var camera: [...new Set(names(camLinks.linkGroups.map(g => g.target)).concat(camDirect))]

    readonly property bool any: mic.length > 0 || camera.length > 0 || screen.length > 0

    // stream nodes are bound so their properties (application.name) are filled in
    PwObjectTracker { objects: micLinks.linkGroups.concat(camLinks.linkGroups, shareLinks.linkGroups).map(g => g.target).filter(n => !!n) }

    function names(nodes) {
        const out = [];
        for (const n of nodes) {
            if (!n) continue;
            const p = n.properties ?? {};
            const a = String(p["application.name"] ?? p["application.process.binary"] ?? n.description ?? n.name ?? "").toLowerCase();
            if (!a || a.includes("quickshell")) continue;
            if (!out.includes(a)) out.push(a);
        }
        return out;
    }

    // wait for open/close of any /dev/video*, one event per run so a camera that reappears after resume is picked up again;
    // no cameras — look again in a minute
    Process {
        running: true
        command: ["sh", "-c", "while :; do set -- /dev/video*; [ -e \"$1\" ] || { sleep 60; continue; }; inotifywait -qq -e open,close \"$@\" && echo ev; done"]
        stdout: SplitParser { onRead: camT.restart() }
    }
    // the burst of open/close settles first; pipewire/wireplumber holding the device is the PipeWire path, covered by links
    Timer { id: camT; interval: 400; onTriggered: camQ.running = true }
    Process {
        id: camQ
        command: ["sh", "-c", "for p in $(fuser /dev/video* 2>/dev/null); do cat /proc/$p/comm; done | sort -u"]
        stdout: StdioCollector {
            onStreamFinished: root.camDirect = text.split("\n").map(s => s.trim().toLowerCase()).filter(s => s && s !== "pipewire" && s !== "wireplumber")
        }
    }
    // something still has the camera: check now and then, a crashed app sends no close
    Timer { running: root.camDirect.length > 0; interval: 10000; repeat: true; onTriggered: camQ.running = true }
}

pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

// keyboard backlight, the sibling of Backlight: the first leds device whose name ends in kbd_backlight
// (apple::kbd_backlight on T2 MacBooks, tpacpi::kbd_backlight, asus::kbd_backlight…). Written through brightnessctl
// (logind, no udev rule needed). leds send no uevent on writes, so sysfs is read again before every step instead. No such LED — dev empty, nothing shown
Singleton {
    id: root

    property string dev: ""       // /sys/class/leds/<name>
    readonly property string name: dev.slice(dev.lastIndexOf("/") + 1)
    property real value: 0        // 0…1
    property real last: 0.5       // level to come back to when toggled on
    readonly property int steps: 10
    signal moved()                // every key press, even at the ends of the scale — for the edge OSD

    function read() {
        cur.reload();
        const v = parseInt(cur.text());
        if (!isNaN(v)) value = v / (parseInt(max.text()) || 1);
        if (value > 0) last = value;
    }
    function set(v) {
        const m = parseInt(max.text()) || 0;
        if (!m) return;
        const raw = Math.round(Math.max(0, Math.min(1, v)) * m);
        value = raw / m;
        if (value > 0) last = value;
        sync.restart();
        Quickshell.execDetached(["brightnessctl", "-q", "-d", name, "set", String(raw)]);
    }
    // linear steps from the nearest notch: the LED has few visible levels, a 4th-root curve like the screen's buys nothing
    function step(d) {
        if (!sync.running) read(); // a write still in flight — trust value, sysfs lags behind it
        set(Math.max(0, Math.min(steps, Math.round(value * steps) + d)) / steps);
        moved();
    }
    function toggle() { if (!sync.running) read(); set(value > 0 ? 0 : last); moved(); }

    Timer { id: sync; interval: 300; onTriggered: root.read() }
    GlobalShortcut { appid: "shell"; name: "kblUp"; description: "keyboard backlight +"; onPressed: root.step(1) }
    GlobalShortcut { appid: "shell"; name: "kblDown"; description: "keyboard backlight −"; onPressed: root.step(-1) }
    GlobalShortcut { appid: "shell"; name: "kblToggle"; description: "keyboard backlight on/off"; onPressed: root.toggle() }

    FileView { id: cur; path: root.dev ? root.dev + "/brightness" : ""; blockAllReads: true; printErrors: false }
    FileView { id: max; path: root.dev ? root.dev + "/max_brightness" : ""; blockLoading: true; printErrors: false }

    // brightnessctl -l -m -c leds: one «name,class,current,percent,max» per line
    Process {
        running: true
        command: ["brightnessctl", "-l", "-m", "-c", "leds"]
        stdout: StdioCollector {
            onStreamFinished: {
                const n = text.trim().split("\n").map(l => l.split(",")[0]).find(n => n.endsWith("kbd_backlight"));
                if (!n) return;
                root.dev = "/sys/class/leds/" + n;
                root.read();
            }
        }
    }
}

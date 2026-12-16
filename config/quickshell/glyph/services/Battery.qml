pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// battery health straight from sysfs (first /sys/class/power_supply/BAT*): wear against the design capacity, charge
// cycles, cell temperature and the power going in or out. Polled every 5 s, only while something shows it (active)
Singleton {
    id: root

    property bool active: false

    property string dir: ""          // /sys/class/power_supply/BAT0; empty — no battery
    readonly property bool ok: dir !== "" && design > 0
    property real full: 0            // µAh or µWh, whatever the driver reports
    property real design: 0
    readonly property real health: ok ? Math.min(1, full / design) : 0 // 0…1
    property int cycles: -1          // -1 — driver doesn't report it
    property real temp: NaN          // °C
    property real watts: 0           // >0 charging, <0 discharging
    property string status: ""       // Charging, Discharging, Full, Not charging

    Process {
        running: true
        command: ["sh", "-c", "ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -1"]
        stdout: StdioCollector { onStreamFinished: root.dir = text.trim() }
    }

    function f(name) { return root.dir ? root.dir + "/" + name : ""; }
    function num(v) { v.reload(); const n = parseFloat(v.text()); return isNaN(n) ? NaN : n; }

    FileView { id: chargeFull; path: root.f("charge_full"); blockAllReads: true; printErrors: false }
    FileView { id: chargeDesign; path: root.f("charge_full_design"); blockAllReads: true; printErrors: false }
    FileView { id: energyFull; path: root.f("energy_full"); blockAllReads: true; printErrors: false }
    FileView { id: energyDesign; path: root.f("energy_full_design"); blockAllReads: true; printErrors: false }
    FileView { id: cycleF; path: root.f("cycle_count"); blockAllReads: true; printErrors: false }
    FileView { id: tempF; path: root.f("temp"); blockAllReads: true; printErrors: false }
    FileView { id: currentF; path: root.f("current_now"); blockAllReads: true; printErrors: false }
    FileView { id: voltageF; path: root.f("voltage_now"); blockAllReads: true; printErrors: false }
    FileView { id: powerF; path: root.f("power_now"); blockAllReads: true; printErrors: false }
    FileView { id: statusF; path: root.f("status"); blockAllReads: true; printErrors: false }

    function poll() {
        if (!dir) return;
        // charge_* on most laptops (MacBooks included), energy_* on some ThinkPads
        let fl = num(chargeFull), ds = num(chargeDesign);
        if (!(fl > 0 && ds > 0)) { fl = num(energyFull); ds = num(energyDesign); }
        full = fl > 0 ? fl : 0;
        design = ds > 0 ? ds : 0;
        const c = num(cycleF);
        cycles = isNaN(c) ? -1 : c;
        const t = num(tempF);
        temp = isNaN(t) ? NaN : t / 10; // tenths of a degree
        statusF.reload();
        status = statusF.text().trim();
        // power_now in µW if the driver has it, else |current| × voltage; the sign comes from status, drivers disagree on it
        let w = num(powerF);
        if (isNaN(w)) w = Math.abs(num(currentF)) * num(voltageF) / 1e6;
        w = isNaN(w) ? 0 : Math.abs(w) / 1e6;
        watts = status === "Discharging" ? -w : status === "Charging" ? w : 0;
    }

    Timer { running: root.active && root.dir !== ""; interval: 5000; repeat: true; triggeredOnStart: true; onTriggered: root.poll() }
}

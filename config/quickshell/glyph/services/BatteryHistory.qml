pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

// historial de carga de la batería para el gráfico de la tarjeta del bar: una muestra por minuto de UPower.displayDevice,
// 24 h en ~/.cache/glyph/battery-history.json (sobrevive a reinicios del shell). Muestra: [epoch s, 0…1, cargando 0/1]
Singleton {
    id: root

    readonly property real span: 24 * 3600   // s que se guardan
    readonly property int step: 60           // s entre muestras
    property var samples: []
    property bool loaded: false
    property real now: Date.now() / 1000
    readonly property var dev: UPower.displayDevice
    readonly property bool ready: dev && dev.isLaptopBattery
    readonly property string path: Quickshell.env("HOME") + "/.cache/glyph/battery-history.json"

    function sample() {
        if (!ready || !loaded) return;
        const t = Math.floor(Date.now() / 1000);
        const s = root.samples.filter(x => t - x[0] <= span);
        const last = s[s.length - 1];
        if (last && t - last[0] < step / 2) return;
        s.push([t, Math.round(dev.percentage * 1000) / 1000, dev.state === UPowerDeviceState.Charging ? 1 : 0]);
        root.now = t;
        root.samples = s;
        file.setText(JSON.stringify(s));
    }

    // vista «en directo»: potencia real (W, |carga| o |descarga|) cada segundo mientras alguien la mira (liveOn); 5 min en memoria.
    // Muestra: [epoch s, W con signo: >0 cargando, <0 descargando]
    readonly property real liveSpan: 300
    property bool liveOn: false
    property var live: []
    Timer {
        running: root.liveOn && Battery.dir !== ""
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            Battery.poll();
            const t = Date.now() / 1000;
            const s = root.live.filter(x => t - x[0] <= root.liveSpan);
            s.push([t, Battery.watts]);
            root.live = s;
        }
    }

    Process { running: true; command: ["mkdir", "-p", Quickshell.env("HOME") + "/.cache/glyph"] }

    FileView {
        id: file
        path: root.path
        printErrors: false
        atomicWrites: true
        onLoadFailed: root.loaded = true
        onLoaded: {
            try {
                const t = Date.now() / 1000;
                const a = JSON.parse(text());
                // lo cargado va antes de lo muestreado mientras tanto
                const have = root.samples.length ? root.samples[0][0] : Infinity;
                root.samples = a.filter(x => Array.isArray(x) && t - x[0] <= root.span && x[0] < have).concat(root.samples);
            } catch (e) {}
            root.loaded = true;
        }
    }

    Timer { running: root.ready && root.loaded; interval: root.step * 1000; repeat: true; triggeredOnStart: true; onTriggered: root.sample() }
}

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs

// estado de una app fijada en el grupo «apps» (Theme.state.barApps), sin dibujo. key: «steam», «discord» (Theme.appPresets,
// con su cierre y sus clientes) o el id de un .desktop. Misma lógica que App.qml —instalado, ventana, a la vista—, más
// proceso vivo (apps en la bandeja), open() y quit()
Item {
    id: app

    required property string key

    readonly property var preset: Theme.appPresets[key] ?? null
    readonly property var ids: preset ? preset.ids : [key]
    // DesktopEntries carga de a poco: leer .values hace que el binding se repita al llegar
    readonly property var entry: DesktopEntries.applications.values.find(e => app.ids.includes(e.id)) ?? null
    readonly property string name: preset?.name ?? entry?.name ?? key
    readonly property string glyph: preset?.glyph ?? ""
    readonly property string icon: entry?.icon ?? ""
    readonly property var command: preset?.command ?? entry?.command ?? []
    readonly property var quitCommand: preset?.quitCommand ?? []
    // comm del proceso (15 letras): el binario del Exec, o los del preset
    readonly property var procs: preset?.procs ?? (command.length ? [command[0].split("/").pop().slice(0, 15)] : [])
    readonly property var match: {
        if (preset) return preset.match;
        const c = (entry?.startupClass || key).replace(/\.desktop$/i, "").replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
        return new RegExp("^" + c + "$", "i");
    }

    readonly property var win: Hyprland.toplevels.values.find(t => app.match.test(t.lastIpcObject?.class ?? "")) ?? null
    readonly property bool installed: !!entry || !!win
    readonly property bool shown: {
        const w = app.win?.lastIpcObject?.workspace;
        return !!w && Hyprland.monitors.values.some(m => m.activeWorkspace?.id === w.id || m.lastIpcObject?.specialWorkspace?.id === w.id);
    }
    // proceso vivo aunque no haya ventana (equibop, steam en la bandeja): pgrep por comm cada 4 s y al abrir la tarjeta
    property bool running: false
    readonly property bool alive: !!win || running
    readonly property string status: win ? (shown ? "on screen" : "hidden") : running ? "in tray" : "closed"
    function refresh() { if (procs.length) probe.running = true; }
    Process {
        id: probe
        command: ["sh", "-c", `pgrep -x '(${app.procs.join("|")})' >/dev/null`]
        onExited: code => app.running = code === 0
    }
    Timer { interval: 4000; repeat: true; running: app.procs.length > 0; triggeredOnStart: true; onTriggered: app.refresh() }
    Timer { id: after; interval: 1500; onTriggered: app.refresh() }

    function open() {
        if (!win) { if (entry) entry.execute(); else if (command.length) Quickshell.execDetached(command); return; }
        Hyprland.dispatch(`hl.dsp.focus({ window = "class:^${win.lastIpcObject.class}$" })`);
    }
    function quit() {
        after.restart();
        if (quitCommand.length) { Quickshell.execDetached(quitCommand); return; }
        const pid = win?.lastIpcObject?.pid;
        Quickshell.execDetached(["sh", "-c", (pid > 0 ? `kill ${pid}; ` : "") + procs.map(p => `pkill -x '${p}'`).join("; ")]);
    }
}

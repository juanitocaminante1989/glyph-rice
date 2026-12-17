import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// estado de un programa (steam, discord) sin dibujo: lo usa el grupo «apps» de la barra. Misma lógica que App.qml —
// instalado, ventana, a la vista—, más open() y quit()
Item {
    id: app

    required property string name
    required property var match
    required property var command
    required property string glyph
    required property var ids
    property var procs: []
    property var quitCommand: []

    readonly property var entry: DesktopEntries.applications.values.find(e => app.ids.includes(e.id)) ?? null
    readonly property var win: Hyprland.toplevels.values.find(t => app.match.test(t.lastIpcObject?.class ?? "")) ?? null
    readonly property bool installed: !!entry || !!win
    readonly property bool shown: {
        const w = app.win?.lastIpcObject?.workspace;
        return !!w && Hyprland.monitors.values.some(m => m.activeWorkspace?.id === w.id || m.lastIpcObject?.specialWorkspace?.id === w.id);
    }
    // proceso vivo aunque no haya ventana (equibop, steam en la bandeja): pgrep por comm cada 4 s y al abrir la tarjeta
    property bool running: false
    readonly property bool alive: !!win || running
    readonly property string state: win ? (shown ? "on screen" : "hidden") : running ? "in tray" : "closed"
    function refresh() { if (procs.length) probe.running = true; }
    Process {
        id: probe
        command: ["sh", "-c", `pgrep -x '(${app.procs.join("|")})' >/dev/null`]
        onExited: code => app.running = code === 0
    }
    Timer { interval: 4000; repeat: true; running: app.procs.length > 0; triggeredOnStart: true; onTriggered: app.refresh() }
    Timer { id: after; interval: 1500; onTriggered: app.refresh() }

    function open() {
        if (!win) { if (entry) entry.execute(); else Quickshell.execDetached(command); return; }
        Hyprland.dispatch(`hl.dsp.focus({ window = "class:^${win.lastIpcObject.class}$" })`);
    }
    function quit() {
        after.restart();
        if (quitCommand.length) { Quickshell.execDetached(quitCommand); return; }
        const pid = win?.lastIpcObject?.pid;
        Quickshell.execDetached(["sh", "-c", (pid > 0 ? `kill ${pid}; ` : "") + procs.map(p => `pkill -x '${p}'`).join("; ")]);
    }
}

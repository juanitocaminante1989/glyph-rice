import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs
import qs.components

// обзор, как Mission Control: Ctrl+Super+↑ открывает, Ctrl+Super+↓ или Esc закрывает. Сверху — воркспейсы монитора, где курсор
// (пустые не показываем, кроме текущего), под ними — окна выбранного воркспейса с живыми снимками. Клик по окну — к нему, клик по
// миниатюре — выбрать воркспейс, окно на миниатюру — перенести. ←→ — выбор воркспейса, ↵ — перейти
PanelWindow {
    id: root

    property bool shown: false
    property real t: shown ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }

    property string mon: ""
    property int sel: 1

    readonly property var mo: Hyprland.monitors.values.find(m => m.name === mon) ?? null
    readonly property real mscale: mo?.scale ?? 1
    readonly property real mw: (mo?.width ?? 1920) / mscale
    readonly property real mh: (mo?.height ?? 1080) / mscale
    readonly property int current: mo?.activeWorkspace?.id ?? 1

    // воркспейсы этого монитора: с окнами, текущий и выбранный. Специальные (id < 0) — нет
    readonly property var wss: Hyprland.workspaces.values
        .filter(w => w.id > 0 && w.monitor?.name === mon && (w.id === current || w.id === sel || w.toplevels.values.length > 0))
        .sort((a, b) => a.id - b.id)
    readonly property var selWs: wss.find(w => w.id === sel) ?? null
    readonly property var wins: selWs ? selWs.toplevels.values : []

    function open() {
        mon = Hyprland.focusedMonitor?.name ?? "";
        sel = Hyprland.focusedMonitor?.activeWorkspace?.id ?? 1;
        shown = true;
        stage.forceActiveFocus();
    }
    function close() { shown = false; }
    function toggle() { shown ? close() : open(); }

    // выбрать воркспейс: показать его окна (←→, клик по миниатюре — сразу commit). Сам переход — в commit
    function pick(id) { sel = id; }
    function step(d) {
        const i = wss.findIndex(w => w.id === sel);
        pick(wss[Math.max(0, Math.min(wss.length - 1, i + d))]?.id ?? sel);
    }
    // перейти на воркспейс (и к окну). Пока панель открыта, у неё эксклюзивный фокус клавиатуры, и при закрытии hypr возвращает его
    // последнему окну — оно на прежнем воркспейсе, и переход откатывается. Поэтому сначала закрываем, ждём, пока фокус отпущен,
    // и только потом переходим
    property var pending: null
    function commit(id, address) {
        const ws = wss.find(w => w.id === id);
        const last = ws?.lastIpcObject?.lastwindow ?? "";
        pending = { id, address: address || (last && last !== "0x0" ? last : "") };
        shown = false;
        commitT.restart();
    }
    function go(address) { commit(sel, address); }
    Timer {
        id: commitT
        interval: 120
        onTriggered: {
            const p = root.pending;
            if (!p) return;
            root.pending = null;
            Hyprland.dispatch(`hl.dsp.focus({ workspace = "${p.id}" })`);
            if (p.address) Hyprland.dispatch(`hl.dsp.focus({ window = "address:${p.address}" })`);
        }
    }
    function send(address, id) {
        Hyprland.dispatch(`hl.dsp.window.move({ workspace = "${id}", follow = false, window = "address:${address}" })`);
    }

    screen: Quickshell.screens.find(s => s.name === mon) ?? Quickshell.screens[0]
    visible: t > 0
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "glyph-overview"

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.95 * root.t
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    Stage {
        id: stage
        opacity: root.t
        // выезжает снизу вверх и растворяется обратно вниз: сдвиг вместе с прозрачностью от того же t
        transform: Translate { y: (1 - root.t) * 140 }
        focus: true
        Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) root.close();
            else if (e.key === Qt.Key_Left) root.step(-1);
            else if (e.key === Qt.Key_Right) root.step(1);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.go("");
            else return;
            e.accepted = true;
        }

        // ---- лента воркспейсов ----
        Row {
            id: strip
            y: 60
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 24
            Repeater {
                model: root.wss
                WsThumb {
                    required property var modelData
                    ws: modelData
                    mx: root.mo?.x ?? 0
                    my: root.mo?.y ?? 0
                    mw: root.mw
                    mh: root.mh
                    selected: modelData.id === root.sel
                    current: modelData.id === root.current
                    onPicked: root.commit(modelData.id) // клик — перейти и выйти; листать без перехода — ←→, перейти — ↵
                    onDropped: address => root.send(address, modelData.id)
                }
            }
        }

        // ---- окна выбранного воркспейса ----
        Item {
            id: area
            x: 120
            y: 290
            width: stage.width - 240
            height: stage.height - 290 - 70
            z: 2

            readonly property real gap: 28
            readonly property real aspect: root.mw / root.mh
            readonly property real cap: 40
            readonly property int n: root.wins.length
            // сетка, в которой плитки крупнее всего: перебираем число колонок
            readonly property var grid: {
                let best = { c: 1, w: 0, h: 0 };
                for (let c = 1; c <= Math.max(1, n); c++) {
                    const rows = Math.ceil(n / c);
                    let w = (width - gap * (c - 1)) / c;
                    let h = w / aspect + cap;
                    const hh = (height - gap * (rows - 1)) / rows;
                    if (h > hh) { h = hh; w = (h - cap) * aspect; }
                    if (w > best.w) best = { c, w: Math.min(w, 880), h: Math.min(w, 880) / aspect + cap };
                }
                return best;
            }

            Repeater {
                model: root.wins
                WinTile {
                    required property var modelData
                    required property int index
                    readonly property int cnt: Math.min(area.grid.c, area.n - Math.floor(index / area.grid.c) * area.grid.c)
                    toplevel: modelData
                    live: root.shown
                    width: area.grid.w
                    height: area.grid.h
                    // последний ряд — по центру
                    x: (area.width - (cnt * width + (cnt - 1) * area.gap)) / 2 + (index % area.grid.c) * (width + area.gap)
                    y: Math.floor(index / area.grid.c) * (height + area.gap)
                    onChosen: root.go(address)
                }
            }
            Lb {
                visible: area.n === 0
                anchors.centerIn: parent
                text: "no windows here"
                px: 14
            }
        }
    }
}

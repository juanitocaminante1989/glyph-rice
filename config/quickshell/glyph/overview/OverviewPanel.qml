import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs
import qs.components

// панель обзора одного монитора: сверху — воркспейсы этого монитора (пустые не показываем, кроме текущего), под ними — окна
// выбранного воркспейса с живыми снимками. Клик по окну — к нему, крестик или средняя кнопка — закрыть, клик по миниатюре —
// перейти на воркспейс, окно на миниатюру — перенести. ←→ — выбор воркспейса, ↵ — перейти. Состояние и действия — в Overview (hub)
PanelWindow {
    id: root

    required property var hub
    readonly property bool shown: hub.shown
    property real t: shown ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }

    readonly property string mon: screen?.name ?? ""
    readonly property bool focusHere: hub.focusMon === mon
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
    // модель окон — сам ObjectModel воркспейса, а не массив из values: массив новый на каждое изменение, Repeater пересоздавал бы все
    // плитки, и все снимки перезапускались разом (часть падала). Так уходит и приходит только одна плитка
    readonly property var winModel: selWs ? selWs.toplevels : null
    readonly property int winCount: selWs ? selWs.toplevels.values.length : 0

    onShownChanged: {
        if (!shown) return;
        sel = current;
        if (focusHere) stage.forceActiveFocus();
    }
    // закрыли последнее окно выбранного воркспейса — он исчез: возвращаемся на текущий
    onWssChanged: { if (shown && !wss.some(w => w.id === sel)) sel = current; }

    // выбрать воркспейс: показать его окна (←→). Сам переход — в commit
    function pick(id) { sel = id; }
    function step(d) {
        const i = wss.findIndex(w => w.id === sel);
        pick(wss[Math.max(0, Math.min(wss.length - 1, i + d))]?.id ?? sel);
    }
    function commit(id, address) {
        const ws = wss.find(w => w.id === id);
        const last = ws?.lastIpcObject?.lastwindow ?? "";
        hub.commit(id, address || (last && last !== "0x0" ? last : ""));
    }
    function go(address) { commit(sel, address); }

    visible: t > 0
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown && focusHere ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "glyph-overview"

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.95 * root.t
        MouseArea { anchors.fill: parent; onClicked: root.hub.close() }
    }

    Stage {
        id: stage
        focus: true
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) root.hub.close();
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
            // la franja sube desde abajo y aparece; las ventanas no se desplazan, hacen zoom desde su sitio real (WinTile)
            opacity: root.t
            transform: Translate { y: (1 - root.t) * 140 }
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
                    onDropped: address => root.hub.send(address, modelData.id)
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
            readonly property int n: root.winCount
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
                model: root.winModel
                WinTile {
                    required property var modelData
                    required property int index
                    readonly property int cnt: Math.min(area.grid.c, area.n - Math.floor(index / area.grid.c) * area.grid.c)
                    readonly property var o: modelData.lastIpcObject
                    // dónde está la ventana de verdad, en coordenadas del área: de ahí arranca el zoom
                    readonly property real kz: stage.width / root.mw
                    toplevel: modelData
                    live: root.shown
                    p: root.t
                    startX: ((o?.at?.[0] ?? 0) - (root.mo?.x ?? 0)) * kz - area.x
                    startY: ((o?.at?.[1] ?? 0) - (root.mo?.y ?? 0)) * kz - area.y
                    startW: (o?.size?.[0] ?? 0) * kz
                    startH: (o?.size?.[1] ?? 0) * kz
                    width: area.grid.w
                    height: area.grid.h
                    // последний ряд — по центру
                    x: (area.width - (cnt * width + (cnt - 1) * area.gap)) / 2 + (index % area.grid.c) * (width + area.gap)
                    y: Math.floor(index / area.grid.c) * (height + area.gap)
                    onChosen: root.go(address)
                    onCloseRequested: root.hub.closeWindow(address)
                }
            }
            Lb {
                visible: area.n === 0
                opacity: root.t
                anchors.centerIn: parent
                text: "no windows here"
                px: 14
            }
        }
    }
}

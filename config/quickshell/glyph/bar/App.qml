import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.components

// значок программы в трее бара: серый тёмный — не запущена, серый — окно есть, но не на экране (свёрнута, спецворкспейс
// вроде communication у discord), белый — на виду. Клик: показать окно, а нет его — запустить. Отдельным файлом, не inline
// component: новый inline component ломает горячую перезагрузку до рестарта qs
Icon {
    id: app

    required property var match      // RegExp по class окна
    required property var command    // что запустить, когда окна нет
    required property string glyph
    // имена процессов (comm) для «quit»: правый клик открывает меню, пусто (и нет quitCommand) — меню нет. Окна может не быть (свёрнут в трей), поэтому pkill, а не pid окна
    property var procs: []
    // свой мягкий выход вместо kill/pkill (steam -shutdown); задан — procs не нужен, меню есть и с ним одним
    property var quitCommand: []
    required property var ids        // id записей .desktop: хоть одна установлена — значок виден

    // установленная запись (DesktopEntries подгружает их по одной, биндинг дозаполнится сам). Запущенное окно считаем установленным
    // и без записи: flatpak и AppImage
    readonly property var entry: DesktopEntries.applications.values.find(e => app.ids.includes(e.id)) ?? null
    readonly property bool installed: !!entry || !!win

    // окно: первое по class. lastIpcObject обновляется шеллом на событиях hypr
    readonly property var win: Hyprland.toplevels.values.find(t => app.match.test(t.lastIpcObject?.class ?? "")) ?? null
    // виден: его воркспейс активен на каком-то мониторе (обычный или специальный)
    readonly property bool shown: {
        const w = app.win?.lastIpcObject?.workspace;
        return !!w && Hyprland.monitors.values.some(m => m.activeWorkspace?.id === w.id || m.lastIpcObject?.specialWorkspace?.id === w.id);
    }

    text: glyph
    color: !win ? Theme.mute : shown ? Theme.fg : Theme.grey

    function open() {
        if (!win) { if (entry) entry.execute(); else Quickshell.execDetached(command); return; }
        // class как есть: у steam и discord своя, адрес hypr в IPC не нужен. Спецворкспейс по focus сам выезжает
        Hyprland.dispatch(`hl.dsp.focus({ window = "class:^${win.lastIpcObject.class}$" })`);
    }

    TapHandler { onTapped: app.open() }

    // ---- правый клик: «focus» (нет окна — «open») и «quit» (убить процесс). Как карточки бара: ушёл с значка и меню — гаснет ----
    property bool menuOpen: false
    readonly property bool menuHot: menuOpen && (iconHov.hovered || menuHov.hovered)
    onMenuHotChanged: menuHot ? menuCloseT.stop() : menuCloseT.restart()
    Timer { id: menuCloseT; interval: 700; onTriggered: app.menuOpen = false }
    function quit() {
        menuOpen = false;
        if (quitCommand.length) { Quickshell.execDetached(quitCommand); return; }
        const pid = win?.lastIpcObject?.pid;
        Quickshell.execDetached(["sh", "-c", (pid > 0 ? `kill ${pid}; ` : "") + procs.map(p => `pkill -x '${p}'`).join("; ")]);
    }
    TapHandler { enabled: app.procs.length > 0 || app.quitCommand.length > 0; acceptedButtons: Qt.RightButton; onTapped: { app.menuOpen = !app.menuOpen; menuCloseT.restart(); } }
    HoverHandler { id: iconHov }

    PopupWindow {
        id: menu
        readonly property bool vert: Theme.state.barAt !== "top"
        property real t: app.menuOpen ? 1 : 0
        Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        visible: t > 0
        anchor.item: app
        anchor.rect: vert ? Qt.rect(app.width + 14, 0, 1, 1) : Qt.rect(0, app.height + 14, 1, 1)
        anchor.edges: Edges.Top | Edges.Left
        anchor.gravity: vert ? Edges.Bottom | Edges.Right : Edges.Bottom | Edges.Left
        implicitWidth: Math.ceil(180 * Theme.s)
        implicitHeight: Math.ceil(card.height * Theme.s)
        color: "transparent"

        Stage {
            Rectangle {
                id: card
                width: 180
                height: rows.height + 20
                radius: Theme.corner(28)
                color: Theme.surf("bar", false)
                border { width: 1; color: Theme.rim("bar") }
                opacity: menu.t
                transform: Translate { y: menu.vert ? 0 : -12 * (1 - menu.t); x: menu.vert ? -12 * (1 - menu.t) : 0 }
                HoverHandler { id: menuHov }

                Column {
                    id: rows
                    x: 10
                    y: 10
                    width: parent.width - 20
                    Rectangle {
                        width: parent.width
                        height: 36
                        radius: Theme.corner(18)
                        color: focusHov.hovered ? Theme.rim("bar") : "transparent"
                        Lb { anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter } text: app.win ? "focus" : "open"; color: Theme.fg }
                        HoverHandler { id: focusHov; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { app.menuOpen = false; app.open(); } }
                    }
                    Rectangle {
                        width: parent.width
                        height: 36
                        radius: Theme.corner(18)
                        color: quitHov.hovered ? Theme.rim("bar") : "transparent"
                        Lb { anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter } text: "quit"; color: Theme.red }
                        HoverHandler { id: quitHov; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: app.quit() }
                    }
                }
            }
        }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}

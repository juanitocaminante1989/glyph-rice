import QtQuick
import Quickshell.Hyprland
import qs
import qs.components

// миниатюра воркспейса в верхней ленте обзора: окна — прямоугольники по их месту на мониторе, не снимки (их было бы по десятку
// на ленту). Клик — выбрать, на неё же бросают окна из середины (DropArea). Выбранная — белая рамка
Item {
    id: th

    required property var ws         // HyprlandWorkspace
    required property real mx        // монитор: левый верх и размер в логических пикселях
    required property real my
    required property real mw
    required property real mh
    property bool selected: false
    property bool current: false     // воркспейс, который сейчас на экране
    signal picked
    signal dropped(string address)

    width: 256
    height: 144 + 28

    Rectangle {
        id: box
        width: 256
        height: 144
        radius: Theme.corner(22)
        color: Theme.surf("bar", false)
        border { width: th.selected ? 2 : 1; color: th.selected ? Theme.fg : drop.containsDrag ? Theme.accent : Theme.rim("bar") }
        clip: true
        opacity: th.selected || hov.hovered || drop.containsDrag ? 1 : 0.72
        Behavior on opacity { NumberAnimation { duration: 150 } }

        Repeater {
            model: th.ws.toplevels.values
            Rectangle {
                required property var modelData
                readonly property var o: modelData.lastIpcObject
                x: ((o?.at?.[0] ?? 0) - th.mx) / th.mw * box.width
                y: ((o?.at?.[1] ?? 0) - th.my) / th.mh * box.height
                width: (o?.size?.[0] ?? 0) / th.mw * box.width
                height: (o?.size?.[1] ?? 0) / th.mh * box.height
                radius: 4
                color: modelData.activated ? Theme.fg : Theme.mute
                opacity: modelData.activated ? 0.55 : 0.4
                border { width: 1; color: Theme.grey }
            }
        }
        Lb {
            visible: th.ws.toplevels.values.length === 0
            anchors.centerIn: parent
            text: "empty"
            px: 10
        }
        DropArea {
            id: drop
            anchors.fill: parent
            onDropped: d => { if (d.source?.address) th.dropped(d.source.address); }
        }
        HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: th.picked() }
    }
    Row {
        anchors { top: box.bottom; topMargin: 8; horizontalCenter: parent.horizontalCenter }
        spacing: 8
        Lb { text: th.ws.name; color: th.selected ? Theme.fg : Theme.grey; px: 11 }
        Rectangle { visible: th.current; width: 5; height: 5; radius: 3; color: Theme.red; anchors.verticalCenter: parent.verticalCenter }
    }
}

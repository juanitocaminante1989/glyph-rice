import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs
import qs.components

// ventana del workspace elegido: captura en vivo (ScreencopyView, sólo mientras el panel está abierto) y debajo icono + título.
// Clic — ir a ella; arrastrar a una miniatura de la ventana superior — moverla a ese workspace
Item {
    id: tile

    required property var toplevel   // HyprlandToplevel
    property bool live: false
    readonly property string address: toplevel.address.startsWith("0x") ? toplevel.address : "0x" + toplevel.address
    readonly property string appClass: toplevel.lastIpcObject?.class ?? ""
    readonly property var entry: DesktopEntries.heuristicLookup(appClass)
    signal chosen

    readonly property real cap: 40
    // ancho/alto de la captura dentro de la ficha: caben sin deformar
    readonly property real boxW: width
    readonly property real boxH: height - cap

    z: drag.active ? 100 : 0

    // la ficha se mueve; al soltar vuelve a su sitio
    Item {
        id: card
        width: tile.width
        height: tile.height
        scale: drag.active ? 0.6 : hov.hovered ? 1.02 : 1
        Drag.active: drag.active
        Drag.source: tile
        Drag.hotSpot.x: width / 2
        Drag.hotSpot.y: height / 2
        opacity: drag.active ? 0.85 : 1
        Behavior on scale { NumberAnimation { duration: 150 } }

        Rectangle {
            id: frame
            width: parent.width
            height: tile.boxH
            radius: Theme.corner(24)
            color: Theme.surf("bar", false)
            border { width: tile.toplevel.activated ? 2 : 1; color: tile.toplevel.activated || hov.hovered ? Theme.fg : Theme.rim("bar") }
            clip: true

            ScreencopyView {
                id: shot
                readonly property real k: sourceSize.width > 0 ? Math.min((frame.width - 12) / sourceSize.width, (frame.height - 12) / sourceSize.height) : 0
                anchors.centerIn: parent
                width: sourceSize.width * k
                height: sourceSize.height * k
                captureSource: tile.toplevel.wayland ?? null
                live: tile.live
                visible: hasContent
            }
            Image {
                visible: !shot.hasContent
                anchors.centerIn: parent
                width: 64
                height: 64
                source: Quickshell.iconPath(tile.entry?.icon || tile.appClass, "application-x-executable")
                sourceSize: Qt.size(64, 64)
            }
        }
        Row {
            x: 6
            y: tile.boxH + 10
            width: parent.width - 12
            spacing: 10
            Image {
                width: 20
                height: 20
                source: Quickshell.iconPath(tile.entry?.icon || tile.appClass, "application-x-executable")
                sourceSize: Qt.size(20, 20)
            }
            Lb {
                width: parent.width - 30
                anchors.verticalCenter: parent.verticalCenter
                text: tile.toplevel.title || tile.appClass
                elide: Text.ElideRight
                color: tile.toplevel.activated ? Theme.fg : Theme.grey
                px: 11
            }
        }
    }

    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: tile.chosen() }
    DragHandler {
        id: drag
        target: card
        onActiveChanged: {
            if (!active) {
                card.Drag.drop();
                card.x = 0;
                card.y = 0;
            }
        }
    }
}

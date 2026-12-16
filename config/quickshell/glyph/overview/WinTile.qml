import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs
import qs.components

// ventana del workspace elegido: captura en vivo (ScreencopyView, sólo mientras el panel está abierto) y debajo icono + título.
// Al abrir hace zoom: parte del sitio y tamaño reales de la ventana (start*) y se encoge a su ficha (p: 0 → 1; al cerrar, al revés).
// Clic — ir a ella; × o botón central — cerrarla; arrastrar a una miniatura de la franja superior — moverla a ese workspace
Item {
    id: tile

    required property var toplevel   // HyprlandToplevel
    property bool live: false
    property real p: 1               // progreso del zoom
    property real startX: 0          // dónde está la ventana de verdad (en coordenadas del área donde vive la ficha)
    property real startY: 0
    property real startW: 0
    property real startH: 0
    readonly property real q: startW > 0 && startH > 0 ? p : 1 // sin geometría conocida no hay zoom
    readonly property string address: toplevel.address.startsWith("0x") ? toplevel.address : "0x" + toplevel.address
    readonly property string appClass: toplevel.lastIpcObject?.class ?? ""
    readonly property var entry: DesktopEntries.heuristicLookup(appClass)
    signal chosen
    signal closeRequested

    readonly property real cap: 40
    // alto de la captura dentro de la ficha
    readonly property real boxH: height - cap

    // Hyprland a veces corta la grabación ("Ending recording due to screencopy failure") y ScreencopyView no la reanuda: queda sólo el
    // icono. Si con el panel abierto no hay imagen, se reengancha la captura (hasta 12 veces, cada 0,25 s)
    property int retries: 0
    property bool kick: false
    Timer {
        interval: 250
        repeat: true
        running: tile.live && !shot.hasContent && !tile.kick && tile.retries < 12
        onTriggered: { tile.retries++; tile.kick = true; kickT.restart(); }
    }
    Timer { id: kickT; interval: 60; onTriggered: tile.kick = false }
    onLiveChanged: if (live) retries = 0

    z: drag.active ? 100 : 0

    // el zoom desplaza todo el conjunto; dentro, la ficha (card) es lo que se arrastra y vuelve a su sitio al soltar
    Item {
        id: zoom
        x: (tile.startX - tile.x) * (1 - tile.q)
        y: (tile.startY - tile.y) * (1 - tile.q)
        width: tile.width
        height: tile.height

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
                width: tile.startW + (tile.width - tile.startW) * tile.q
                height: tile.startH + (tile.boxH - tile.startH) * tile.q
                radius: Theme.corner(24) * tile.q
                color: Theme.surf("bar", false)
                border { width: tile.toplevel.activated ? 2 : 1; color: tile.toplevel.activated || hov.hovered ? Theme.fg : Theme.rim("bar") }
                clip: true

                ScreencopyView {
                    id: shot
                    readonly property real m: 12 * tile.q
                    readonly property real k: sourceSize.width > 0 ? Math.min((frame.width - m) / sourceSize.width, (frame.height - m) / sourceSize.height) : 0
                    anchors.centerIn: parent
                    width: sourceSize.width * k
                    height: sourceSize.height * k
                    captureSource: tile.kick ? null : (tile.toplevel.wayland ?? null)
                    live: tile.live
                    visible: hasContent
                    onHasContentChanged: if (hasContent) tile.retries = 0
                }
                Image {
                    visible: !shot.hasContent
                    opacity: tile.q
                    anchors.centerIn: parent
                    width: 64
                    height: 64
                    source: Quickshell.iconPath(tile.entry?.icon || tile.appClass, "application-x-executable")
                    sourceSize: Qt.size(64, 64)
                }

                // cerrar: aparece al pasar el ratón por la ficha
                Rectangle {
                    id: closeBtn
                    readonly property bool shown: (hov.hovered || closeHov.hovered) && !drag.active && tile.q > 0.95
                    x: frame.width - width - 10
                    y: 10
                    width: 28
                    height: 28
                    radius: 14
                    color: closeHov.hovered ? Theme.red : Theme.surf("bar", false)
                    border { width: 1; color: closeHov.hovered ? Theme.red : Theme.rim("bar") }
                    opacity: shown ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        font { family: Theme.mono; pixelSize: 20 }
                        color: closeHov.hovered ? "white" : Theme.fg
                    }
                    HoverHandler { id: closeHov; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: tile.closeRequested() }
                }
            }
            Row {
                x: 6
                y: frame.height + 10
                width: parent.width - 12
                opacity: tile.q * tile.q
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
    }

    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: { if (!closeHov.hovered) tile.chosen(); } }
    TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: tile.closeRequested() }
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

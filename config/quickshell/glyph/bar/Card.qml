import QtQuick
import Quickshell
import qs
import qs.components

// tarjeta que sale al pasar el ratón por un grupo de la barra (sys, apps, conn): como la de claude. barHot — el ratón está en el icono;
// gana también el ratón en la tarjeta. Hijos: van a una columna con margen 26. Archivo aparte (inline component rompe la recarga en caliente)
PopupWindow {
    id: pop

    required property Item host   // la pill del бара
    required property bool vert
    property bool barHot: false
    property point at
    property int cw: 380
    default property alias content: body.data

    readonly property bool hot: barHot || hov.hovered
    property bool opened: false
    onHotChanged: hot ? openT.restart() : closeT.restart()
    Timer { id: openT; interval: 180; onTriggered: if (pop.hot) pop.opened = true }
    Timer { id: closeT; interval: 300; onTriggered: if (!pop.hot) pop.opened = false }

    property real t: opened ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
    visible: t > 0
    anchor.item: host
    anchor.rect: vert ? Qt.rect(host.width + 14, at.y, 1, 1) : Qt.rect(at.x, host.height + 14, 1, 1)
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: vert ? Edges.Top | Edges.Right : Edges.Bottom | Edges.Left
    implicitWidth: Math.ceil(cw * Theme.s)
    implicitHeight: Math.ceil(card.height * Theme.s)
    color: "transparent"

    Stage {
        Rectangle {
            id: card
            width: pop.cw
            height: body.height + 52
            radius: Theme.corner(36)
            color: Theme.surf("bar", false)
            border { width: 1; color: Theme.rim("bar") }
            opacity: pop.t
            transform: Translate { x: pop.vert ? -16 * (1 - pop.t) : 0; y: pop.vert ? 0 : -16 * (1 - pop.t) }
            HoverHandler { id: hov }
            Column { id: body; x: 26; y: 26; width: parent.width - 52; spacing: 18 }
        }
    }
}

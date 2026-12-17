import QtQuick
import qs
import qs.components

// botón-pastilla de las tarjetas de grupo (bar/Bar.qml). on — relleno blanco, warn — texto rojo, small — más bajo
Rectangle {
    id: chip
    property string text
    property bool on
    property bool warn
    property bool small
    signal tapped
    width: chipLb.implicitWidth + (small ? 28 : 36)
    height: small ? 34 : 40
    radius: Theme.corner(height / 2)
    color: on ? Theme.fg : chipH.hovered ? Theme.s3 : Theme.tile("bar")
    Lb { id: chipLb; anchors.centerIn: parent; text: chip.text; color: chip.on ? Theme.ink : chip.warn ? Theme.red : Theme.fg; px: 11 }
    HoverHandler { id: chipH; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: chip.tapped() }
}

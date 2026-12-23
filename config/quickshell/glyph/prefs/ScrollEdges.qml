import QtQuick
import qs
import qs.components

// затухание и шеврон у краёв Flickable, когда за краем ещё есть содержимое. Кладётся ребёнком Flickable (parent: сам Flickable, не contentItem)
Item {
    id: root
    property Flickable flick: parent
    property color tone: Theme.bg
    readonly property bool more_l: flick.contentX > 1
    readonly property bool more_r: flick.contentX < flick.contentWidth - flick.width - 1
    anchors.fill: parent
    z: 10

    Repeater {
        model: [false, true]
        Rectangle {
            id: e
            required property bool modelData
            readonly property bool shown: modelData ? root.more_r : root.more_l
            x: modelData ? parent.width - width : 0
            width: 64
            height: parent.height
            opacity: shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.t } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: e.modelData ? Qt.rgba(root.tone.r, root.tone.g, root.tone.b, 0) : root.tone }
                GradientStop { position: 1; color: e.modelData ? root.tone : Qt.rgba(root.tone.r, root.tone.g, root.tone.b, 0) }
            }
            Icon {
                anchors { verticalCenter: parent.verticalCenter; left: e.modelData ? undefined : parent.left; right: e.modelData ? parent.right : undefined; leftMargin: 10; rightMargin: 10 }
                text: e.modelData ? "\uf054" : "\uf053"
                font.pixelSize: 16
                color: Theme.fg
            }
        }
    }
}

import QtQuick
import QtQuick.Controls
import Quickshell
import qs
import qs.components

// Prefs → BAR APPS: qué apps enseña el grupo «apps» de la barra (Theme.state.barApps). Arriba las fijadas (✕ las quita),
// debajo búsqueda y lista de las apps instaladas: clic o ↵ fija/quita. steam y discord son presets (Theme.appPresets): sus
// clientes (equibop, vesktop…) cuentan como discord
Column {
    id: root

    property bool active: false
    readonly property var pinned: Array.from(Theme.state.barApps ?? [])
    readonly property var entries: active ? DesktopEntries.applications.values : []
    readonly property var choices: entries.filter(e => !e.noDisplay && e.id && !/[\r\n]/.test(e.id))
        .map(e => ({ id: e.id, key: keyOf(e.id), name: e.name, generic: e.genericName, icon: e.icon }))
    readonly property var searchItems: [["Bar apps", () => search.forceActiveFocus(), "pin apps group steam discord fijar apps barra"]]

    spacing: 16

    function keyOf(id) {
        for (const k in Theme.appPresets) if (Theme.appPresets[k].ids.includes(id)) return k;
        return id;
    }
    function infoOf(k) {
        const p = Theme.appPresets[k];
        const e = entries.find(x => (p ? p.ids : [k]).includes(x.id));
        return { name: p?.name ?? e?.name ?? k, icon: e?.icon ?? "", glyph: p?.glyph ?? "" };
    }
    function toggle(key) {
        Theme.state.barApps = pinned.includes(key) ? pinned.filter(k => k !== key) : [...pinned, key];
    }

    // fijadas
    Flow {
        width: 520
        spacing: 8
        Repeater {
            model: root.pinned
            Rectangle {
                id: chip
                required property string modelData
                readonly property var info: root.infoOf(modelData)
                height: 40
                width: row.width + 24
                radius: Theme.corner(20)
                color: Theme.s2
                Row {
                    id: row
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 9
                    Icon { visible: !!chip.info.glyph; text: chip.info.glyph; font.pixelSize: 18; anchors.verticalCenter: parent.verticalCenter }
                    Image {
                        visible: !chip.info.glyph && status === Image.Ready
                        width: 20; height: 20; sourceSize: Qt.size(20, 20); anchors.verticalCenter: parent.verticalCenter
                        source: chip.info.icon ? Quickshell.iconPath(chip.info.icon, true) : ""
                    }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: chip.info.name; textFormat: Text.PlainText; color: Theme.fg; font { family: Theme.ui; pixelSize: 16 } }
                    Lb { anchors.verticalCenter: parent.verticalCenter; text: "✕"; color: xH.hovered ? Theme.red : Theme.grey; px: 12
                        HoverHandler { id: xH; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.toggle(chip.modelData) } }
                }
            }
        }
        Lb { visible: root.pinned.length === 0; text: "nothing pinned"; color: Theme.mute }
    }

    // búsqueda + lista
    Column {
        width: 520
        spacing: 8
        Rectangle {
            width: parent.width
            height: 50
            radius: Theme.corner(25)
            color: Theme.s2
            border { width: search.activeFocus ? 1 : 0; color: Theme.fg }
            Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: "\u{F0349}"; color: Theme.grey }
            TextInput {
                id: search
                anchors { left: parent.left; leftMargin: 50; right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                activeFocusOnTab: true
                clip: true
                font { family: Theme.ui; pixelSize: 19 }
                color: Theme.fg
                selectionColor: Theme.mute
                Accessible.name: "Search apps"
                Text { visible: !search.text; text: "Search apps"; font: search.font; color: Theme.grey }
                Keys.onUpPressed: event => event.accepted = true
                Keys.onDownPressed: event => { if (list.count) list.forceActiveFocus(); event.accepted = true; }
            }
        }
        ListView {
            id: list
            width: parent.width
            height: 380
            clip: true
            spacing: 5
            boundsBehavior: Flickable.StopAtBounds
            activeFocusOnTab: true
            keyNavigationEnabled: false
            model: {
                const q = search.text.trim().toLowerCase();
                const seen = {};
                return root.choices.filter(a => [a.name, a.generic, a.id].some(t => t && t.toLowerCase().includes(q)))
                    .filter(a => !seen[a.key] && (seen[a.key] = true))
                    .sort((a, b) => Number(root.pinned.includes(b.key)) - Number(root.pinned.includes(a.key)) || a.name.localeCompare(b.name));
            }
            onModelChanged: { currentIndex = 0; positionViewAtBeginning(); }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Up) { if (currentIndex <= 0) search.forceActiveFocus(); else decrementCurrentIndex(); }
                else if (event.key === Qt.Key_Down) incrementCurrentIndex();
                else if (currentItem && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) root.toggle(currentItem.modelData.key);
                else return;
                event.accepted = true;
            }
            ScrollBar.vertical: ScrollBar {}
            Lb { anchors.centerIn: parent; visible: list.count === 0; text: search.text ? "no matching apps" : "no apps found" }

            delegate: Rectangle {
                id: item
                required property var modelData
                required property int index
                readonly property bool on: root.pinned.includes(modelData.key)
                width: list.width - 12
                height: 46
                radius: Theme.corner(13)
                color: on || hov.hovered || (ListView.isCurrentItem && list.activeFocus) ? Theme.s2 : Theme.s1
                border { width: ListView.isCurrentItem && list.activeFocus ? 1 : 0; color: Theme.fg }
                Image {
                    id: ic
                    x: 14; anchors.verticalCenter: parent.verticalCenter
                    width: 24; height: 24; sourceSize: Qt.size(24, 24); asynchronous: true
                    source: Quickshell.iconPath(item.modelData.icon || "application-x-executable", "application-x-executable")
                }
                Text {
                    anchors { left: ic.right; leftMargin: 13; right: dot.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    text: item.modelData.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.fg
                    font { family: Theme.ui; pixelSize: 18 }
                }
                Rectangle { id: dot; visible: item.on; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } width: 7; height: 7; radius: 3.5; color: Theme.accent }
                HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { list.currentIndex = item.index; root.toggle(item.modelData.key); } }
            }
        }
    }
}

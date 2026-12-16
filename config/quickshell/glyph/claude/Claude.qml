import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// лимиты Claude Code подробно: клик по значку claude в трее бара. Два кольца — 5 часов и неделя (сколько до сброса), ниже
// сегодня и текущая сессия, кнопка — новый терминал с claude. Данные — services/ClaudeUsage (state.json от claude-usage-statusline).
// Панель у трея (справа сверху, у левого края — внизу), выезжает от бара. Esc или клик мимо — закрыть
PanelWindow {
    id: root

    property bool open: false
    function toggle() { open = !open; }
    function close() { open = false; }

    // команда кнопки. Путь полный: ~/.local/bin в PATH у hypr нет
    readonly property var command: ["kitty", "--class", "claude", "-T", "claude", Quickshell.env("HOME") + "/.local/bin/claude", "--model", "sonnet", "--advisor", "opus"]
    function launch() { Quickshell.execDetached(command); close(); }

    property real t: open ? 1 : 0
    Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }

    visible: t > 0
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "glyph-claude"

    readonly property var d: ClaudeUsage.data
    readonly property var today: d.today ?? ({})
    readonly property var sess: d.session ?? ({})

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: (Theme.isGlass("panels") ? 0.25 : 0.35) * root.t
        MouseArea { anchors.fill: parent; onClicked: root.close() }
    }

    GlassWall {
        id: glass
        active: Theme.isGlass("panels") && root.visible
        screenName: root.screen?.name ?? ""
        screenW: stage.width
        screenH: stage.height
    }

    Stage {
        id: stage
        Rectangle {
            id: panel
            readonly property real off: 92 - 24 * (1 - root.t)
            readonly property bool onTop: Theme.state.barAt === "top"
            // трей — справа сверху или снизу слева: панель под ним
            x: onTop ? parent.width - width - 22 : off
            y: onTop ? off : parent.height - height - 22
            width: 440
            height: col.height + 52
            opacity: root.t
            radius: Theme.corner(36)
            color: glass.ready ? "transparent" : Theme.surf("panels", false)
            border { width: glass.ready ? 0 : 1; color: Theme.rim("panels") }
            Glass {
                wall: glass
                part: "panels"
                rad: panel.radius
                rx: panel.x
                ry: panel.y
                sw: stage.width
                sh: stage.height
            }
            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) root.close();
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.launch();
                else return;
                e.accepted = true;
            }
            MouseArea { anchors.fill: parent } // клик по панели не закрывает

            Column {
                id: col
                x: 26
                y: 26
                width: parent.width - 52
                spacing: 18

                Item {
                    width: parent.width
                    height: 24
                    Lb { anchors.verticalCenter: parent.verticalCenter; text: "claude · usage"; color: Theme.fg }
                    Lb {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: ClaudeUsage.has ? (ClaudeUsage.idle ? "idle" : "live") : "no data"
                        color: ClaudeUsage.has && !ClaudeUsage.idle ? Theme.accent : Theme.grey
                        px: 10
                    }
                }

                Row {
                    spacing: 20
                    Limit { title: "5 hours"; pct: ClaudeUsage.five; reset: ClaudeUsage.left(root.d.five_hour?.resets_at) }
                    Limit { title: "week"; pct: ClaudeUsage.week; reset: ClaudeUsage.left(root.d.seven_day?.resets_at) }
                }

                Rectangle { width: parent.width; height: 1; color: Theme.rim("panels") }

                Stat { label: "today"; value: ClaudeUsage.tokens(root.today.tokens) + " tok · " + ClaudeUsage.cost(root.today.cost_usd) }
                Stat {
                    visible: !!root.sess.id
                    label: "session"
                    value: (root.sess.model_name || "—") + " · " + ClaudeUsage.cost(root.sess.cost_usd)
                }
                Stat { visible: !!root.sess.id; label: "context"; value: root.sess.context_pct == null ? "—" : root.sess.context_pct + "%" }
                Stat { visible: !!root.sess.id; label: "lines"; value: "+" + (root.sess.lines_added ?? 0) + " / -" + (root.sess.lines_removed ?? 0) }
                Stat { label: "updated"; value: ClaudeUsage.has ? ClaudeUsage.ago() : "waiting for a Claude Code turn" }

                Rectangle { width: parent.width; height: 1; color: Theme.rim("panels") }

                Rectangle {
                    width: parent.width
                    height: 48
                    radius: Theme.corner(24)
                    color: Theme.fg
                    Row {
                        anchors.centerIn: parent
                        spacing: 10
                        Icon { anchors.verticalCenter: parent.verticalCenter; text: "\u{F09D1}"; color: Theme.ink }
                        Lb { anchors.verticalCenter: parent.verticalCenter; text: "new session · sonnet + opus"; color: Theme.ink }
                    }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.launch() }
                }
            }
        }
    }

    // кольцо лимита: заполнение — сколько потрачено, красное от ClaudeUsage.warn
    component Limit: Item {
        id: lim
        property string title
        property int pct: -1
        property string reset
        width: (col.width - 20) / 2
        height: 190
        Item {
            id: rg
            width: 150
            height: 150
            anchors.horizontalCenter: parent.horizontalCenter
            Ring {
                anchors.fill: parent
                n: 36
                dot: 5
                f: Math.max(0, lim.pct) / 100
                on: lim.pct >= ClaudeUsage.warn ? Theme.red : Theme.fg
            }
            Column {
                anchors.centerIn: parent
                Num { anchors.horizontalCenter: parent.horizontalCenter; text: lim.pct < 0 ? "?" : lim.pct + "%"; font.pixelSize: 34 }
                Lb { anchors.horizontalCenter: parent.horizontalCenter; topPadding: 6; text: lim.title; px: 10 }
            }
        }
        Lb {
            anchors { top: rg.bottom; topMargin: 12; horizontalCenter: parent.horizontalCenter }
            text: lim.reset ? "resets in " + lim.reset : "—"
            px: 10
        }
    }

    component Stat: Item {
        property string label
        property string value
        width: col.width
        height: 22
        Lb { anchors.verticalCenter: parent.verticalCenter; text: parent.label; px: 10 }
        Text {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: parent.value
            font { family: Theme.mono; pixelSize: 13 }
            color: Theme.fg
        }
    }
}

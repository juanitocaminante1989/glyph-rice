import QtQuick
import qs
import qs.components
import qs.services

// карточка лимитов Claude Code в поповере бара (hover на значке claude): два кольца — 5 часов и неделя, ниже сегодня и сессия.
// Данные и действия кнопок — services/ClaudeUsage
Column {
    id: col
    spacing: 14

    Item {
        width: parent.width
        height: ttl.height
        Lb { id: ttl; text: "claude · usage"; color: Theme.fg }
        Lb {
            anchors.right: parent.right
            text: ClaudeUsage.has ? (ClaudeUsage.idle ? "idle" : "live") : "no data"
            color: ClaudeUsage.has && !ClaudeUsage.idle ? Theme.accent : Theme.grey
            px: 10
        }
    }

    Row {
        spacing: 20
        Limit { title: "5 hours"; pct: ClaudeUsage.five; reset: ClaudeUsage.left(ClaudeUsage.data.five_hour?.resets_at) }
        Limit { title: "week"; pct: ClaudeUsage.week; reset: ClaudeUsage.left(ClaudeUsage.data.seven_day?.resets_at) }
    }

    Rectangle { width: parent.width; height: 1; color: Theme.rim("bar") }

    Stat { label: "today"; value: ClaudeUsage.tokens(ClaudeUsage.data.today?.tokens) + " tok · " + ClaudeUsage.cost(ClaudeUsage.data.today?.cost_usd) }
    Stat {
        visible: !!ClaudeUsage.data.session?.id
        label: "session"
        value: (ClaudeUsage.data.session?.model_name || "—") + " · " + ClaudeUsage.cost(ClaudeUsage.data.session?.cost_usd)
    }
    Stat { visible: !!ClaudeUsage.data.session?.id; label: "context"; value: ClaudeUsage.data.session?.context_pct == null ? "—" : ClaudeUsage.data.session.context_pct + "%" }
    Stat { visible: !!ClaudeUsage.data.session?.id; label: "lines"; value: "+" + (ClaudeUsage.data.session?.lines_added ?? 0) + " / -" + (ClaudeUsage.data.session?.lines_removed ?? 0) }
    Stat { label: "updated"; value: ClaudeUsage.has ? ClaudeUsage.ago() : "waiting for a Claude Code turn" }

    Rectangle { width: parent.width; height: 1; color: Theme.rim("bar") }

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
        TapHandler { onTapped: ClaudeUsage.newSession() }
    }

    Rectangle {
        width: parent.width
        height: 40
        radius: Theme.corner(20)
        color: "transparent"
        border { width: 1; color: Theme.rim("bar") }
        Lb { anchors.centerIn: parent; text: "settings"; color: Theme.fg }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: ClaudeUsage.openSettings() }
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

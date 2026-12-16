pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// лимиты Claude Code: ~/.cache/claude-usage/state.json пишет claude-usage-statusline (statusLine в ~/.claude/settings.json)
// на каждом ходу. Файл только читаем; FileView следит за ним сам, опроса нет
Singleton {
    id: root

    readonly property real stale: 300 // с без хода — серый, как idle у claude-usage
    readonly property real warn: 80   // % — красный

    property var data: ({})

    // установлен ли claude: в PATH или в ~/.local/bin (его в PATH у hypr нет). Значок бара прячется, пока нет
    property bool installed: false
    Process {
        running: true
        command: ["sh", "-c", 'command -v claude >/dev/null 2>&1 || [ -x "$HOME/.local/bin/claude" ]']
        onExited: code => root.installed = code === 0
    }
    readonly property bool has: five >= 0 || week >= 0
    readonly property int five: data.five_hour?.pct ?? -1 // -1 — нет данных
    readonly property int week: data.seven_day?.pct ?? -1
    readonly property real worst: Math.max(five, week)
    property real now: Date.now() / 1000
    readonly property bool idle: now - (data.updated_at ?? 0) > stale
    readonly property bool hot: worst >= warn

    function pct(v) { return v < 0 ? "?" : v; }
    // «2h 05m» до сброса окна; прошло — пусто
    function left(ts) {
        const s = (ts ?? 0) - now;
        if (s <= 0) return "";
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
        return h >= 24 ? Math.floor(h / 24) + "d " + h % 24 + "h" : h + "h " + String(m).padStart(2, "0") + "m";
    }

    function tokens(n) { return n >= 1e6 ? (n / 1e6).toFixed(1) + "M" : n >= 1e3 ? Math.round(n / 1e3) + "k" : String(n ?? 0); }
    function cost(v) { return "$" + (v ?? 0).toFixed(2); }
    function ago() {
        const s = Math.max(0, now - (data.updated_at ?? 0));
        return s < 60 ? "just now" : s < 3600 ? Math.floor(s / 60) + " min ago" : Math.floor(s / 3600) + " h ago";
    }

    // кнопки карточки в баре. Путь claude полный: ~/.local/bin в PATH у hypr нет
    function newSession() {
        Quickshell.execDetached(["kitty", "--class", "claude", "-T", "claude", Quickshell.env("HOME") + "/.local/bin/claude", "--model", "sonnet", "--advisor", "opus"]);
    }
    // config.toml от claude-usage (как кнопка Settings в claude-usage-popup): создаём, если нет; $VISUAL/$EDITOR, иначе nvim, в kitty
    function openSettings() {
        Quickshell.execDetached(["sh", "-c",
            'f="${XDG_CONFIG_HOME:-$HOME/.config}/claude-usage/config.toml"; mkdir -p "$(dirname "$f")"; [ -e "$f" ] || echo "# edit to taste" > "$f"; exec kitty --class claude-usage -T "claude usage settings" ${VISUAL:-${EDITOR:-nvim}} "$f"']);
    }

    // метка «ago/idle» живёт от часов: раз в минуту, пока файл молчит
    Timer { running: root.has; interval: 60000; repeat: true; onTriggered: root.now = Date.now() / 1000 }

    FileView {
        path: Quickshell.env("HOME") + "/.cache/claude-usage/state.json"
        watchChanges: true
        printErrors: false
        onFileChanged: this.reload()
        onLoaded: {
            try { root.data = JSON.parse(text()); } catch (e) { return; } // писатель меняет файл атомарно, но мало ли
            root.now = Date.now() / 1000;
        }
    }
}

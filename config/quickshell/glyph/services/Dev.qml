pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// desarrollo: repos git para el modo «dev» del lanzador y estado del repo activo para la pieza «git» de la barra.
//  · repos: find en ~ (profundidad 4), más recientes primero; se vuelve a buscar si pasó más de un minuto
//  · repo activo: pid de la ventana con foco (hyprctl) → cwd del proceso más joven de su árbol (el shell dentro de kitty) →
//    raíz git. Los editores no dan su carpeta por cwd, se saca del título: en Code-OSS es el nombre de un repo conocido; en
//    Android Studio / JetBrains, el nombre del proyecto, que su recentProjects.xml asocia a la carpeta.
//    Si la ventana no está en ningún repo, la pieza se oculta
//  · CI: último run de `gh run list` (si gh está y el repo es de GitHub), solo con la tarjeta abierta, caché de 90 s
// watch — la pieza está en la barra (sondeo cada 5 s); active — la tarjeta está abierta
Singleton {
    id: root

    readonly property string editor: "code-oss"
    property bool watch: false
    property bool active: false

    // ---------------------------------------------------------------- proyectos
    property var repos: []          // [{ path, name, mtime }]
    property real scanAt: 0
    property string last: ""        // último proyecto abierto desde el lanzador
    readonly property string home: Quickshell.env("HOME")

    function scan(force) {
        if (!force && Date.now() - scanAt < 60000) return;
        scanAt = Date.now();
        findP.exec(["sh", "-c", "find \"$HOME\" -maxdepth 4 \\( -name node_modules -o -name .cache -o -name .cargo -o -name .rustup -o -name .npm -o -name .var -o -name .steam -o -name .wine -o -name target -o -name site-packages \\) -prune -o -type d -name .git -printf '%T@ %h\\n' 2>/dev/null"]);
    }
    Process {
        id: findP
        stdout: StdioCollector {
            onStreamFinished: root.repos = text.split("\n").map(l => {
                const i = l.indexOf(" ");
                return i < 0 ? null : { mtime: parseFloat(l.slice(0, i)), path: l.slice(i + 1) };
            }).filter(r => r).map(r => Object.assign(r, { name: r.path.split("/").pop() })).sort((a, b) => b.mtime - a.mtime)
        }
    }

    function open(path) {
        last = path;
        lastFile.setText(path);
        Quickshell.execDetached({ command: [editor, path], workingDirectory: path });
        probe();
    }
    function terminal(path) { Quickshell.execDetached({ command: ["kitty", "--directory", path], workingDirectory: path }); }

    Process { running: true; command: ["mkdir", "-p", root.home + "/.cache/glyph"] }
    FileView {
        id: lastFile
        path: root.home + "/.cache/glyph/dev-last"
        printErrors: false
        onLoaded: root.last = text().trim()
    }

    // ---------------------------------------------------------------- repo activo
    property string repo: ""        // raíz del repo (vacío — ninguno visto)
    readonly property string name: repo.split("/").pop()
    property string branch: ""
    property string upstream: ""
    property int ahead: 0
    property int behind: 0
    property int staged: 0
    property int modified: 0
    property int untracked: 0
    property int conflicts: 0
    property int stash: 0
    property string subject: ""
    property string when: ""
    readonly property int changes: staged + modified + untracked + conflicts
    readonly property bool dirty: changes > 0

    // ci: "" sin dato · "ok" · "fail" · "run" · "other"
    property string ci: ""
    property string ciName: ""
    property var ciAt: ({})

    function probe() { if (!winP.running) winP.exec(["hyprctl", "-j", "activewindow"]); }
    onActiveChanged: if (active) { probe(); ciCheck(); }
    Timer { running: root.watch; interval: 5000; repeat: true; triggeredOnStart: true; onTriggered: root.probe() }

    Process {
        id: winP
        stdout: StdioCollector {
            onStreamFinished: {
                let w = null;
                try { w = JSON.parse(text); } catch (e) {}
                const cls = String(w?.class ?? ""), pid = w?.pid ?? 0;
                if (/code/i.test(cls)) {
                    // el título es «archivo - carpeta - Code»: la carpeta es uno de los repos conocidos
                    const parts = String(w?.title ?? "").split(" - ").map(x => x.trim());
                    const hit = root.repos.find(r => parts.includes(r.name));
                    if (!hit && Date.now() - root.scanAt > 300000) root.scan(true);
                    return hit ? root.gitAt(hit.path) : root.clear();
                }
                if (/^jetbrains-/i.test(cls)) {
                    root.ideTitle = String(w?.title ?? "");
                    // configuración más reciente primero: puede haber varias versiones del IDE (y sus -backup)
                    return ideP.exec(["sh", "-c", "ls -t \"$HOME\"/.config/Google/*/options/recentProjects.xml \"$HOME\"/.config/JetBrains/*/options/recent*.xml 2>/dev/null | while IFS= read -r f; do cat \"$f\"; done"]);
                }
                // solo terminales: el cwd de un navegador u otra app gráfica no dice nada del proyecto
                if (!pid || !/kitty|alacritty|foot|wezterm|ghostty|konsole|terminal|xterm|terminator|tilix|^st$/i.test(cls)) return root.clear();
                cwdP.exec(["sh", "-c", [
                    "walk() { for c in $(pgrep -P $1); do echo $c; walk $c; done; }",
                    // el proceso más nuevo del árbol de la ventana, sin los auxiliares de kitty (kitten): el shell o lo que corra en él
                    "for p in $(walk $1 | tac); do [ \"$(cat /proc/$p/comm 2>/dev/null)\" = kitten ] && continue; d=$(readlink /proc/$p/cwd 2>/dev/null) && { echo \"$d\"; exit; }; done",
                    "readlink /proc/$1/cwd"
                ].join("\n"), "_", String(pid)]);
            }
        }
    }
    Process { id: cwdP; stdout: StdioCollector { onStreamFinished: root.gitAt(text.trim()) } }

    // Android Studio / JetBrains: el título es «proyecto» o «proyecto – archivo», y el nombre no tiene por qué ser el de la carpeta
    property string ideTitle: ""
    Process { id: ideP; stdout: StdioCollector { onStreamFinished: root.gitAt(root.ideProject(text, root.ideTitle)) } }
    function ideProject(xml, title) {
        const dec = x => x.replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(+n)).replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"").replace(/&apos;/g, "'").replace(/&amp;/g, "&");
        const opened = new Set();
        let best = "", len = 0;
        const entry = /<entry key="([^"]*)">([\s\S]*?)<\/entry>/g;   // el JS de QML no tiene matchAll
        for (let e; (e = entry.exec(xml));) {
            const path = dec(e[1]).replace("$USER_HOME$", home);
            if (/ opened="true"/.test(e[2])) opened.add(path);
            const names = [path.split("/").pop()];
            for (const re of [/ frameTitle="([^"]*)"/, /name="customProjectName" value="([^"]*)"/]) {
                const m = e[2].match(re);
                if (m) names.push(dec(m[1]));
            }
            // gana el nombre más largo: «App» no debe llevarse la ventana de «App - demo»
            for (const n of names)
                if (n.length > len && (title === n || [" – ", " - ", " ["].some(x => title.startsWith(n + x)))) { best = path; len = n.length; }
        }
        // diálogos (Settings…) y títulos sin proyecto: si solo hay uno abierto, es ese
        return best || (opened.size === 1 ? [...opened][0] : "");
    }

    // la ventana con foco no está en ningún repo (o no hay ventana): la pieza de la barra se oculta
    function clear() {
        repo = ""; branch = ""; upstream = ""; ahead = 0; behind = 0; staged = 0; modified = 0; untracked = 0; conflicts = 0;
        stash = 0; subject = ""; when = ""; ci = ""; ciName = "";
    }
    function gitAt(dir) {
        if (!dir) return clear();
        gitP.exec(["sh", "-c", [
            "cd \"$1\" 2>/dev/null || exit 1",
            "r=$(git rev-parse --show-toplevel 2>/dev/null) || exit 1",
            "cd \"$r\"",
            "echo \"root=$r\"",
            "git --no-optional-locks status --porcelain=v2 -b 2>/dev/null",
            "echo \"stash=$(git stash list 2>/dev/null | wc -l)\"",
            "echo \"log=$(git log -1 --format='%s|%cr' 2>/dev/null)\""
        ].join("\n"), "_", dir]);
    }
    Process {
        id: gitP
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim()) return root.clear();
                let s = 0, m = 0, u = 0, c = 0, ab = [0, 0], head = "", up = "", oid = "", root_ = "", stash = 0, log = "";
                for (const l of text.split("\n")) {
                    if (l.startsWith("root=")) root_ = l.slice(5);
                    else if (l.startsWith("# branch.head ")) head = l.slice(14);
                    else if (l.startsWith("# branch.oid ")) oid = l.slice(13, 20);
                    else if (l.startsWith("# branch.upstream ")) up = l.slice(18);
                    else if (l.startsWith("# branch.ab ")) { const p = l.slice(12).split(" "); ab = [parseInt(p[0]), -parseInt(p[1])]; }
                    else if (l.startsWith("1 ") || l.startsWith("2 ")) { if (l[2] !== ".") s++; if (l[3] !== ".") m++; }
                    else if (l.startsWith("u ")) c++;
                    else if (l.startsWith("? ")) u++;
                    else if (l.startsWith("stash=")) stash = parseInt(l.slice(6)) || 0;
                    else if (l.startsWith("log=")) log = l.slice(4);
                }
                const cut = log.lastIndexOf("|");
                const changed = root.repo !== root_ || root.branch !== head;
                root.repo = root_;
                root.branch = head === "(detached)" ? oid : head;
                root.upstream = up;
                root.ahead = ab[0]; root.behind = ab[1];
                root.staged = s; root.modified = m; root.untracked = u; root.conflicts = c;
                root.stash = stash;
                root.subject = cut < 0 ? log : log.slice(0, cut);
                root.when = cut < 0 ? "" : log.slice(cut + 1);
                if (changed) { root.ci = ""; if (root.active) root.ciCheck(); }
            }
        }
    }

    function ciCheck() {
        if (!repo || !branch || !ghOk) return;
        const k = repo + "@" + branch;
        if (Date.now() - (ciAt[k] ?? 0) < 90000) return;
        ciAt = Object.assign({}, ciAt, { [k]: Date.now() });
        ciP.exec(["sh", "-c", "cd \"$1\" && gh run list -L 1 -b \"$2\" --json status,conclusion,name 2>/dev/null", "_", repo, branch]);
    }
    property bool ghOk: false
    Process { running: true; command: ["sh", "-c", "command -v gh >/dev/null"]; onExited: code => root.ghOk = code === 0 }
    Process {
        id: ciP
        stdout: StdioCollector {
            onStreamFinished: {
                let r = null;
                try { r = JSON.parse(text)[0]; } catch (e) {}
                if (!r) { root.ci = ""; root.ciName = ""; return; }
                root.ciName = r.name ?? "";
                root.ci = r.status !== "completed" ? "run" : r.conclusion === "success" ? "ok" : r.conclusion === "failure" ? "fail" : "other";
            }
        }
    }

    // ---------------------------------------------------------------- acciones del repo activo
    function fetch() { fetchP.exec(["git", "-C", repo, "fetch", "--quiet"]); }
    Process { id: fetchP; onExited: root.probe() }
}

pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// desarrollo: repos git para el modo «dev» del lanzador y estado del repo activo para la pieza «git» de la barra.
//  · repos: find en ~ (profundidad 4), más recientes primero; se vuelve a buscar si pasó más de un minuto
//  · repo activo: vale cualquier ventana con foco; qué es se sabe por las categorías de su .desktop, no por una lista de apps
//      terminal   → cwd de los procesos de su pty más reciente
//      navegador  → nunca: el título de una página no es un proyecto
//      JetBrains  → el nombre del proyecto del título, que su recentProjects.xml asocia a la carpeta
//      el resto   → ruta en el título, nombre de un repo conocido en el título y, si el proceso solo tiene esa ventana
//                   (si no, no se sabe de cuál es), su terminal integrada, los archivos de sus argumentos y su cwd
//    Si la ventana no está en ningún repo, la pieza se oculta
//  · privacidad: tampoco se enseña un repo ajeno. Es del usuario (`ownRepo`) si firmó algún commit con su correo global
//    (o el noreply de su cuenta de gh), si un remoto es de su cuenta de GitHub o si es un repo local aún sin commits
//  · seguridad: git obedece el .git/config del repo, que puede traer comandos (un zip ajeno con su .git). Aquí git corre solo,
//    sin que nadie lo pida: toda llamada automática lleva `safeEnv`, y `git status` no se ejecuta si el repo define filtros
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
    property bool guarded: false    // el repo define filtros propios: se enseña la rama, pero los cambios no se cuentan
    // sin fsmonitor, sin comprobar firmas (gpg.program) y sin bajar objetos de un clon parcial (core.sshCommand, uploadpack)
    readonly property var safeEnv: ({
        GIT_CONFIG_COUNT: "2",
        GIT_CONFIG_KEY_0: "core.fsmonitor", GIT_CONFIG_VALUE_0: "false",
        GIT_CONFIG_KEY_1: "log.showSignature", GIT_CONFIG_VALUE_1: "false",
        GIT_NO_LAZY_FETCH: "1", GIT_OPTIONAL_LOCKS: "0", GIT_TERMINAL_PROMPT: "0"
    })

    // ci: "" sin dato · "ok" · "fail" · "run" · "other"
    property string ci: ""
    property string ciName: ""
    property var ciAt: ({})

    // las .desktop se cargan a destiempo: sin ellas no se distingue un navegador
    readonly property int apps: DesktopEntries.applications.values.length
    Timer { id: again; interval: 300; onTriggered: root.probe() }

    function probe() { if (!winP.running) winP.exec(["hyprctl", "-j", "activewindow"]); }
    onActiveChanged: if (active) { probe(); ciCheck(); }
    Timer { running: root.watch; interval: 5000; repeat: true; triggeredOnStart: true; onTriggered: root.probe() }

    Process {
        id: winP
        stdout: StdioCollector {
            onStreamFinished: {
                let w = null;
                try { w = JSON.parse(text); } catch (e) {}
                const cls = String(w?.class ?? ""), title = String(w?.title ?? ""), pid = w?.pid ?? 0;
                if (!(pid > 0)) return root.clear();
                if (/^jetbrains-/i.test(cls)) {
                    root.ideTitle = title;
                    // configuración más reciente primero: puede haber varias versiones del IDE (y sus -backup)
                    return ideP.exec(["sh", "-c", "ls -t \"$HOME\"/.config/Google/*/options/recentProjects.xml \"$HOME\"/.config/JetBrains/*/options/recent*.xml 2>/dev/null | while IFS= read -r f; do cat \"$f\"; done"]);
                }
                if (!root.apps) { again.restart(); return root.clear(); }
                const cats = Array.from(DesktopEntries.heuristicLookup(cls)?.categories ?? []);
                if (cats.includes("WebBrowser")) return root.clear();
                const term = cats.includes("TerminalEmulator") || /kitty|alacritty|foot|wezterm|ghostty|konsole|terminal|xterm|terminator|tilix|^st$/i.test(cls);
                // el título de una terminal no cuenta: puede ser el de un comando («yay») o una ruta de otra máquina (ssh)
                const hit = term ? "" : root.titleRepo(title);
                cwdP.exec(["bash", "-c", root.findRepo, "_", String(pid), term ? "1" : "", hit, ...(term ? [] : root.titlePaths(title))]);
            }
        }
    }
    Process { id: cwdP; environment: root.safeEnv; stdout: StdioCollector { onStreamFinished: root.gitAt(text.trim()) } }

    // rutas (/… o ~/…) que pueda haber en el título, de la más larga a la más corta: pueden llevar espacios y texto detrás
    function titlePaths(title) {
        const out = [];
        const re = /(^|[\s(\[«"'])(?=~?\/[^\s\/])/g;
        for (let m; (m = re.exec(title));) {
            let p = title.slice(m.index + m[1].length).replace(/^~/, home);
            for (; p; p = /\s/.test(p) ? p.replace(/\s+\S*$/, "") : "") {
                out.push(p);
                const bare = p.replace(/[)\]»"',:;]+$/, "");
                if (bare !== p) out.push(bare);
            }
            if (!m[0]) re.lastIndex++;
        }
        return out;
    }
    // «archivo - carpeta - Code», «carpeta — archivo», «carpeta - Thunar»…: un trozo del título es un repo conocido
    function titleRepo(title) {
        const parts = title.split(/\s+[-–—|•·]\s+/).map(x => x.trim());
        const hit = repos.find(r => parts.includes(r.name));
        if (!hit && Date.now() - scanAt > 300000) scan(true);
        return hit ? hit.path : "";
    }
    // $1 pid · $2 es terminal · $3 repo por el nombre · $4… rutas del título → escribe la carpeta del repo, o nada
    readonly property string findRepo: `
        pid=$1 term=$2 named=$3; shift 3
        top() { local d=$1; [ -d "$d" ] || d=$(dirname -- "$d"); git -C "$d" rev-parse --show-toplevel 2>/dev/null; }
        for p in "$@"; do [ -e "$p" ] && { top "$p"; exit; }; done
        [ "$named" ] && { echo "$named"; exit; }
        [ "$term" ] || [ "$(hyprctl -j clients | grep -cE '"pid": *'"$pid,")" -le 1 ] || exit
        # procesos del árbol en la pty más reciente que no sea la de la propia ventana (lanzada desde otra terminal)
        # ni una anidada en otra (trabajos en segundo plano con pty propia); kitten es un auxiliar de kitty
        for p in $(ps -eo pid=,ppid=,tty=,comm= | awk -v r="$pid" '
            { par[$1] = $2; tty[$1] = $3; com[$1] = $4; id[NR] = $1 }
            END {
                for (i = NR; i > 0; i--) {
                    p = id[i]; if (p == r || tty[p] == "?" || tty[p] == tty[r] || com[p] == "kitten") continue
                    for (q = p; q in par && q != r && q > 1; q = par[q])
                        if (tty[q] != "?" && tty[q] != tty[r] && tty[q] != tty[p]) break
                    if (q != r) continue
                    if (t == "") t = tty[p]
                    if (tty[p] == t) print p
                }
            }'); do
            d=$(readlink "/proc/$p/cwd") && top "$d" && exit
        done
        [ "$term" ] && exit
        cwd=$(readlink "/proc/$pid/cwd") || exit
        cd "$cwd" 2>/dev/null
        seen=
        while IFS= read -r -d "" a; do
            case $a in
                -*|"") continue ;;
                file://*) a=\${a#file://}; printf -v a %b "\${a//%/\\\\x}" ;;
            esac
            [ -e "$a" ] || continue
            top "$a" && exit
            case $(realpath -- "$a") in "$HOME"/*) seen=1 ;; esac
        done < <(tail -z -n +2 "/proc/$pid/cmdline")
        # se abrió con un archivo suyo que no es de ningún repo: desde dónde se lanzó da igual
        [ "$seen" ] || top "$cwd"
    `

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
        stash = 0; guarded = false; subject = ""; when = ""; ci = ""; ciName = "";
    }
    // se ejecuta ya en la raíz del repo; falla si el repo no es del usuario. La identidad sale solo de la
    // configuración global y de la sesión de gh (se pregunta cada vez: la cuenta puede cambiar):
    // el .git/config de un repo ajeno no puede decidir quién es el usuario
    readonly property string ownRepo: `
        own_repo() {
            login=$(gh config get -h github.com user 2>/dev/null)
            email=$(git config --global --includes user.email)
            if [ "$login" ]; then
                git config --local --get-regexp '^remote\\..*\\.url$' 2>/dev/null | cut -d' ' -f2- |
                    grep -qiE "^((https?|ssh)://)?([^/@]*@)?github\\.com(:[0-9]+)?[:/]+$login/" && return 0
            fi
            [ -z "$(git remote)" ] && [ -z "$(git rev-list -n1 --all)" ] && return 0
            set --
            [ "$email" ] && set -- "--author=<$email>"
            [ "$login" ] && set -- "$@" "--author=+$login@users.noreply.github.com>" "--author=<$login@users.noreply.github.com>"
            [ $# -gt 0 ] || return 1
            # sin coincidencias se recorre toda la historia: el resultado se guarda hasta que cambien las ramas o la identidad
            head=$(git rev-parse -q --verify HEAD) && set -- "$@" HEAD
            dir=$XDG_RUNTIME_DIR/glyph-git-own
            key=$dir/$({ echo "$PWD $head $email $login"; git for-each-ref --format='%(objectname)' refs/heads refs/remotes; } | cksum | tr ' ' -)
            [ "$XDG_RUNTIME_DIR" ] && [ -f "$key" ] && { [ "$(cat "$key")" = 1 ]; return; }
            found=0
            # sin --all: un stash hecho en un clon ajeno no lo convierte en propio
            [ "$(git log --no-mailmap -1 --format=%H -F -i "$@" --branches --remotes -- 2>/dev/null)" ] && found=1
            [ "$XDG_RUNTIME_DIR" ] && mkdir -p "$dir" && echo $found > "$key"
            [ $found = 1 ]
        }
    `

    property string checking: ""    // carpeta que está mirando gitP: repetir la llamada reiniciaría un recorrido largo
    function gitAt(dir) {
        if (!dir) return clear();
        if (gitP.running && dir === checking) return;
        checking = dir;
        gitP.exec(["sh", "-c", [
            ownRepo,
            "cd \"$1\" 2>/dev/null || exit 1",
            "r=$(git rev-parse --show-toplevel 2>/dev/null) || exit 1",
            "cd \"$r\"",
            "own_repo || exit 0",
            "echo \"root=$r\"",
            // los filtros (clean/process) del propio repo no se pueden anular de golpe, y status los ejecuta; los globales son del usuario
            "if git config --show-scope --name-only --get-regexp '^filter\\..*\\.(clean|process)$' 2>/dev/null | grep -qE '^(local|worktree)'; then",
            "  echo guarded=1",
            "  echo \"# branch.oid $(git rev-parse -q --verify HEAD)\"",
            "  echo \"# branch.head $(git symbolic-ref -q --short HEAD || echo '(detached)')\"",
            "  u=$(git rev-parse --abbrev-ref '@{u}' 2>/dev/null) && echo \"# branch.upstream $u\" &&",
            "    git rev-list --left-right --count 'HEAD...@{u}' 2>/dev/null | { read -r a b; echo \"# branch.ab +$a -$b\"; }",
            // dentro de un submódulo manda su propia configuración: no se entra
            "else git status --porcelain=v2 -b --ignore-submodules=dirty 2>/dev/null; fi",
            "echo \"stash=$(git stash list 2>/dev/null | wc -l)\"",
            "echo \"log=$(git log -1 --format='%s|%cr' 2>/dev/null)\""
        ].join("\n"), "_", dir]);
    }
    Process {
        id: gitP
        environment: root.safeEnv
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text.trim()) return root.clear();
                let s = 0, m = 0, u = 0, c = 0, ab = [0, 0], head = "", up = "", oid = "", root_ = "", stash = 0, log = "", guard = false;
                for (const l of text.split("\n")) {
                    if (l.startsWith("root=")) root_ = l.slice(5);
                    else if (l === "guarded=1") guard = true;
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
                root.guarded = guard;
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
        environment: root.safeEnv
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

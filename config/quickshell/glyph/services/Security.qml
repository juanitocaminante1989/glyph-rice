pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// estado de seguridad del sistema y vigilancia de red para la pieza «sec» de la barra (bar/Bar.qml). Todo sin root:
//  · checks estáticos (firewall, LSM, fail2ban, cifrado de disco) cada 5 min mientras la pieza está en la barra
//  · puertos en escucha y conexiones establecidas por proceso (ss) cada 15 s; un puerto TCP nuevo expuesto a la red
//    avisa con notify-send y deja la pieza en rojo hasta abrir la tarjeta
//  · actualizaciones (checkupdates) y paquetes con CVE (arch-audit, si está) cada 30 min, y al abrir la tarjeta
// watch — la pieza está en la barra; active — la tarjeta está abierta (refresca al momento)
Singleton {
    id: root

    property bool watch: false
    property bool active: false

    // ---- checks estáticos ----
    property string fw: ""          // "" aún no se sabe · "none" · unidad activa: ufw, nftables, firewalld, iptables
    property string lsm: ""
    property string f2b: "na"       // "on" | "off" | "na" (no instalado)
    property bool crypt: false
    property bool checked: false
    readonly property bool apparmor: lsm.includes("apparmor") || lsm.includes("selinux")

    // ---- actualizaciones ----
    property int upd: -1            // -1 desconocido / sin checkupdates
    property int vuln: -1           // -1 sin arch-audit
    property bool updBusy: false

    // ---- red ----
    property var listen: []         // [{ proto, port, addr, proc, exposed }] expuestos primero
    property var conns: []          // [{ proc, n }] conexiones establecidas no locales, por proceso
    property var known: null        // claves de puertos TCP expuestos ya vistos (null — primera lectura, sin aviso)
    property bool alert: false      // apareció un puerto expuesto nuevo y nadie lo ha visto aún
    property string alertWhat: ""
    readonly property int exposedCount: listen.filter(l => l.exposed).length

    readonly property bool warn: (checked && fw === "none") || alert

    // «scanning»: mientras corre algún ss/check y al menos 0,8 s, para que el botón se vea reaccionar
    property bool scanHold: false
    property real scanAt: 0
    readonly property bool scanning: scanHold || ssL.running || ssE.running || chk.running
    Timer { id: holdT; interval: 800; onTriggered: root.scanHold = false }
    function refresh() { scanHold = true; holdT.restart(); scan(); statics(); if (Date.now() - updAt > 60000) updates(); }
    onActiveChanged: if (active) { alert = false; refresh(); }
    onWatchChanged: if (watch) refresh()

    // ---------------------------------------------------------------- estáticos
    function statics() { chk.exec(["sh", "-c", [
        "fw=none; for u in ufw nftables firewalld iptables; do systemctl is-active -q $u 2>/dev/null && { fw=$u; break; }; done",
        "echo fw=$fw",
        "echo lsm=$(cat /sys/kernel/security/lsm 2>/dev/null)",
        "f=na; if systemctl cat fail2ban >/dev/null 2>&1; then if systemctl is-active -q fail2ban; then f=on; else f=off; fi; fi",
        "echo f2b=$f",
        "if lsblk -nro TYPE 2>/dev/null | grep -qx crypt; then echo crypt=yes; else echo crypt=no; fi"
    ].join("\n")]); }
    Process {
        id: chk
        stdout: StdioCollector {
            onStreamFinished: {
                for (const l of text.split("\n")) {
                    const i = l.indexOf("=");
                    if (i < 0) continue;
                    const k = l.slice(0, i), v = l.slice(i + 1).trim();
                    if (k === "fw") root.fw = v;
                    else if (k === "lsm") root.lsm = v;
                    else if (k === "f2b") root.f2b = v;
                    else if (k === "crypt") root.crypt = v === "yes";
                }
                root.checked = true;
            }
        }
    }
    Timer { running: root.watch; interval: 300000; repeat: true; onTriggered: root.statics() }

    // ---------------------------------------------------------------- actualizaciones
    property real updAt: 0
    function updates() {
        if (updBusy) return;
        updAt = Date.now();
        updBusy = true;
        upP.exec(["sh", "-c", [
            "if command -v checkupdates >/dev/null; then echo upd=$(checkupdates 2>/dev/null | wc -l); fi",
            "if command -v arch-audit >/dev/null; then echo vuln=$(arch-audit 2>/dev/null | wc -l); fi"
        ].join("\n")]);
    }
    Process {
        id: upP
        stdout: StdioCollector {
            onStreamFinished: {
                for (const l of text.split("\n")) {
                    if (l.startsWith("upd=")) root.upd = parseInt(l.slice(4));
                    else if (l.startsWith("vuln=")) root.vuln = parseInt(l.slice(5));
                }
                root.updBusy = false;
            }
        }
        onExited: root.updBusy = false
    }
    Timer { running: root.watch; interval: 1800000; repeat: true; triggeredOnStart: true; onTriggered: root.updates() }

    // ---------------------------------------------------------------- puertos y conexiones
    function scan() { scanAt = Date.now(); ssL.exec(["ss", "-H", "-tulnp"]); ssE.exec(["ss", "-H", "-tnp", "state", "established"]); }
    Timer { running: root.watch; interval: 15000; repeat: true; triggeredOnStart: true; onTriggered: root.scan() }

    function local(a) { return /^(127\.|\[::1\]|::1|.*%lo$)/.test(a); }
    function proc(s) { const m = /\("([^"]+)"/.exec(s ?? ""); return m ? m[1] : "—"; }

    Process {
        id: ssL
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = {}, out = [];
                for (const line of text.split("\n")) {
                    const f = line.trim().split(/\s+/);
                    if (f.length < 5) continue;
                    const proto = f[0], loc = f[4], at = loc.lastIndexOf(":");
                    if (at < 0) continue;
                    const addr = loc.slice(0, at), port = loc.slice(at + 1);
                    const pr = root.proc(f[6]);
                    const key = `${proto}:${port}:${pr}`;
                    const exposed = !root.local(loc.slice(0, at));
                    // la misma escucha en v4 y v6 es una sola fila; si alguna es pública, la fila lo es
                    if (seen[key] !== undefined) { if (exposed) out[seen[key]].exposed = true; continue; }
                    seen[key] = out.length;
                    out.push({ proto, port: parseInt(port), addr, proc: pr, exposed, key });
                }
                out.sort((a, b) => (b.exposed - a.exposed) || a.port - b.port);
                const tcp = out.filter(l => l.exposed && l.proto === "tcp");
                if (root.known !== null) {
                    const fresh = tcp.filter(l => !root.known.includes(l.key));
                    if (fresh.length) {
                        root.alertWhat = fresh.map(l => `${l.proc} :${l.port}`).join(", ");
                        if (!root.active) root.alert = true;
                        Quickshell.execDetached(["notify-send", "-a", "security", "New listening port", root.alertWhat + " is open to the network"]);
                    }
                }
                root.known = tcp.map(l => l.key);
                root.listen = out;
            }
        }
    }
    Process {
        id: ssE
        stdout: StdioCollector {
            onStreamFinished: {
                const n = {};
                for (const line of text.split("\n")) {
                    const f = line.trim().split(/\s+/);
                    if (f.length < 4) continue;
                    const peer = f[3];
                    if (root.local(peer.slice(0, peer.lastIndexOf(":")))) continue;
                    const p = root.proc(f[4]);
                    n[p] = (n[p] ?? 0) + 1;
                }
                root.conns = Object.keys(n).map(p => ({ proc: p, n: n[p] })).sort((a, b) => b.n - a.n);
            }
        }
    }
}

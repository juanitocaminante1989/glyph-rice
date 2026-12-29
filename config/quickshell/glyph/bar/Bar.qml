import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs
import qs.components
import qs.services
import qs.settings

// бар: пилюля у левого края или сверху — Theme.state.barAt. Первым знак (кольцо из 16 точек) — лаунчер, центр краснеет,
// пока запись или микрофон. Воркспейсы точками, заголовок окна, часы Doto по центру, трей последним — клик открывает быстрые настройки.
// Сбоку всё столбиком, сверху — строкой. Что в трее и в каком порядке, есть ли заголовок — Theme.state (настройки, раздел BAR)
PanelWindow {
    id: root

    signal markClicked
    signal trayClicked
    signal powerClicked
    signal clockClicked

    readonly property bool vert: Theme.state.barAt !== "top" // всё, кроме top (и неизвестное), — слева
    anchors { left: true; right: !vert; top: true; bottom: vert }
    implicitWidth: Math.ceil(78 * Theme.s)  // сбоку
    implicitHeight: Math.ceil(78 * Theme.s) // сверху
    color: "transparent"
    WlrLayershell.namespace: "glyph-bar"

    readonly property int active: Hyprland.focusedWorkspace?.id ?? 0
    // шесть точек, больше — если занят или открыт дальний
    readonly property int count: Math.min(10, Math.max(6, active, ...Hyprland.workspaces.values.filter(w => w.toplevels.values.length).map(w => w.id)))
    readonly property var top: ToplevelManager.activeToplevel
    readonly property var bat: UPower.displayDevice
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null

    // hyprland 0.56 с lua: dispatch принимает lua-выражение
    function go(ws) { Hyprland.dispatch(`hl.dsp.focus({ workspace = "${ws}" })`); }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property real screenW: (root.screen?.width ?? 1920) / Theme.s
    readonly property real screenH: (root.screen?.height ?? 1080) / Theme.s

    // локальные оверрайды трея поверх риса (как hypr/user.lua): ~/.local/state/rice/glyph/bar/parts.json → { "имя": "Файл.qml" }
    property var userParts: ({})
    function parseUserParts(raw) {
        try {
            const p = JSON.parse(raw || "{}");
            userParts = p && typeof p === "object" && !Array.isArray(p) ? p : {};
        } catch (e) { userParts = {}; }
    }
    FileView {
        id: userPartsFile
        path: Theme.riceState + "/glyph/bar/parts.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onLoaded: root.parseUserParts(text())
        onFileChanged: reload()
        onLoadFailed: root.userParts = ({})
        Component.onCompleted: { waitForJob(); root.parseUserParts(text()); }
    }
    GlassWall {
        id: barGlass
        active: Theme.isGlass("bar") && root.visible
        screenName: root.screen?.name ?? ""
        screenW: root.screenW
        screenH: root.screenH
    }

    Stage {
        Rectangle {
            id: pill
            x: 14 // от краёв экрана
            y: 14
            width: root.vert ? 64 : parent.width - 28
            height: root.vert ? parent.height - 28 : 64
            radius: Theme.corner(32)
            color: barGlass.ready ? "transparent" : Theme.surf("bar", false)
            border { width: barGlass.ready ? 0 : 1; color: Theme.rim("bar") }
            Glass { wall: barGlass; part: "bar"; rad: pill.radius; rx: pill.x; ry: pill.y; sw: root.screenW; sh: root.screenH }

            Notch { onNotch: d => root.go(d > 0 ? "-1" : "+1") }

            // знак: кольцо из точек, центр — красный, пока что-то пишет
            Item {
                id: mark
                x: root.vert ? (parent.width - width) / 2 : 18
                y: root.vert ? 18 : (parent.height - height) / 2
                width: 34
                height: 34
                Ring { anchors.fill: parent; n: 16; dot: 3; animate: false }
                Rectangle {
                    anchors.centerIn: parent
                    width: 9
                    height: 9
                    radius: 4.5
                    color: !Sys.live ? Theme.fg : Qt.colorEqual(Theme.accent, Theme.fg) ? Theme.red : Theme.accent // monochrome: акцент = fg
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.markClicked() }
            }

            // воркспейсы: текущий вытягивается в белую пилюлю, занятые серые, пустые — линия
            Pile {
                id: ws
                x: root.vert ? (parent.width - width) / 2 : mark.x + mark.width + 24
                y: root.vert ? mark.y + mark.height + 24 : (parent.height - height) / 2
                spacing: 8

                Repeater {
                    model: 10

                    Rectangle {
                        required property int index
                        readonly property int n: index + 1
                        visible: index < root.count
                        readonly property bool occ: visible && (Hyprland.workspaces.values.find(w => w.id === n)?.toplevels.values.length ?? 0) > 0
                        readonly property bool on: root.active === n
                        property real len: on ? 28 : 8
                        width: root.vert ? 8 : len
                        height: root.vert ? len : 8
                        radius: 4
                        color: on ? Theme.fg : occ ? Theme.grey : Theme.s3
                        Behavior on len { enabled: visible && Rules.moving; NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
                        Behavior on color { enabled: visible && Rules.moving; ColorAnimation { duration: Theme.t } }
                        MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.go(parent.n) }
                    }
                }
            }

            // заголовок окна: от воркспейсов до часов, сбоку — повёрнутый
            Item {
                id: title
                x: root.vert ? (parent.width - width) / 2 : ws.x + ws.width + 24
                y: root.vert ? ws.y + ws.height + 24 : (parent.height - height) / 2
                width: root.vert ? 20 : Math.max(0, clk.x - 24 - x)
                height: root.vert ? Math.max(0, clk.y - 24 - y) : 20
                clip: true
                visible: Theme.state.barTitle
                Lb {
                    x: (parent.width - width) / 2
                    y: (parent.height - height) / 2
                    width: root.vert ? parent.height : parent.width
                    rotation: root.vert ? 90 : 0
                    elide: Text.ElideRight
                    visible: (Hyprland.focusedWorkspace?.toplevels.values.length ?? 0) > 0
                    text: root.top ? `${root.top.appId.split(".").pop()} · ${root.top.title}` : ""
                    px: 11
                }
            }

            // часы: сбоку столбиком 14 над 32 и день, сверху строкой. Клик — календарь и фокус-таймер (cal/Cal)
            Pile {
                id: clk
                readonly property string period: clock.date.getHours() < 12 ? "AM" : "PM"
                anchors.centerIn: parent
                TapHandler { onTapped: root.clockClicked() }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                Item {
                    visible: root.vert && !Theme.state.clock24
                    width: 34
                    height: 24
                    Rectangle {
                        width: parent.width
                        height: 16
                        radius: Theme.corner(height / 2)
                        color: Theme.tile("bar")
                        Lb { anchors.centerIn: parent; text: clk.period; color: Theme.fg; px: 10 }
                    }
                }
                Num {
                    text: root.vert ? Theme.hh(clock.date).padStart(2, "0") : Theme.hh(clock.date)
                    font.pixelSize: 30
                }
                Num { visible: !root.vert; text: ":"; font.pixelSize: 30 }
                Num { text: Qt.formatTime(clock.date, "mm"); font.pixelSize: 30 }
                Lb {
                    visible: !root.vert && !Theme.state.clock24
                    leftPadding: 8
                    text: clk.period
                    color: Theme.fg
                    px: 10
                }
                Lb {
                    topPadding: root.vert ? 8 : 0
                    leftPadding: root.vert ? 0 : 12
                    text: Qt.locale("en_US").toString(clock.date, "ddd d")
                    px: 10
                }
            }

            // трей — Theme.state.bar по порядку (настройки, раздел BAR). Раскладка, сеть, bluetooth, звук (колесо — громкость),
            // уведомления, батарея, бегущий кот: клик открывает быстрые настройки. Режим питания и питание — свои клики
            Pile {
                x: root.vert ? (parent.width - width) / 2 : parent.width - width - 22
                y: root.vert ? parent.height - height - 22 : (parent.height - height) / 2
                spacing: 20

                Repeater {
                    model: root.barParts
                    Loader {
                        id: part
                        required property string modelData
                        readonly property bool quick: !["mode", "power", "steam", "discord", "claude", "privacy", "vpn", "clean", "sys", "apps", "sec", "git"].includes(modelData) && !modelData.startsWith("app:")
                        readonly property string userFile: {
                            const raw = typeof root.userParts[modelData] === "string" ? root.userParts[modelData].trim() : "";
                            return /^[^/\\\0]+\.qml$/.test(raw) && !raw.includes("..") ? raw : "";
                        }
                        property bool userFailed: false
                        readonly property bool shown: (!!userFile && !userFailed || modelData.startsWith("app:") || !!root.parts[modelData]) && (modelData !== "battery" || root.bat.isLaptopBattery) && (modelData !== "privacy" || root.watched)
                        function load() {
                            userFailed = false;
                            if (userFile) {
                                sourceComponent = null;
                                source = Theme.url(`${Theme.riceState}/glyph/bar/${userFile}`);
                            } else {
                                source = "";
                                sourceComponent = modelData.startsWith("app:") ? appC : (root.parts[modelData] ?? null);
                            }
                        }
                        active: shown
                        visible: shown && status === Loader.Ready && (part.item?.installed ?? true)
                        Component.onCompleted: load()
                        onUserFileChanged: load()
                        onLoaded: if (item && item.appKey !== undefined) item.appKey = modelData.slice(4)
                        onStatusChanged: {
                            if (status === Loader.Error && String(source) !== "") {
                                userFailed = true;
                                source = "";
                                sourceComponent = modelData.startsWith("app:") ? appC : (root.parts[modelData] ?? null);
                            }
                        }
                        TapHandler { enabled: part.quick; onTapped: root.trayClicked() }
                        HoverHandler { enabled: part.quick; cursorShape: Qt.PointingHandCursor }
                    }
                }
            }
        }
    }
    // piezas del tray tras abrir los grupos de Theme.state.barSplit en sus miembros
    readonly property var barParts: [].concat(...Array.from(Theme.state.bar).map(k => !Array.from(Theme.state.barSplit ?? []).includes(k) ? [k] : k === "apps" ? Array.from(Theme.state.barApps ?? []).map(a => "app:" + a) : (Theme.barMembers[k] ?? [k])))
    readonly property var parts: ({ layout: layoutC, wifi: wifiC, bluetooth: btC, sound: soundC, notes: notesC, battery: batC, mode: modeC, power: powerC, cat: catC, claude: claudeC, steam: steamC, discord: discordC, privacy: privacyC, temp: tempC, net: netC, disk: diskC, vpn: vpnC, clean: cleanC, sys: sysC, apps: appsC, conn: connC, sec: secC, git: gitC })
    // privacy: a red pill while something listens, films or captures the screen (services/Privacy; glyph's own recording
    // too). Icons only; hovered on a top bar it opens up to say which apps
    readonly property var watchers: [["\u{F036C}", Privacy.mic], ["\u{F0100}", Privacy.camera],
                                     ["\u{F1483}", Privacy.screen], ["\u{F044B}", Sys.rec ? ["recording"] : []]].filter(w => w[1].length)
    readonly property bool watched: watchers.length > 0
    Component {
        id: privacyC
        Rectangle {
            id: pv
            readonly property bool open: hov.hovered && !root.vert
            readonly property string who: [...new Set([].concat(...Array.from(root.watchers, w => Array.from(w[1]))))].join(" · ")
            width: root.vert ? 26 : icons.width + 16 + (open ? apps.implicitWidth + 8 : 0)
            height: root.vert ? icons.height + 16 : 26
            radius: 13
            color: Theme.red
            clip: true
            Behavior on width { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
            Pile {
                id: icons
                x: root.vert ? (parent.width - width) / 2 : 8
                y: root.vert ? 8 : (parent.height - height) / 2
                spacing: 4
                Repeater {
                    model: root.watchers
                    Icon { required property var modelData; text: modelData[0]; color: "white"; font.pixelSize: 15 }
                }
            }
            Lb {
                id: apps
                x: icons.x + icons.width + 8
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.vert
                opacity: pv.open ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.t } }
                text: pv.who
                color: "white"
                px: 10
            }
            HoverHandler { id: hov }
        }
    }
    Component { id: layoutC; Lb { text: Sys.layout; px: 10 } }
    // steam и discord: видны ли окна, клик — показать или запустить (bar/App.qml)
    Component { id: steamC; App { match: /^steam$/; ids: ["steam", "com.valvesoftware.Steam"]; quitCommand: ["sh", "-c", "pgrep -x steam >/dev/null && exec steam -shutdown"]; command: ["steam"]; glyph: "\u{F04D3}" } }
    Component { id: discordC; App { match: /^(discord|vesktop|equibop|legcord|armcord)$/i; ids: ["discord", "com.discordapp.Discord", "vesktop", "dev.vencord.Vesktop", "equibop", "io.github.equicord.equibop", "legcord", "app.legcord.Legcord", "armcord"]; procs: ["Discord", "discord", "vesktop", "equibop", "legcord", "armcord"]; command: ["discord"]; glyph: "\u{F066F}" } }
    // кот RunCat: 5-кадровая PNG-лента + sprite.frag (одна загрузка 91 KB текстуры, без декода QMovie/мипмапов и без MultiEffect в светлой теме)
    Component {
        id: catC
        Item {
            id: catBox
            width: 44
            height: 26
            property int frame: 0
            Timer {
                running: root.visible && Rules.moving
                interval: Math.max(50, Math.round(250 / (1 + 4 * SysStats.cpu)))
                repeat: true
                onTriggered: catBox.frame = (catBox.frame + 1) % 5
            }
            Image { id: catTex; anchors.fill: parent; opacity: 0; smooth: true; cache: true; source: "runcat.png" }
            ShaderEffect {
                anchors.fill: parent
                readonly property var source: catTex
                readonly property color tint: Theme.light ? Theme.fg : Theme.fade(Theme.fg, 0.78)
                readonly property real frame: catBox.frame
                readonly property real frames: 5
                fragmentShader: Qt.resolvedUrl("../components/shaders/sprite.frag.qsb")
            }
        }
    }
    Binding { target: SysStats; property: "cat"; value: Rules.moving && Theme.state.bar.includes("cat") && Quickshell.screens.some(s => Theme.scr(s.name, "bar")) }
    Binding { target: SysStats; property: "bar"; value: ["temp", "net", "disk", "clean", "sys"].some(k => root.barParts.includes(k)) }

    // ---- módulos de sistema, mismo estilo que claude: glifo + cifras Space Mono. Rojo cuando algo se calienta o se llena ----
    // sys: grupo compacto (temperatura + aviso) que reúne temp, red, disco, vpn y limpieza en una tarjeta al pasar el ratón
    property bool sysBarHot: false
    property point sysAt
    readonly property real diskUsed: SysStats.disks[0]?.used ?? 0
    readonly property bool sysWarn: Math.max(SysStats.cpuTemp, SysStats.gpuTemp) >= 85 || diskUsed >= 0.85
    property bool vpnInstalled: false
    Process {
        running: true
        command: ["sh", "-c", "command -v clash-verge >/dev/null 2>&1"]
        onExited: code => root.vpnInstalled = code === 0
    }
    Component {
        id: sysC
        Pile {
            id: sg
            spacing: root.vert ? 4 : 8
            Icon { text: "\u{F061A}"; color: root.sysWarn ? Theme.red : Theme.fg; font.pixelSize: 17 }
            Lb { text: Math.round(SysStats.cpuTemp) + "°"; color: root.sysWarn ? Theme.red : Theme.fg; px: 10 }
            HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: { root.sysBarHot = hovered; root.sysAt = sg.mapToItem(pill, sg.width, sg.height); } Component.onDestruction: root.sysBarHot = false }
        }
    }
    // sec: escudo + nº de puertos expuestos a la red (services/Security). Rojo sin firewall o con un puerto nuevo sin revisar.
    // Tarjeta: estado del sistema, puertos en escucha y conexiones por proceso
    property bool secBarHot: false
    property point secAt
    Binding { target: Security; property: "watch"; value: root.barParts.includes("sec") }
    Binding { target: Security; property: "active"; value: secPop.opened }
    Component {
        id: secC
        Pile {
            id: sc
            spacing: root.vert ? 4 : 8
            Icon { text: "\u{F0498}"; color: Security.warn ? Theme.red : Theme.fg; font.pixelSize: 17 }
            Lb { text: String(Security.exposedCount); color: Security.warn ? Theme.red : Theme.grey; px: 10 }
            HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: { root.secBarHot = hovered; root.secAt = sc.mapToItem(pill, sc.width, sc.height); } Component.onDestruction: root.secBarHot = false }
        }
    }
    // git: rama y cambios del repo de la ventana con foco, solo si es del usuario (services/Dev). Gris limpio, blanco con cambios, oculto sin repo
    property bool gitBarHot: false
    property point gitAt
    Binding { target: Dev; property: "watch"; value: root.barParts.includes("git") }
    Binding { target: Dev; property: "active"; value: gitPop.opened }
    Component {
        id: gitC
        Pile {
            id: gt
            spacing: root.vert ? 4 : 8
            readonly property bool installed: Dev.repo !== ""   // sin repo en la ventana con foco, la pieza no se ve
            readonly property color ink: !Dev.repo ? Theme.mute : Dev.conflicts ? Theme.red : Dev.dirty ? Theme.fg : Theme.grey
            Icon { text: "\u{F062C}"; color: gt.ink; font.pixelSize: 17 }
            Lb { visible: !root.vert && Dev.repo !== ""; width: Math.min(implicitWidth, 96); elide: Text.ElideRight; text: Dev.branch; color: gt.ink; px: 10 }
            Lb { visible: Dev.dirty; text: String(Dev.changes); color: gt.ink; px: 10 }
            HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: { root.gitBarHot = hovered; root.gitAt = gt.mapToItem(pill, gt.width, gt.height); } Component.onDestruction: root.gitBarHot = false }
        }
    }
    // apps: un icono para steam y discord (visible si hay alguno instalado); tarjeta con una fila por programa
    property bool appsBarHot: false
    property point appsAt
    Component {
        id: appsC
        Icon {
            id: ap
            readonly property bool installed: root.appList.length > 0
            text: "\u{F003B}"
            color: root.appList.some(a => a.shown) ? Theme.fg : root.appList.some(a => a.alive) ? Theme.grey : Theme.mute
            HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: { root.appsBarHot = hovered; root.appsAt = ap.mapToItem(pill, ap.width, ap.height); } Component.onDestruction: root.appsBarHot = false }
        }
    }
    // app suelta (grupo apps en split): icono de la app; más tenue si está cerrada, clic — mostrar/abrir
    Component {
        id: appC
        Item {
            id: ax
            property string appKey: ""
            readonly property var st: root.appByKey(appKey)
            readonly property bool installed: !!st?.installed
            width: 22
            height: 22
            opacity: st?.shown ? 1 : st?.alive ? 0.6 : 0.35
            Icon { visible: !!ax.st?.glyph; anchors.centerIn: parent; text: ax.st?.glyph ?? ""; font.pixelSize: 19 }
            Image {
                visible: !ax.st?.glyph && status === Image.Ready
                anchors.centerIn: parent
                width: 20; height: 20; sourceSize: Qt.size(20, 20)
                source: ax.st?.icon ? Quickshell.iconPath(ax.st.icon, true) : ""
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: ax.st?.open() }
        }
    }
    // conn: wifi y bluetooth juntos y pegados; clic — ajustes rápidos
    property bool connBarHot: false
    property point connAt
    Component {
        id: connC
        Pile {
            id: cn
            spacing: root.vert ? 6 : 10
            Loader { sourceComponent: wifiC }
            Loader { sourceComponent: btC }
            HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: { root.connBarHot = hovered; root.connAt = cn.mapToItem(pill, cn.width, cn.height); } Component.onDestruction: root.connBarHot = false }
        }
    }
    // temp: CPU (y GPU, si hay). Rojo desde 85 °C
    Component {
        id: tempC
        Pile {
            id: tp
            spacing: root.vert ? 4 : 8
            readonly property bool hot: Math.max(SysStats.cpuTemp, SysStats.gpuTemp) >= 85
            Icon { text: "\u{F050F}"; color: tp.hot ? Theme.red : Theme.fg; font.pixelSize: 17 }
            Lb { text: Math.round(SysStats.cpuTemp) + "°"; color: tp.hot ? Theme.red : Theme.fg; px: 10 }
            Lb { visible: SysStats.gpuType !== "" && !root.vert; text: "·"; px: 10 }
            Lb { visible: SysStats.gpuType !== ""; text: Math.round(SysStats.gpuTemp) + "°"; color: tp.hot ? Theme.red : Theme.fg; px: 10 }
        }
    }
    // net: bajada y subida por segundo (interfaz de la ruta por defecto)
    Component {
        id: netC
        Pile {
            spacing: root.vert ? 2 : 6
            Icon { text: "\u{F0045}"; font.pixelSize: 13; color: SysStats.rx > 1024 ? Theme.fg : Theme.grey }
            Lb { text: SysStats.short(SysStats.rx); color: SysStats.rx > 1024 ? Theme.fg : Theme.grey; px: 10 }
            Icon { text: "\u{F005D}"; font.pixelSize: 13; color: SysStats.tx > 1024 ? Theme.fg : Theme.grey }
            Lb { text: SysStats.short(SysStats.tx); color: SysStats.tx > 1024 ? Theme.fg : Theme.grey; px: 10 }
        }
    }
    // disk: uso de /. Rojo desde 85 % (el mismo umbral que el aviso disk-alert)
    Component {
        id: diskC
        Pile {
            id: dk
            spacing: root.vert ? 4 : 8
            readonly property real used: SysStats.disks[0]?.used ?? 0
            readonly property bool full: used >= 0.85
            Icon { text: "\u{F02CA}"; color: dk.full ? Theme.red : Theme.fg; font.pixelSize: 17 }
            Lb { text: Math.round(dk.used * 100) + "%"; color: dk.full ? Theme.red : Theme.fg; px: 10 }
        }
    }
    // vpn: Clash Verge (Sys.vpn). Clic — enciende o apaga; gris apagada. Sin clash-verge no hay icono
    Component {
        id: vpnC
        Icon {
            id: vp
            property bool installed: false
            text: "\u{F0582}"
            color: Sys.vpn ? Theme.fg : Theme.grey
            Process {
                running: true
                command: ["sh", "-c", "command -v clash-verge >/dev/null 2>&1"]
                onExited: code => vp.installed = code === 0
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Sys.toggleVpn() }
        }
    }
    // clean: escoba que lanza ~/.local/bin/clean-cache (pide contraseña por polkit y avisa de lo liberado). Roja si / pasa del 85 %
    Component {
        id: cleanC
        Icon {
            readonly property bool full: (SysStats.disks[0]?.used ?? 0) >= 0.85
            text: "\u{F00E2}"
            color: full ? Theme.red : cln.hovered ? Theme.fg : Theme.grey
            HoverHandler { id: cln; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/clean-cache"]) }
        }
    }
    // сеть: две дуги и точка, концы круглые, как у батареи; выключен — косая черта
    Component {
        id: wifiC
        Shape {
            id: wf
            width: 20
            height: 18
            readonly property color ink: root.wifi?.connected ? Theme.fg : Theme.grey
            ShapePath {
                strokeColor: wf.ink; strokeWidth: 2.2; capStyle: ShapePath.RoundCap; fillColor: "transparent"
                PathAngleArc { centerX: 10; centerY: 15; radiusX: 5.5; radiusY: 5.5; startAngle: 220; sweepAngle: 100 }
                PathAngleArc { centerX: 10; centerY: 15; radiusX: 10.5; radiusY: 10.5; startAngle: 220; sweepAngle: 100 }
            }
            ShapePath {
                strokeColor: Networking.wifiEnabled ? "transparent" : wf.ink; strokeWidth: 2.2; capStyle: ShapePath.RoundCap
                startX: 3; startY: 2
                PathLine { x: 17; y: 17 }
            }
            ShapePath {
                strokeWidth: -1; fillColor: wf.ink
                PathAngleArc { centerX: 10; centerY: 15; radiusX: 1.9; radiusY: 1.9; startAngle: 0; sweepAngle: 360 }
            }
        }
    }
    Component {
        id: btC
        Icon {
            text: Bluetooth.defaultAdapter?.enabled ? "\u{F00AF}" : "\u{F00B2}"
            color: Bluetooth.devices.values.some(d => d.connected) ? Theme.fg : Theme.grey
        }
    }
    Component {
        id: soundC
        Icon {
            text: Sys.muted ? "\u{F075F}" : "\u{F057E}"
            Notch { onNotch: d => Sys.setVol(Sys.vol + d * 0.05) }
        }
    }
    Component {
        id: notesC
        Icon {
            text: Theme.state.dnd ? "\u{F009B}" : "\u{F009A}"
            color: Notes.list.length ? Theme.fg : Theme.grey
        }
    }
    // слева батарея стоит, заряд растёт снизу; сверху — лежит, растёт слева. На зарядке — молния первой, заливка дышит, пока заряжается
    Component {
        id: batC
        Pile {
            id: batc
            HoverHandler { onHoveredChanged: { root.batHot = hovered; root.peek(batc); } Component.onDestruction: root.batHot = false }
            spacing: 8
            readonly property bool ac: !UPower.onBattery
            readonly property bool charging: root.bat.state === UPowerDeviceState.Charging
            // дыхание 10 кадров/с вместо 20/120 Гц и только пока бар виден и включены анимации (Rules.moving)
            property real phase: 0
            readonly property real pulse: charging && Rules.moving ? 0.675 + 0.325 * Math.cos(phase * Math.PI / 1.1) : 1
            Timer { running: root.visible && batc.charging && Rules.moving; interval: 100; repeat: true; onTriggered: batc.phase = (batc.phase + 0.1) % 2.2; onRunningChanged: batc.phase = 0 }
            Icon { visible: batc.ac; text: "\u{F140B}"; font.pixelSize: 14 }
            Rectangle {
                width: root.vert ? 14 : 26
                height: root.vert ? 26 : 14
                radius: 7
                color: "transparent"
                border { width: 1.5; color: Theme.grey }
                // rueda sobre la batería — modo de energía (antes: pieza «mode»)
                Notch { onNotch: d => Rules.setMode(Math.max(0, Math.min(Rules.modeCount - 1, Rules.mode + (d > 0 ? 1 : -1)))) }
                Rectangle {
                    x: 3
                    y: parent.height - 3 - height
                    width: root.vert ? parent.width - 6 : (parent.width - 6) * root.bat.percentage
                    height: root.vert ? (parent.height - 6) * root.bat.percentage : parent.height - 6
                    radius: 4
                    color: root.batLow ? Theme.red : Theme.fg
                    opacity: batc.pulse
                }
            }
            // ширина — под «100»: сверху трей прижат вправо, 99 → 100 сдвигал бы всё левее
            Lb { width: full.implicitWidth; horizontalAlignment: Text.AlignHCenter; text: Math.round(root.bat.percentage * 100); px: 10 }
            Lb { id: full; visible: false; text: "100"; px: 10 }
        }
    }
    // режим питания засечками (Rules.modes): ultra — одна, performance — все; клик — следующий,
    // наведение (и на батарею) — карточка с выбором
    Component {
        id: modeC
        Item {
            id: ticks
            width: 40
            height: 22
            Row {
                anchors.centerIn: parent
                spacing: 2
                Repeater {
                    model: Rules.modeCount
                    Rectangle {
                        required property int index
                        anchors.bottom: parent.bottom
                        width: 3
                        height: 5 + index * 3
                        radius: 1.5
                        color: index <= Rules.mode ? Theme.fg : Theme.s3
                    }
                }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: { root.tickHot = hovered; root.peek(ticks); } Component.onDestruction: root.tickHot = false }
            TapHandler { onTapped: Rules.setMode((Rules.mode + 1) % Rules.modeCount) }
        }
    }
    // claude code: лимиты 5 ч и 7 д из ~/.cache/claude-usage/state.json (пишет claude-usage-statusline на каждом ходу,
    // сегодня — таймер claude-usage-today). Серое — нет хода дольше 5 мин, красное — от 80 %. Наведение — карточка, клик — поповер GTK
    Component {
        id: claudeC
        Pile {
            id: cl
            spacing: root.vert ? 4 : 8
            // нет бинарника claude — значка нет, как у steam и discord
            readonly property bool installed: ClaudeUsage.installed
            readonly property color ink: ClaudeUsage.hot ? Theme.red : ClaudeUsage.idle || !ClaudeUsage.has ? Theme.grey : Theme.fg
            Icon { text: "\u{F09D1}"; color: cl.ink; font.pixelSize: 17 }
            Lb { visible: ClaudeUsage.has; text: ClaudeUsage.pct(ClaudeUsage.five); color: cl.ink; px: 10 }
            Lb { visible: ClaudeUsage.has && !root.vert; text: "·"; px: 10 }
            Lb { visible: ClaudeUsage.has; text: ClaudeUsage.pct(ClaudeUsage.week); color: cl.ink; px: 10 }
            HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: { root.claudeBarHot = hovered; root.claudeAt = cl.mapToItem(pill, cl.width, cl.height); } Component.onDestruction: root.claudeBarHot = false }
        }
    }
    Component {
        id: powerC
        Icon {
            text: "\u{F0425}"
            color: pwr.hovered ? Theme.fg : Theme.grey
            HoverHandler { id: pwr; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.powerClicked() }
        }
    }

    // ---- батарея и режим питания: навёл на батарею или засечки — карточка сбоку от бара (со стороны экрана), как поповер caelestia.
    // Заряд Doto, статус, шкала; ниже режимы кругами с засечками — клик выбирает, под курсором — что он делает.
    // Ушёл и с бара, и с карточки — гаснет ----
    property bool batHot: false
    property bool tickHot: false
    property bool popHovered: false
    readonly property bool powHot: batHot || tickHot || popHovered
    readonly property bool batLow: UPower.onBattery && root.bat.percentage < 0.15
    // карточка встаёт по тому, на что навели (батарея или засечки): сбоку — низом к его низу, сверху — правым краем к его правому;
    // пока видна — не прыгает
    property point popAt
    function peek(it) { if (!pop.visible) popAt = it.mapToItem(pill, it.width, it.height); }
    property bool powOpen: false
    Binding { target: BatteryHistory; property: "liveOn"; value: root.powOpen && root.histRange === 0 }
    property int histRange: 2   // gráfica de la tarjeta de batería: 0 en directo, 1 última hora, 2 últimas 24 h
    property int powPeek: -1
    onPowHotChanged: powHot ? powOpenT.restart() : powCloseT.restart()
    Timer { id: powOpenT; interval: 180; onTriggered: if (root.powHot) root.powOpen = true }
    Timer { id: powCloseT; interval: 300; onTriggered: if (!root.powHot) root.powOpen = false }
    function hm(sec) { const m = Math.round(sec / 60); return m >= 60 ? `${Math.floor(m / 60)} h ${m % 60} m` : `${m} m`; }
    readonly property string batState: !pop.visible ? "" : root.bat.state === UPowerDeviceState.Charging
        ? "charging" + (root.bat.timeToFull ? ` · full in ${hm(root.bat.timeToFull)}` : "")
        : !UPower.onBattery ? "on ac · full"
        : "on battery" + (root.bat.timeToEmpty ? ` · ${hm(root.bat.timeToEmpty)} left` : "")

    PopupWindow {
        id: pop
        property real t: root.powOpen ? 1 : 0
        Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        visible: t > 0
        onVisibleChanged: if (!visible) { root.popHovered = false; root.powPeek = -1; }
        // от внутреннего края пилюли бара с зазором 14; сбоку растёт вверх от popAt, сверху — вниз и влево
        anchor.item: pill
        anchor.rect: root.vert ? Qt.rect(pill.width + 14, root.popAt.y, 1, 1) : Qt.rect(root.popAt.x, pill.height + 14, 1, 1)
        anchor.edges: Edges.Top | Edges.Left
        anchor.gravity: root.vert ? Edges.Top | Edges.Right : Edges.Bottom | Edges.Left
        implicitWidth: Math.ceil(440 * Theme.s)
        implicitHeight: Math.ceil((popCard.item?.height ?? 320) * Theme.s)
        color: "transparent"

        GlassWall {
            id: popGlass
            active: Theme.isGlass("bar") && pop.visible
            screenName: root.screen?.name ?? ""
            screenW: root.screenW
            screenH: root.screenH
        }

        Stage {
            Loader {
                id: popCard
                active: pop.visible
                sourceComponent: Rectangle {
                    id: card
                    width: 440
                    height: body.height + 52
                    radius: Theme.corner(36)
                    color: popGlass.ready ? "transparent" : Theme.surf("bar", false)
                    border { width: popGlass.ready ? 0 : 1; color: Theme.rim("bar") }
                    Glass {
                        wall: popGlass
                        part: "bar"
                        rad: card.radius
                        rx: root.vert ? 92 : Math.max(14, root.popAt.x + 14 - card.width)
                        ry: root.vert ? Math.max(14, root.popAt.y + 14 - card.height) : 92
                        sw: root.screenW
                        sh: root.screenH
                    }
                    opacity: pop.t
                    transform: Translate { x: root.vert ? -16 * (1 - pop.t) : 0; y: root.vert ? 0 : -16 * (1 - pop.t) }
                    HoverHandler { onHoveredChanged: root.popHovered = hovered }

                    Column {
                        id: body
                        x: 26
                        y: 26
                        width: parent.width - 52
                        spacing: 18

                        Row {
                            spacing: 14
                            Num { text: Math.round(root.bat.percentage * 100); font.pixelSize: 72 }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                Lb { text: "% battery"; color: Theme.fg }
                                Lb { text: root.batState }
                            }
                        }
                        Seg { width: parent.width; height: 6; n: 24; f: root.bat.percentage; on: root.batLow ? Theme.red : Theme.fg }

                        // historial: línea de carga (1 h / 24 h) o potencia real por segundo (live); el tramo cargando va relleno
                        Row {
                            topPadding: 6
                            spacing: 16
                            Repeater {
                                model: ["live", "1 h", "24 h"]
                                Lb {
                                    required property int index
                                    required property string modelData
                                    text: modelData
                                    color: root.histRange === index ? Theme.fg : Theme.mute
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: root.histRange = index }
                                }
                            }
                            Lb {
                                visible: root.histRange === 0
                                text: Battery.watts > 0 ? `+${Battery.watts.toFixed(1)} W` : Battery.watts < 0 ? `${Battery.watts.toFixed(1)} W` : Battery.status.toLowerCase()
                                color: Theme.fg
                            }
                        }
                        Item {
                            id: chart
                            width: parent.width
                            height: 96
                            HoverHandler { id: hh; cursorShape: Qt.CrossCursor }
                            // muestra más cercana al cursor (null si no hay una a menos de un hueco de distancia)
                            readonly property var hit: {
                                const d = hist.pts;
                                if (!hh.hovered || d.length < 1) return null;
                                const t = Date.now() / 1000 - hist.win * (1 - hh.point.position.x / width);
                                let b = null, bd = Infinity;
                                for (const x of d) { const dd = Math.abs(x[0] - t); if (dd < bd) { bd = dd; b = x; } }
                                return bd <= (hist.rng === 0 ? 5 : hist.rng === 1 ? 120 : 300) ? b : null;
                            }
                            readonly property real hx: hit ? width - (Date.now() / 1000 - hit[0]) / hist.win * width : 0
                            readonly property real hv: hit ? (hist.rng === 0 ? Math.abs(hit[1]) / hist.yTop : hit[1]) : 0
                            Canvas {
                                id: hist
                                anchors.fill: parent
                                readonly property int rng: root.histRange
                                readonly property real win: rng === 0 ? BatteryHistory.liveSpan : rng === 1 ? 3600 : BatteryHistory.span
                                property real yTop: 10   // fondo de escala en W (live)
                                readonly property var pts: rng === 0 ? BatteryHistory.live : BatteryHistory.samples
                                readonly property color lineC: root.batLow ? Theme.red : Theme.fg
                                onPtsChanged: requestPaint()
                                onRngChanged: requestPaint()
                                onLineCChanged: requestPaint()
                                onWidthChanged: requestPaint()
                                Connections { target: root; function onPowOpenChanged() { if (root.powOpen) hist.requestPaint(); } }
                                onPaint: {
                                    const g = getContext("2d"), w = width, h = height;
                                    g.reset();
                                    const live = rng === 0;
                                    const span = live ? BatteryHistory.liveSpan : rng === 1 ? 3600 : BatteryHistory.span;
                                    const gap = live ? 5 : 300;   // un hueco mayor (apagado, suspensión) corta la línea
                                    const t1 = Date.now() / 1000, t0 = t1 - span;
                                    const d = pts.filter(x => x[0] >= t0 - 120);
                                    // live: eje en W (|potencia|, mínimo 10 W); resto: 0…100 %
                                    let top = 1;
                                    if (live) { top = 10; for (const x of d) top = Math.max(top, Math.ceil(Math.abs(x[1]) / 5) * 5); }
                                    const V = x => live ? Math.abs(x[1]) / top : x[1];
                                    const X = t => (t - t0) / span * w, Y = p => h - 2 - p * (h - 4);
                                    g.strokeStyle = Theme.s3; g.lineWidth = 1;
                                    for (const p of [0, 0.5, 1]) { g.beginPath(); g.moveTo(0, Math.round(Y(p)) + 0.5); g.lineTo(w, Math.round(Y(p)) + 0.5); g.stroke(); }
                                    if (d.length < 2) return;
                                    const chg = x => live ? x[1] > 0 : x[2];
                                    g.fillStyle = Qt.rgba(lineC.r, lineC.g, lineC.b, 0.18);
                                    for (let i = 1; i < d.length; i++) {
                                        if (!chg(d[i]) || d[i][0] - d[i - 1][0] > gap) continue;
                                        g.beginPath();
                                        g.moveTo(X(d[i - 1][0]), h); g.lineTo(X(d[i - 1][0]), Y(V(d[i - 1])));
                                        g.lineTo(X(d[i][0]), Y(V(d[i]))); g.lineTo(X(d[i][0]), h);
                                        g.closePath(); g.fill();
                                    }
                                    g.strokeStyle = lineC; g.lineWidth = 2; g.lineJoin = "round";
                                    g.beginPath();
                                    for (let i = 0; i < d.length; i++) {
                                        const x = X(d[i][0]), y = Y(V(d[i]));
                                        if (i === 0 || d[i][0] - d[i - 1][0] > gap) g.moveTo(x, y); else g.lineTo(x, y);
                                    }
                                    g.stroke();
                                    if (live) yTop = top;
                                    if (live) { g.fillStyle = Theme.mute; g.font = "10px monospace"; g.fillText(top + " W", 2, 11); }
                                }
                            }
                            // cursor: línea vertical, punto sobre la curva y lectura (hora · valor)
                            Rectangle { visible: chart.hit !== null; x: Math.round(chart.hx); width: 1; height: parent.height; color: Theme.mute }
                            Rectangle {
                                visible: chart.hit !== null
                                width: 8; height: 8; radius: 4
                                x: chart.hx - 4
                                y: parent.height - 2 - chart.hv * (parent.height - 4) - 4
                                color: hist.lineC
                            }
                            Lb {
                                visible: chart.hit !== null
                                px: 10
                                color: Theme.fg
                                x: Math.max(0, Math.min(chart.width - width, chart.hx - width / 2))
                                y: -16
                                text: !chart.hit ? "" : Qt.formatDateTime(new Date(chart.hit[0] * 1000), hist.rng === 0 ? "hh:mm:ss" : "hh:mm")
                                    + " · " + (hist.rng === 0 ? `${chart.hit[1] > 0 ? "+" : ""}${chart.hit[1].toFixed(1)} W`
                                        : `${Math.round(chart.hit[1] * 100)} %${chart.hit[2] ? " ⚡" : ""}`)
                            }
                            Lb { anchors { left: parent.left; bottom: parent.bottom; bottomMargin: -16 } text: root.histRange === 0 ? "5 min" : root.histRange === 1 ? "1 h" : "24 h"; px: 10; color: Theme.mute }
                            Lb { anchors { right: parent.right; bottom: parent.bottom; bottomMargin: -16 } text: "now"; px: 10; color: Theme.mute }
                        }
                        Item { width: 1; height: 4 }

                        Lb { topPadding: 6; text: "power mode" }
                        Row {
                            spacing: (body.width - Rules.modeCount * 80) / Math.max(1, Rules.modeCount - 1)
                            Repeater {
                                model: Rules.modeCount
                                Column {
                                    id: mo
                                    required property int index
                                    readonly property bool on: Rules.mode === index
                                    spacing: 10
                                    Rectangle {
                                        width: 80
                                        height: 80
                                        radius: 40
                                        color: mo.on ? Theme.fg : moHov.hovered ? Theme.s3 : Theme.tile("bar")
                                        Behavior on color { ColorAnimation { duration: Theme.t } }
                                        // засечки: сколько горит — такая сила
                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Repeater {
                                                model: 4
                                                Rectangle {
                                                    required property int index
                                                    anchors.bottom: parent.bottom
                                                    width: 5
                                                    height: 8 + index * 6
                                                    radius: 2.5
                                                    color: index <= mo.index ? (mo.on ? Theme.ink : Theme.fg) : (mo.on ? Theme.mute : Theme.s3)
                                                }
                                            }
                                        }
                                        HoverHandler {
                                            id: moHov
                                            cursorShape: Qt.PointingHandCursor
                                            onHoveredChanged: if (hovered) root.powPeek = mo.index; else if (root.powPeek === mo.index) root.powPeek = -1
                                        }
                                        TapHandler { onTapped: Rules.setMode(mo.index) }
                                    }
                                    Lb { anchors.horizontalCenter: parent.horizontalCenter; text: mo.index === 3 ? "max" : Rules.modes[mo.index].name; color: mo.on ? Theme.fg : Theme.grey }
                                }
                            }
                        }
                        Lb {
                            readonly property int i: root.powPeek >= 0 ? root.powPeek : Rules.mode
                            width: parent.width
                            elide: Text.ElideRight
                            text: `${Rules.modes[i].what} · ${i === 0 ? Rules.rates[0] : Rules.refreshHz} hz`
                        }
                    }
                }
            }
        }
    }

    // ---- claude: state.json читается, пока значок в трее. Файл пишется через rename — watch может отвалиться, поэтому ещё
    // и перечитка раз в 15 с, как interval у waybar. Карточка — как у батареи: навёл на значок, ушёл и с него, и с неё — гаснет ----
    property bool claudeBarHot: false
    property point claudeAt
    readonly property bool claudeHot: claudeBarHot || claudeHov.hovered
    property bool claudeOpen: false
    onClaudeHotChanged: claudeHot ? claudeOpenT.restart() : claudeCloseT.restart()
    Timer { id: claudeOpenT; interval: 180; onTriggered: if (root.claudeHot) root.claudeOpen = true }
    Timer { id: claudeCloseT; interval: 300; onTriggered: if (!root.claudeHot) root.claudeOpen = false }

    PopupWindow {
        id: claudePop
        property real t: root.claudeOpen ? 1 : 0
        Behavior on t { NumberAnimation { duration: Theme.t; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.glide } }
        visible: t > 0
        anchor.item: pill
        anchor.rect: root.vert ? Qt.rect(pill.width + 14, root.claudeAt.y, 1, 1) : Qt.rect(root.claudeAt.x, pill.height + 14, 1, 1)
        anchor.edges: Edges.Top | Edges.Left
        anchor.gravity: root.vert ? Edges.Top | Edges.Right : Edges.Bottom | Edges.Left
        implicitWidth: Math.ceil(400 * Theme.s)
        implicitHeight: Math.ceil(ccard.height * Theme.s)
        color: "transparent"

        Stage {
            Rectangle {
                id: ccard
                width: 400
                height: cbody.height + 52
                radius: Theme.corner(36)
                color: Theme.surf("bar", false)
                border { width: 1; color: Theme.rim("bar") }
                opacity: claudePop.t
                transform: Translate { x: root.vert ? -16 * (1 - claudePop.t) : 0; y: root.vert ? 0 : -16 * (1 - claudePop.t) }
                HoverHandler { id: claudeHov }

                ClaudeCard {
                    id: cbody
                    x: 26
                    y: 26
                    width: parent.width - 52
                }
            }
        }
    }

    // ---- tarjetas de grupo (bar/Card): sys, apps y conn ----
    Card {
        id: sysPop
        host: pill
        vert: root.vert
        barHot: root.sysBarHot
        at: root.sysAt
        Row {
            spacing: 34
            Column { spacing: 4; Lb { text: "cpu" } Num { text: Math.round(SysStats.cpuTemp) + "°"; font.pixelSize: 40 } }
            Column { visible: SysStats.gpuType !== ""; spacing: 4; Lb { text: "gpu" } Num { text: Math.round(SysStats.gpuTemp) + "°"; font.pixelSize: 40 } }
            Column {
                spacing: 4
                Lb { text: "network" }
                Lb { text: "↓ " + SysStats.short(SysStats.rx); color: Theme.fg; px: 12 }
                Lb { text: "↑ " + SysStats.short(SysStats.tx); color: Theme.fg; px: 12 }
            }
        }
        Column {
            width: parent.width
            spacing: 8
            Lb { text: `disk · ${Math.round(root.diskUsed * 100)}% used`; color: root.diskUsed >= 0.85 ? Theme.red : Theme.grey }
            Seg { width: parent.width; height: 6; n: 24; f: root.diskUsed; on: root.diskUsed >= 0.85 ? Theme.red : Theme.fg }
        }
        Row {
            spacing: 10
            Chip { visible: root.vpnInstalled; text: Sys.vpn ? "vpn on" : "vpn off"; on: Sys.vpn; onTapped: Sys.toggleVpn() }
            Chip { text: "clean cache"; warn: root.diskUsed >= 0.85; onTapped: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/clean-cache"]) }
        }
    }

    // sec: seguridad. Filas de estado, puertos en escucha (los abiertos a la red primero) y quién tiene conexiones
    readonly property var secRows: [
        { k: "firewall", v: Security.fw === "" ? "…" : Security.fw === "none" ? "off" : Security.fw, bad: Security.checked && Security.fw === "none" },
        { k: "apparmor / selinux", v: !Security.checked ? "…" : Security.apparmor ? "on" : "off", bad: Security.checked && !Security.apparmor },
        { k: "fail2ban", v: Security.f2b === "na" ? "not installed" : Security.f2b, bad: Security.f2b === "off" },
        { k: "disk encryption", v: !Security.checked ? "…" : Security.crypt ? "luks" : "none", bad: Security.checked && !Security.crypt },
        { k: "updates", v: Security.updBusy ? "checking…" : Security.upd < 0 ? "n/a" : Security.upd + " pending", bad: false },
        { k: "vulnerable pkgs", v: Security.vuln < 0 ? "no arch-audit" : String(Security.vuln), bad: Security.vuln > 0 }
    ]
    Card {
        id: secPop
        host: pill
        vert: root.vert
        barHot: root.secBarHot
        at: root.secAt
        cw: 420
        Lb { text: Security.warn ? "security · needs attention" : "security"; color: Security.warn ? Theme.red : Theme.grey }
        Column {
            width: parent.width
            spacing: 6
            Repeater {
                model: root.secRows
                Item {
                    required property var modelData
                    width: parent.width
                    height: 22
                    Lb { text: modelData.k; px: 10 }
                    Lb { anchors.right: parent.right; text: modelData.v; color: modelData.bad ? Theme.red : Theme.fg; px: 10 }
                }
            }
        }
        Column {
            width: parent.width
            spacing: 6
            Lb { text: `listening · ${Security.exposedCount} open to network` }
            Repeater {
                model: Security.listen.slice(0, 8)
                Item {
                    required property var modelData
                    width: parent.width
                    height: 22
                    Lb { text: `${modelData.port} ${modelData.proto}`; color: modelData.exposed ? Theme.fg : Theme.grey; px: 10 }
                    Lb { x: 110; width: parent.width - 110 - 70; elide: Text.ElideRight; text: modelData.proc; color: modelData.exposed ? Theme.fg : Theme.grey; px: 10 }
                    Lb { anchors.right: parent.right; text: modelData.exposed ? "open" : "local"; color: modelData.exposed ? Theme.fg : Theme.mute; px: 10 }
                }
            }
            Lb { visible: Security.listen.length > 8; text: `+ ${Security.listen.length - 8} more`; px: 9; color: Theme.mute }
        }
        Column {
            visible: Security.conns.length > 0
            width: parent.width
            spacing: 6
            Lb { text: "connections" }
            Repeater {
                model: Security.conns.slice(0, 4)
                Item {
                    required property var modelData
                    width: parent.width
                    height: 22
                    Lb { width: parent.width - 50; elide: Text.ElideRight; text: modelData.proc; color: Theme.fg; px: 10 }
                    Lb { anchors.right: parent.right; text: String(modelData.n); px: 10 }
                }
            }
        }
        Row {
            spacing: 10
            Chip { text: Security.scanning ? "scanning…" : "scan now"; on: Security.scanning; onTapped: Security.refresh() }
            Chip { text: Security.updBusy ? "checking…" : "check updates"; on: Security.updBusy; onTapped: Security.updates() }
        }
        Lb { text: "last scan " + Qt.formatTime(new Date(Security.scanAt), "HH:mm:ss"); px: 9; color: Theme.mute }
    }

    // git: repo de la ventana con foco. Acciones: abrir en code-oss, terminal aquí, fetch
    Card {
        id: gitPop
        host: pill
        vert: root.vert
        barHot: root.gitBarHot
        at: root.gitAt
        cw: 400
        Lb { visible: Dev.repo === ""; text: "no git repo of yours in the focused window"; px: 10 }
        Column {
            visible: Dev.repo !== ""
            width: parent.width
            spacing: 6
            Lb { width: parent.width; elide: Text.ElideRight; text: Dev.name; color: Theme.fg; px: 14 }
            Lb { width: parent.width; elide: Text.ElideRight; text: Dev.branch + (Dev.upstream ? ` → ${Dev.upstream}` : " · no upstream"); px: 10 }
        }
        Row {
            visible: Dev.repo !== ""
            spacing: 26
            Column { spacing: 4; Lb { text: "ahead" } Num { text: String(Dev.ahead); font.pixelSize: 34 } }
            Column { spacing: 4; Lb { text: "behind" } Num { text: String(Dev.behind); font.pixelSize: 34 } }
            Column { spacing: 4; Lb { text: "staged" } Num { text: Dev.guarded ? "-" : String(Dev.staged); font.pixelSize: 34 } }
            Column { spacing: 4; Lb { text: "changed" } Num { text: Dev.guarded ? "-" : String(Dev.modified + Dev.untracked); font.pixelSize: 34 } }
        }
        Column {
            visible: Dev.repo !== ""
            width: parent.width
            spacing: 6
            Lb { visible: Dev.guarded; width: parent.width; wrapMode: Text.WordWrap; text: "repo defines its own filters · changes not counted"; px: 9 }
            Lb { visible: Dev.conflicts > 0; text: `${Dev.conflicts} conflicts`; color: Theme.red; px: 10 }
            Lb { visible: Dev.stash > 0; text: `${Dev.stash} stashed`; px: 10 }
            Lb { width: parent.width; elide: Text.ElideRight; text: Dev.subject; color: Theme.fg; px: 10 }
            Lb { text: Dev.when; px: 9; color: Theme.mute }
            Lb { visible: Dev.ci !== ""; text: `ci · ${Dev.ciName} · ${Dev.ci === "ok" ? "passing" : Dev.ci === "fail" ? "failing" : Dev.ci === "run" ? "running" : "done"}`; color: Dev.ci === "fail" ? Theme.red : Theme.grey; px: 10 }
        }
        Row {
            visible: Dev.repo !== ""
            spacing: 10
            Chip { text: "code-oss"; onTapped: Dev.open(Dev.repo) }
            Chip { text: "terminal"; onTapped: Dev.terminal(Dev.repo) }
            Chip { text: "fetch"; onTapped: Dev.fetch() }
        }
    }

    // apps: las fijadas en Theme.state.barApps (Prefs → BAR APPS). Un AppState por app; fila por programa: estado,
    // clic — mostrar/abrir, quit — cerrar, clic derecho — desfijar
    Item {
        visible: false
        Repeater { id: appRep; model: Array.from(Theme.state.barApps ?? []); AppState { required property string modelData; key: modelData } }
    }
    readonly property var appAll: { void appRep.count; return Array.from({ length: appRep.count }, (_, n) => appRep.itemAt(n)).filter(a => !!a); }
    readonly property var appList: appAll.filter(a => a.installed)
    function appByKey(k) { return appAll.find(a => a.key === k) ?? null; }
    Card {
        id: appsPop
        host: pill
        vert: root.vert
        barHot: root.appsBarHot
        at: root.appsAt
        cw: 340
        onOpenedChanged: if (opened) root.appList.forEach(a => a.refresh())
        Repeater {
            model: root.appList
            Rectangle {
                id: ar
                required property var modelData
                width: parent.width
                height: 48
                radius: Theme.corner(24)
                color: arH.hovered ? Theme.s3 : Theme.tile("bar")
                readonly property color ink: modelData.shown ? Theme.fg : modelData.alive ? Theme.grey : Theme.mute
                Icon { visible: !!ar.modelData.glyph; x: 16; anchors.verticalCenter: parent.verticalCenter; text: ar.modelData.glyph; color: ar.ink }
                Image {
                    visible: !ar.modelData.glyph && status === Image.Ready
                    x: 16; anchors.verticalCenter: parent.verticalCenter
                    width: 20; height: 20; sourceSize: Qt.size(20, 20)
                    opacity: ar.modelData.shown ? 1 : ar.modelData.alive ? 0.6 : 0.35
                    source: ar.modelData.icon ? Quickshell.iconPath(ar.modelData.icon, true) : ""
                }
                Lb { x: 50; width: parent.width - 50 - 140; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: ar.modelData.name; color: Theme.fg; px: 11 }
                Lb { anchors { right: parent.right; rightMargin: ar.modelData.alive ? 66 : 16; verticalCenter: parent.verticalCenter } text: ar.modelData.status; px: 10 }
                Lb { visible: ar.modelData.alive; anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } text: "quit"; color: Theme.red; px: 10
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: ar.modelData.quit() } }
                HoverHandler { id: arH; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: ar.modelData.open() }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: Theme.state.barApps = Array.from(Theme.state.barApps).filter(k => k !== ar.modelData.key) }
            }
        }
        Lb { text: root.appList.length ? "right-click to unpin · add in prefs › bar apps" : "no apps pinned · add them in prefs › bar apps"; px: 9; color: Theme.mute }
    }

    // conn: wifi y bluetooth. Fila por radio: red o dispositivo y un interruptor
    Card {
        id: connPop
        host: pill
        vert: root.vert
        barHot: root.connBarHot
        at: root.connAt
        cw: 360
        Rectangle {
            width: parent.width; height: 56; radius: Theme.corner(28); color: Theme.tile("bar")
            Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: "\u{F05A9}"; color: Networking.wifiEnabled ? Theme.fg : Theme.grey }
            Column {
                x: 54; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 54 - 90
                Lb { text: "wifi"; px: 10 }
                Lb { width: parent.width; elide: Text.ElideRight; text: !Networking.wifiEnabled ? "off" : (root.wifi?.networks.values.find(n => n.connected)?.name ?? "no network"); color: Theme.fg; px: 11 }
            }
            Chip { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } small: true; text: Networking.wifiEnabled ? "on" : "off"; on: Networking.wifiEnabled; onTapped: Networking.wifiEnabled = !Networking.wifiEnabled }
        }
        Rectangle {
            readonly property var dev: Bluetooth.devices.values.find(d => d.connected) ?? null
            readonly property bool en: Bluetooth.defaultAdapter?.enabled ?? false
            width: parent.width; height: 56; radius: Theme.corner(28); color: Theme.tile("bar")
            Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; text: "\u{F00AF}"; color: parent.en ? Theme.fg : Theme.grey }
            Column {
                x: 54; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 54 - 90
                Lb { text: "bluetooth"; px: 10 }
                Lb { width: parent.width; elide: Text.ElideRight; text: !parent.parent.en ? "off" : (parent.parent.dev ? (parent.parent.dev.deviceName || parent.parent.dev.name) : "no device"); color: Theme.fg; px: 11 }
            }
            Chip { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } small: true; text: parent.en ? "on" : "off"; on: parent.en; onTapped: if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled }
        }
    }
}

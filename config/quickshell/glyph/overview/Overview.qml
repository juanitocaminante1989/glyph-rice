import QtQuick
import Quickshell
import Quickshell.Hyprland

// обзор, как Mission Control: Ctrl+Super+↑ открывает, Ctrl+Super+↓ или Esc закрывает. Общий для всех мониторов: состояние и действия
// здесь, а на каждом мониторе — своя панель (OverviewPanel) со своей лентой воркспейсов и окнами
Scope {
    id: ctl

    property bool shown: false
    property string focusMon: "" // монитор, где открыли: только у его панели фокус клавиатуры

    function open() {
        focusMon = Hyprland.focusedMonitor?.name ?? "";
        shown = true;
    }
    function close() { shown = false; }
    function toggle() { shown ? close() : open(); }

    // перейти на воркспейс (и к окну). Пока панель открыта, у неё эксклюзивный фокус клавиатуры, и при закрытии hypr возвращает его
    // последнему окну — оно на прежнем воркспейсе, и переход откатывается. Поэтому сначала закрываем, ждём, пока фокус отпущен,
    // и только потом переходим
    property var pending: null
    function commit(id, address) {
        pending = { id, address: address ?? "" };
        shown = false;
        commitT.restart();
    }
    Timer {
        id: commitT
        interval: 120
        onTriggered: {
            const p = ctl.pending;
            if (!p) return;
            ctl.pending = null;
            Hyprland.dispatch(`hl.dsp.focus({ workspace = "${p.id}" })`);
            if (p.address) Hyprland.dispatch(`hl.dsp.focus({ window = "address:${p.address}" })`);
        }
    }

    function send(address, id) {
        Hyprland.dispatch(`hl.dsp.window.move({ workspace = "${id}", follow = false, window = "address:${address}" })`);
    }
    function closeWindow(address) {
        Hyprland.dispatch(`hl.dsp.window.close({ window = "address:${address}" })`);
    }

    Variants {
        model: Quickshell.screens
        OverviewPanel {
            required property var modelData
            screen: modelData
            hub: ctl
        }
    }
}

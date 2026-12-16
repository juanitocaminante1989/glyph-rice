import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.components

// значок программы в трее бара: серый тёмный — не запущена, серый — окно есть, но не на экране (свёрнута, спецворкспейс
// вроде communication у discord), белый — на виду. Клик: показать окно, а нет его — запустить. Отдельным файлом, не inline
// component: новый inline component ломает горячую перезагрузку до рестарта qs
Icon {
    id: app

    required property var match      // RegExp по class окна
    required property var command    // что запустить, когда окна нет
    required property string glyph
    required property var ids        // id записей .desktop: хоть одна установлена — значок виден

    // установленная запись (DesktopEntries подгружает их по одной, биндинг дозаполнится сам). Запущенное окно считаем установленным
    // и без записи: flatpak и AppImage
    readonly property var entry: DesktopEntries.applications.values.find(e => app.ids.includes(e.id)) ?? null
    readonly property bool installed: !!entry || !!win

    // окно: первое по class. lastIpcObject обновляется шеллом на событиях hypr
    readonly property var win: Hyprland.toplevels.values.find(t => app.match.test(t.lastIpcObject?.class ?? "")) ?? null
    // виден: его воркспейс активен на каком-то мониторе (обычный или специальный)
    readonly property bool shown: {
        const w = app.win?.lastIpcObject?.workspace;
        return !!w && Hyprland.monitors.values.some(m => m.activeWorkspace?.id === w.id || m.lastIpcObject?.specialWorkspace?.id === w.id);
    }

    text: glyph
    color: !win ? Theme.mute : shown ? Theme.fg : Theme.grey

    function open() {
        if (!win) { if (entry) entry.execute(); else Quickshell.execDetached(command); return; }
        // class как есть: у steam и discord своя, адрес hypr в IPC не нужен. Спецворкспейс по focus сам выезжает
        Hyprland.dispatch(`hl.dsp.focus({ window = "class:^${win.lastIpcObject.class}$" })`);
    }

    TapHandler { onTapped: app.open() }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}

#!/bin/sh
# Glyph Touch Bar: installs tiny-dfr with the Glyph config and dot-matrix icons (T2 MacBooks, Arch/CachyOS).
#   sudo ./install.sh              install or update
#   sudo ./install.sh --uninstall  back to the kernel's plain function row (hid_appletb_kbd)
set -eu
here=$(cd "$(dirname "$0")" && pwd)
[ "$(id -u)" -eq 0 ] || { echo "run with sudo" >&2; exit 1; }

if [ "${1:-}" = "--uninstall" ]; then
    systemctl stop tiny-dfr.service 2>/dev/null || true
    rm -f /etc/tiny-dfr/config.toml /etc/tiny-dfr/glyph_*.svg /etc/modules-load.d/glyph-touchbar.conf
    rm -rf /usr/local/share/fonts/glyph-doto && fc-cache -f >/dev/null
    echo "removed; 'pacman -Rns tiny-dfr' to drop the package, reboot to hand the bar back to hid_appletb_kbd"
    exit 0
fi

pacman -S --needed --noconfirm tiny-dfr

# the Touch Bar's display; hid_appletb_kbd/_bl stay loaded, tiny-dfr takes the bar over from them
echo appletbdrm > /etc/modules-load.d/glyph-touchbar.conf
modprobe appletbdrm

install -d /etc/tiny-dfr
[ -f /etc/tiny-dfr/config.toml ] && ! grep -q "Glyph Touch Bar" /etc/tiny-dfr/config.toml \
    && cp /etc/tiny-dfr/config.toml "/etc/tiny-dfr/config.toml.bak-$(date +%Y%m%d%H%M%S)"
install -m644 "$here/config.toml" /etc/tiny-dfr/config.toml
install -m644 "$here"/icons/glyph_*.svg /etc/tiny-dfr/

# Doto for the F-key labels: tiny-dfr runs as root and doesn't see ~/.local/share/fonts
doto=$(ls "$here"/../../fonts/Doto*.ttf 2>/dev/null | head -1 || true)
if [ -n "$doto" ]; then
    install -Dm644 "$doto" /usr/local/share/fonts/glyph-doto/Doto.ttf
    fc-cache -f >/dev/null
fi

# the unit has no [Install]: tiny-dfr's udev rule starts it once the bar's display and backlight devices appear
udevadm control --reload
# the bar's display only exists in USB configuration 2; tiny-dfr's rule switches to it on "add", i.e. at boot.
# Do the same now: 0 then 2, so appletbdrm binds and the drm card appears
for d in /sys/bus/usb/devices/*; do
    [ "$(cat "$d/idVendor" 2>/dev/null)" = 05ac ] && [ "$(cat "$d/idProduct" 2>/dev/null)" = 8302 ] || continue
    if [ "$(cat "$d/bConfigurationValue")" != 2 ]; then
        echo 0 > "$d/bConfigurationValue"
        echo 2 > "$d/bConfigurationValue"
    fi
done
udevadm trigger --subsystem-match=drm --subsystem-match=backlight --subsystem-match=input
udevadm settle
if systemctl restart tiny-dfr.service; then
    echo "Glyph Touch Bar on. Fn shows F1–F12."
else
    echo "installed; reboot so the Touch Bar devices come up and start tiny-dfr"
fi

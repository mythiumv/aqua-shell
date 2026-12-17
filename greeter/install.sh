#!/bin/sh
# Installs the Aqua login screen (greetd + this greeter). Run: sudo sh install.sh
# Re-run it after changing the greeter or your wallpaper.
set -eu
[ "$(id -u)" = 0 ] || { echo "run with sudo: sudo sh $0"; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
user=${SUDO_USER:-myth}
home=$(getent passwd "$user" | cut -d: -f6)

pacman -S --needed --noconfirm greetd

install -d -m 755 /etc/greetd/aqua
install -m 644 "$here/shell.qml" "$here/hyprland.lua" /etc/greetd/aqua/

# the greeter can't read your home folder, so it gets its own copy of the wallpaper
wall=$(sed -n 's/^ *"wallpaper": *"\(.*\)",\{0,1\}$/\1/p' "$home/.config/quickshell/aqua/settings.json" 2>/dev/null | head -n1)
# read it as you (not root), so only files you can already read get copied, and only images
tmp=$(mktemp)
if [ -n "$wall" ] && sudo -u "$user" cat -- "$wall" > "$tmp" 2>/dev/null \
   && file --brief --mime-type "$tmp" | grep -q '^image/'; then
    install -m 644 "$tmp" /etc/greetd/aqua/wallpaper.jpg
else
    rm -f /etc/greetd/aqua/wallpaper.jpg   # falls back to the Aqua gradient
fi
rm -f "$tmp"

install -d -m 755 -o greeter -g greeter /var/cache/aqua-greeter

[ -f /etc/greetd/config.toml ] && [ ! -f /etc/greetd/config.toml.orig ] && cp /etc/greetd/config.toml /etc/greetd/config.toml.orig
cat > /etc/greetd/config.toml <<'TOML'
[terminal]
vt = 1

[default_session]
command = "start-hyprland -- --config /etc/greetd/aqua/hyprland.lua"
user = "greeter"
TOML

# make greetd the display manager (replaces any other one)
current=$(readlink /etc/systemd/system/display-manager.service 2>/dev/null || true)
case "$current" in *greetd*|"") ;; *) systemctl disable "$(basename "$current")" ;; esac
systemctl enable greetd.service

echo
echo "Done. Reboot to see the Aqua login screen."
echo "Undo: sudo systemctl disable greetd  (you're back to the tty login + autostart)"

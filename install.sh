#!/bin/bash
# User-local install (no root): ~/.local/lib/plasma-hud, autostart entry, and the
# helper applet added to your first panel. Re-run to update.
set -euo pipefail
cd "$(dirname "$0")"
D=~/.local/lib/plasma-hud
install -Dm755 usr/lib/plasma-hud/plasma-hud $D/plasma-hud
install -Dm644 usr/share/plasma-hud/kwin-plasma-hud-helper.js $D/kwin-plasma-hud-helper.js
install -Dm644 usr/share/plasma-hud/breeze.rasi $D/breeze.rasi
P=~/.local/share/plasma/plasmoids/com.github.plasmahud.helper
rm -rf "$P"; mkdir -p "$(dirname "$P")"; cp -a usr/share/plasma/plasmoids/com.github.plasmahud.helper "$P"
mkdir -p ~/.config/autostart
sed "s|^Exec=.*|Exec=$D/plasma-hud|" etc/xdg/autostart/plasma-hud.desktop > ~/.config/autostart/plasma-hud.desktop
# The helper applet must live in a panel (it needs plasmashell's window-management access).
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
var done=false; panels().forEach(function(p){ p.widgets().forEach(function(w){ if (w.type=="com.github.plasmahud.helper") done=true; }); });
if (!done && panels().length) panels()[0].addWidget("com.github.plasmahud.helper");'
pkill -x plasma-hud || true
setsid "$D/plasma-hud" >/dev/null 2>&1 &
echo "plasma-hud installed. Toggle: qdbus6 com.github.zren.PlasmaHUD /PlasmaHUD com.github.zren.PlasmaHUD.toggleHUD"

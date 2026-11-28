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
# Run as a systemd user service so it restarts if it ever crashes (an XDG autostart
# entry would not). Drop the autostart entry from older installs.
rm -f ~/.config/autostart/plasma-hud.desktop
install -Dm644 usr/lib/systemd/user/plasma-hud.service ~/.config/systemd/user/plasma-hud.service
# The helper applet must live in a panel (it needs plasmashell's window-management access).
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
var done=false; panels().forEach(function(p){ p.widgets().forEach(function(w){ if (w.type=="com.github.plasmahud.helper") done=true; }); });
if (!done && panels().length) panels()[0].addWidget("com.github.plasmahud.helper");'
pkill -x plasma-hud || true
systemctl --user daemon-reload
systemctl --user enable plasma-hud.service >/dev/null 2>&1
systemctl --user restart plasma-hud.service
echo "plasma-hud installed. Toggle: qdbus6 com.github.zren.PlasmaHUD /PlasmaHUD com.github.zren.PlasmaHUD.toggleHUD"

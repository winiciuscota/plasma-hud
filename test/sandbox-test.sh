#!/bin/bash
# Run plasma-hud against an app inside a headless nested KWin on a private DBus
# session bus: no window on the real desktop, no keyboard grab, real HUD untouched.
# usage: sandbox-test.sh firefox|kwrite "<menu text to pick>"
# Prints the menu items the HUD collected, then the window count before/after picking.
[ -z "${HUD_SANDBOX:-}" ] && exec env HUD_SANDBOX=1 dbus-run-session -- "$0" "$@" 2> >(grep -v "^dbus-daemon" >&2)
set -u
APP=${1:-firefox}; export HUD_PICK=${2:-New Window}
HERE=$(cd "$(dirname "$0")" && pwd); W=${HUD_TEST_DIR:-$(mktemp -d)}; mkdir -p "$W"; export HUD_DUMP=$W/menu.txt
SOCK=hudtest-$$; unset DISPLAY
# Own runtime dir: services started inside (at-spi bus, document portal, rofi.pid,
# pipewire...) must never replace the real session's sockets in /run/user/$UID.
export XDG_RUNTIME_DIR=$W/run; mkdir -p -m 700 "$XDG_RUNTIME_DIR"
export NO_AT_BRIDGE=1 GTK_A11Y=none QT_LINUX_ACCESSIBILITY_ALWAYS_ON=0
bus_pids() { for d in /proc/[0-9]*; do grep -qzx "DBUS_SESSION_BUS_ADDRESS=$DBUS_SESSION_BUS_ADDRESS" $d/environ 2>/dev/null && [ ${d#/proc/} != $$ ] && echo ${d#/proc/}; done; }
cleanup() { kill $(jobs -p) $(bus_pids) 2>/dev/null; sleep 1; kill -9 $(bus_pids) 2>/dev/null; fusermount3 -uz "$W/run/doc" 2>/dev/null; [ -z "${HUD_TEST_DIR:-}" ] && rm -rf "$W"; }
trap cleanup EXIT
mkdir -p $W/kwincfg; XDG_CONFIG_HOME=$W/kwincfg kwin_wayland --virtual --no-lockscreen --no-global-shortcuts --socket $SOCK --width 1280 --height 800 >$W/kwin.log 2>&1 &
for i in $(seq 50); do [ -S "$XDG_RUNTIME_DIR/$SOCK" ] && break; sleep 0.2; done
if [ -n "${HUD_SHOT:-}" ]; then
  mkdir -p $W/cfg $W/data; cp -r ~/.config/rofi ~/.config/plasmahudrc ~/.config/kdeglobals $W/cfg/ 2>/dev/null
  export XDG_CONFIG_HOME=$W/cfg XDG_DATA_HOME=$W/data
fi
export WAYLAND_DISPLAY=$SOCK QT_QPA_PLATFORM=wayland GDK_BACKEND=wayland MOZ_ENABLE_WAYLAND=1
python3 "$HERE/fake-registrar.py" >$W/registrar.log 2>&1 &
PATH=$([ -n "${HUD_SHOT:-}" ] && echo "$HERE/bin-shot:" || echo "$HERE/bin:")$PATH LOGLEVEL=DEBUG python3 "$HERE/../usr/lib/plasma-hud/plasma-hud" >$W/hud.log 2>&1 &
sleep 2
case $APP in
  firefox) mkdir -p $W/prof; printf 'user_pref("widget.gtk.global-menu.enabled", true);\nuser_pref("widget.gtk.global-menu.wayland.enabled", true);\nuser_pref("browser.shell.checkDefaultBrowser", false);\nuser_pref("datareporting.policy.firstRunURL", "");\nuser_pref("browser.aboutwelcome.enabled", false);\nuser_pref("extensions.enabledScopes", 1);\nuser_pref("extensions.autoDisableScopes", 15);\nuser_pref("browser.startup.homepage_override.mstone", "ignore");\nuser_pref("datareporting.policy.dataSubmissionPolicyBypassNotification", true);\n' > $W/prof/user.js
           firefox --new-instance --profile $W/prof "${HUD_URL:-about:blank}" >$W/app.log 2>&1 & ;;
  *) $APP >$W/app.log 2>&1 & ;;
esac
APID=$!
# find the app's dbusmenu on the private bus
read SVC OBJ < <(python3 - "$APID" <<'PY'
import dbus, sys, time, re, os
pid = int(sys.argv[1])
def tree(p):  # app pid + descendants (firefox may re-exec)
    out = {p}
    for d in os.listdir('/proc'):
        if d.isdigit():
            try:
                pp = int(open(f'/proc/{d}/stat').read().rsplit(')', 1)[1].split()[1])
            except Exception: continue
            if pp in out: out.add(int(d))
    return out
b = dbus.SessionBus(); d = b.get_object('org.freedesktop.DBus', '/org/freedesktop/DBus')
for _ in range(60):
    pids = tree(pid)
    for n in b.list_names():
        if not n.startswith(':'): continue
        try:
            if int(d.GetConnectionUnixProcessID(n, dbus_interface='org.freedesktop.DBus')) not in pids: continue
        except Exception: continue
        for base in ('/com/canonical/menu', '/MenuBar'):
            try: x = b.get_object(n, base, introspect=False).Introspect(dbus_interface='org.freedesktop.DBus.Introspectable', timeout=2)
            except Exception: continue
            m = re.search(r'<node name="(\w+)"', x)
            if m: print(n, base + '/' + m.group(1)); sys.exit()
    time.sleep(0.5)
print('none none')
PY
)
echo "menu: $SVC $OBJ"
[ "$SVC" = none ] && { tail -5 $W/app.log; exit 1; }
[ -n "${HUD_PROBE:-}" ] && { python3 "$HUD_PROBE" "$SVC" "$OBJ"; exit; }
count() { kdotool search --class "$APP" 2>/dev/null | wc -l; }
before=$(count)
qdbus6 com.github.zren.PlasmaHUD /PlasmaHUD com.github.zren.PlasmaHUD.setActiveWindowJson \
  "{\"appName\":\"$APP\",\"applicationMenuServiceName\":\"$SVC\",\"applicationMenuObjectPath\":\"$OBJ\"}"
qdbus6 com.github.zren.PlasmaHUD /PlasmaHUD com.github.zren.PlasmaHUD.toggleHUD
if [ -n "${HUD_SHOT:-}" ]; then  # real rofi inside the nested session + screenshot of it
  sleep 4; qdbus6 com.github.zren.PlasmaHUD /PlasmaHUD com.github.zren.PlasmaHUD.toggleHUD; sleep 1
  # move the window off the origin so the corner placement is actually exercised
  cat > $W/move.js <<'JS'
var w = workspace.activeWindow || workspace.windowList().filter(function (w) { return w.normalWindow; })[0];
w.frameGeometry = {x: GX, y: GY, width: GW, height: GH};
workspace.activeWindow = w;
JS
  read GX GY GW GH <<< "${HUD_GEOM:-300 200 700 500}"
  sed -i "s/GX/$GX/; s/GY/$GY/; s/GW/$GW/; s/GH/$GH/" $W/move.js
  qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript $W/move.js >/dev/null; qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start; sleep 1
  qdbus6 com.github.zren.PlasmaHUD /PlasmaHUD com.github.zren.PlasmaHUD.toggleHUD
  sleep 4; spectacle -b -n -f -o "$HUD_SHOT" >/dev/null 2>&1; sleep 2
  grep 'rofi placement' $W/hud.log; exit
fi
for i in $(seq 40); do grep -q 'menu_result' $W/hud.log && break; sleep 0.5; done
sleep 3
echo "--- $(wc -l < $HUD_DUMP) menu items; top-level menus:"; awk -F'»' '{gsub(/^[[:space:]]+|[[:space:]]+$/,"",$1); print $1}' $HUD_DUMP | sort | uniq -c
grep 'menu_result\|AppMenu Action\|skipping submenu' $W/hud.log | cut -c1-160
grep -A3 Traceback $W/hud.log | head -8
echo "windows before=$before after=$(count)"

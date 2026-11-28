# plasma-hud

> **This fork: Plasma 6 / Wayland port** (branch `plasma6-wayland`, tested on Plasma 6.8, KWin Wayland, rofi 2.1).
> Builds on [uszie's Wayland work](https://github.com/uszie/plasma-hud) (Plasma 5) and [Zren's original](https://github.com/Zren/plasma-hud) (X11).

![Firefox: searching for "zoom"](screenshots/firefox.png)

| KWrite: whole menu | Okular: "presentation" |
|---|---|
| ![](screenshots/kwrite.png) | ![](screenshots/okular.png) |

## Plasma 6 / Wayland quick start

```
pacman -S rofi python python-dbus python-setproctitle python-xlib python-gobject
./install.sh        # user-local, no root
```

Then bind a key to `qdbus6 com.github.zren.PlasmaHUD /PlasmaHUD com.github.zren.PlasmaHUD.toggleHUD`
(System Settings > Shortcuts > Add Command). A bare **Alt** tap works too, but KWin 6 ignores the old
`kwinrc [ModifierOnlyShortcuts]` entry: give the command's shortcut the key sequence `Alt` via
kglobalaccel (`setForeignShortcutKeys`), the same way Plasma binds a bare `Meta` to the launcher.

It uses your own rofi config (`~/.config/rofi/config.rasi`); set `[Style] Theme=breeze` in
`~/.config/plasmahudrc` to generate a theme from the Plasma colours instead. Firefox setup and the
AT-SPI fallback for apps without a DBus menu (Spotify, Chromium, Electron; needs
`gsettings set org.gnome.desktop.interface toolkit-accessibility true`, on by default, `[General] AtspiFallback=false`
turns it off; the a11y bus is probed first because libatspi aborts the process when it is unreachable)
are described below. `install.sh` runs the daemon as a systemd user service with `Restart=always`.

The HUD opens at the top-left corner of the focused window (below the titlebar), as wide as the window
(capped by `[General] MaxWidth=1000`, or set `Width=<percent of window>` in `~/.config/plasmahudrc`).

### How it works on Wayland
- **Helper applet** (`com.github.plasmahud.helper`, added to a panel by `install.sh`): KWin scripts
  can't see a window's appmenu address; libtaskmanager can. The applet pushes the active window's
  DBusMenu service/path to the daemon as JSON (`setActiveWindowJson`).
- **KWin script** (`kwin-plasma-hud-helper.js`): reports the active window's geometry and output, so
  rofi's layer-shell surface can be anchored at the window's corner.
- **Menus are only exported while someone owns `org.kde.kappmenuview`** (kded's appmenu module starts
  `com.canonical.AppMenu.Registrar` only then). The daemon owns it, so no Global Menu applet is needed.
  Side effect: Qt apps hide their in-window menubar (normal global-menu behaviour).
- **Firefox** needs `widget.gtk.global-menu.enabled` and `widget.gtk.global-menu.wayland.enabled` set to
  `true` (about:config or `user.js`). It rebuilds its whole menu tree with new ids on every
  `opened` event, so the HUD walks it with `AboutToShow` only.
- Apps without a DBus menu (Spotify, other Chromium/Electron apps, GTK apps without appmenu-gtk-module)
  go through **AT-SPI** in a separate helper process (libatspi isn't thread-safe next to the daemon's
  DBus main loop and crashed it; now a crash only ends that one HUD). Chromium only publishes its
  accessibility tree when asked. For the Spotify Flatpak:
  ```
  flatpak override --user --env=ACCESSIBILITY_ENABLED=1 com.spotify.Client
  echo --force-renderer-accessibility >> ~/.var/app/com.spotify.Client/config/spotify-flags.conf
  ```
  then restart Spotify.

### Testing without touching your desktop
`test/sandbox-test.sh firefox "New Window"` runs everything in a headless nested KWin on a private
DBus session bus with a fake rofi that picks the first matching entry. It prints the collected menu
and the window count before/after. `HUD_SHOT=/tmp/hud.png test/sandbox-test.sh kwrite` uses real rofi
and screenshots the nested session instead. `HUD_FILTER` pre-types a search, `HUD_GEOM="x y w h"` places the
window, and `HUD_URL` sets Firefox's page. In screenshot mode the apps get a throwaway config, keeping only
your rofi theme, `plasmahudrc` and `kdeglobals`. The screenshots above were made this way:
`HUD_URL=https://en.wikipedia.org/wiki/Head-up_display HUD_FILTER=zoom HUD_GEOM="40 30 1200 740" HUD_SHOT=screenshots/firefox.png test/sandbox-test.sh firefox`

---

Provides a way to run menubar commands through
[`rofi`](https://github.com/davatorium/rofi), much like the Unity 7
Heads-Up Display (HUD). `plasma-hud` was forked from [`mate-hud`](https://github.com/ubuntu-mate/mate-hud) which was based on
[`i3-hud-menu`](https://github.com/RafaelBocquet/i3-hud-menu). There's also a [`gnome-hud`](https://github.com/hardpixel/gnome-hud).

If you are interested in Unity's other feature, locally integrated menus in window titlebars, then you may want to check out the [Material KWin decoration](https://github.com/Zren/material-decoration) which has that feature.


## What is a HUD and why should I care?

A Heads-Up Display (HUD) allows you to search through an application's
appmenu. So if you're trying to find that single filter in Gimp but
can't remember which filter category it fits into or if you can't
recall if preferences sits under File, Edit or Tools on your favourite
browser, you can just search for it rather than hunting through the
menus.

## Install via Package Manager

* AUR: https://aur.archlinux.org/packages/plasma-hud-git/

## Install via GitHub

### Dependencies

#### apt (Kubuntu / KDE Neon)

```
sudo apt install rofi python3 python3-dbus python3-setproctitle python3-xlib gir1.2-gtk-3.0
sudo apt install appmenu-qt # Qt4
sudo apt install appmenu-gtk2-module appmenu-gtk3-module # Gtk2 / Gtk3
```
Or use `unity-gtk2-module unity-gtk3-module` for Gtk2 / Gtk3.

#### pacman (Arch)

```
pacman -S rofi python python-dbus python-setproctitle python-xlib python-gobject gobject-introspection
pacman -S appmenu-gtk-module
```

### Manual Install

* Either use the Global Menu widget, or add the App Menu button in to the titlebar.
* Download `plasma-hud`

```
git clone https://github.com/Zren/plasma-hud
cd plasma-hud
```

* Install files

```
sudo mkdir -p /usr/lib/plasma-hud
sudo cp usr/lib/plasma-hud/plasma-hud /usr/lib/plasma-hud/
sudo mkdir -p /etc/xdg/autostart
sudo cp etc/xdg/autostart/plasma-hud.desktop /etc/xdg/autostart/
```

* Either run the script in the terminal for plasma-hud to work in your current session. Or relog since it should now autostart the next time you login.

```
/usr/lib/plasma-hud/plasma-hud
```

* Run the following commands to bind the `Alt` keys. For Arch users, you will need `qt5-tools` installed to run `qdbus`.

```
kwriteconfig5 --file ~/.config/kwinrc --group ModifierOnlyShortcuts --key Alt "com.github.zren.PlasmaHUD,/PlasmaHUD,com.github.zren.PlasmaHUD,toggleHUD"
qdbus org.kde.KWin /KWin reconfigure
```

* If you wish to bind to a normal shortcut key like `Menu` or `Alt+F1` then create a new custom global shortcut in the System Settings.
    * System Settings > Shortcuts > Custom Shortcut
    * Edit > New > Global Shorcut > D-Bus Command
    * Trigger > Shortcut: `Menu`
    * Action > Remote application: `com.github.zren.PlasmaHUD`
    * Action > Remote object: `/PlasmaHUD`
    * Action > Function: `toggleHUD`
    * Action > Arguments: Leave it empty

### Manual Uninstall

* Run the following commands to unbind the `Alt` keys.

```
kwriteconfig5 --file ~/.config/kwinrc --group ModifierOnlyShortcuts --key Alt ""
qdbus org.kde.KWin /KWin reconfigure
```

* Uninstall files

```
sudo rm /usr/lib/plasma-hud/plasma-hud
sudo rm /etc/xdg/autostart/plasma-hud.desktop
```

## Settings

If you manally create `~/.config/plasmahudrc` you can change any of the following settings.

```
[General]
Matching=fuzzy
Sort=true
Lines=20

[Icons]
Enabled=true
Theme=breeze-dark

[Shortcuts]
Enabled=true

[Style]
Font=Sans 10
Title=::
Theme=breeze
# place any normal rofi theme in the folder /usr/share/plasma-hud
# The Theme argument must be the same as the theme filename without the .rasi extension.
# At runtime plasma-hud will inject the colors of the current desktop theme into the rasi theme.
# Possible injection values are `<BACKGROUND>`, `<FOREGROUND>`, `<BORDERS>`,
# `<VIEW_BACKGROUND>`, `<DECORATION_FOCUS>` and `<DECORATION_FOCUS_INACTIVE>`.

[Colors]
Background=#111111
Foreground=#eeeff0
SelectedBackground=#062d25
SelectedForeground=#1abc9c
Borders=#000000
ShortcutForeground=#888888
```

* `[General] Matching=fuzzy` can be either `fuzzy` matching or `normal` matching where it matches a keyword exactly. See `man rofi | grep "\-matching" -A20` for more info.

* `[Style] Title=::` will change the `HUD:` prompt text to `:::` which is roughly the width of an icon.

![](https://i.imgur.com/OrDieG2.png)

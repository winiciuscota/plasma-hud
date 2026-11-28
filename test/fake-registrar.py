#!/usr/bin/env python3
# Minimal com.canonical.AppMenu.Registrar so apps export their menus in the sandbox.
import dbus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
class Reg(dbus.service.Object):
    @dbus.service.method('com.canonical.AppMenu.Registrar', in_signature='uo', sender_keyword='s')
    def RegisterWindow(self, wid, path, s=None): pass
    @dbus.service.method('com.canonical.AppMenu.Registrar', in_signature='u')
    def UnregisterWindow(self, wid): pass
DBusGMainLoop(set_as_default=True); bus = dbus.SessionBus()
name = dbus.service.BusName('com.canonical.AppMenu.Registrar', bus)
Reg(bus, '/com/canonical/AppMenu/Registrar'); GLib.MainLoop().run()

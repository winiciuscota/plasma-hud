// Plasma 6 helper for plasma-hud on Wayland.
// KWin scripts can't see a window's appmenu service/path; libtaskmanager can
// (via plasma-window-management), so this invisible applet pushes the active
// window's info to the plasma-hud daemon over DBus whenever it changes.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.taskmanager as TaskManager
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root

    Plasmoid.status: PlasmaCore.Types.HiddenStatus
    preferredRepresentation: compactRepresentation
    compactRepresentation: Item {
        Layout.minimumWidth: 0
        Layout.maximumWidth: 0
        Layout.minimumHeight: 0
        Layout.maximumHeight: 0
    }

    TaskManager.TasksModel {
        id: tasksModel
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByScreen: false
        filterByVirtualDesktop: false
        filterByActivity: false
        onActiveTaskChanged: pushTimer.restart()
        // Apps often export their menu a moment after the window is activated.
        onDataChanged: (topLeft, bottomRight) => {
            const a = activeTask
            if (a.valid && a.row >= topLeft.row && a.row <= bottomRight.row)
                pushTimer.restart()
        }
    }

    DBus.DBusServiceWatcher {
        id: hudWatcher
        busType: DBus.BusType.Session
        watchedService: "com.github.zren.PlasmaHUD"
        onRegisteredChanged: if (registered) pushTimer.restart()
    }

    Timer {
        id: pushTimer
        interval: 50
        onTriggered: root.push()
    }

    function role(idx, r) {
        const v = tasksModel.data(idx, r)
        return v === undefined || v === null ? "" : String(v)
    }

    function push() {
        if (!hudWatcher.registered)
            return
        const idx = tasksModel.activeTask
        if (!idx.valid)
            return
        const R = TaskManager.AbstractTasksModel
        const ids = tasksModel.data(idx, R.WinIdList)
        const info = {
            winId: ids && ids.length ? String(ids[0]) : "",
            title: role(idx, Qt.DisplayRole),
            appPid: role(idx, R.AppPid),
            appName: role(idx, R.AppName),
            appId: role(idx, R.AppId),
            genericName: role(idx, R.GenericName),
            applicationMenuServiceName: role(idx, R.ApplicationMenuServiceName),
            applicationMenuObjectPath: role(idx, R.ApplicationMenuObjectPath)
        }
        DBus.SessionBus.asyncCall({
            service: "com.github.zren.PlasmaHUD",
            path: "/PlasmaHUD",
            iface: "com.github.zren.PlasmaHUD",
            member: "setActiveWindowJson",
            arguments: [JSON.stringify(info)]
        })
    }
}

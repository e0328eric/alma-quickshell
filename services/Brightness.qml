pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// The brightness of every monitor, from 0 to 1.
//
// A laptop's own screen has a backlight that can be changed. Other monitors are
// darkened by a window on top of everything instead, see Shade.qml.
Singleton {
    id: root

    readonly property var options: Config.brightness
    // A black screen would be hard to bring back.
    readonly property real lowest: 0.05
    // Set while a slider is on screen, so that the dark window exists before it is needed.
    property bool adjusting: false

    function hasBacklight(monitor) {
        return _device !== "" && /^(eDP|LVDS|DSI)-/.test(monitor)
    }

    function levelOf(monitor) {
        if (hasBacklight(monitor)) return _backlight
        const id = Monitors.idOf(monitor)
        return _unsaved[id] ?? options.monitors[id] ?? 1
    }

    // How dark the window on top is.
    function shadeOf(monitor) {
        return hasBacklight(monitor) ? 0 : (1 - levelOf(monitor)) * 0.8
    }

    function set(monitor, level) {
        const to = Math.max(lowest, Math.min(Math.round(level * 100) / 100, 1))
        if (hasBacklight(monitor)) {
            _backlight = to
            _write()
        } else {
            _unsaved = Object.assign({}, _unsaved, { [Monitors.idOf(monitor)]: to })
            save.restart()
        }
    }

    // Levels that are not in settings.json yet. Dragging a slider changes them often.
    property var _unsaved: ({})

    Timer {
        id: save
        interval: 500
        onTriggered: {
            root.options.monitors = Object.assign({}, root.options.monitors, root._unsaved)
            root._unsaved = {}
        }
    }

    // For keys: changes the monitor in use, or all of them.
    function change(steps) {
        Workspaces.withActive(active => {
            refresh()
            const level = levelOf(active) + steps * options.step / 100
            for (const screen of Quickshell.screens)
                if (options.together || screen.name === active) set(screen.name, level)
            if (options.popup) Ui.showLevel(active, "display-brightness", levelOf(active))
        })
    }

    // Reads the backlight again. Something else may have changed it.
    function refresh() {
        if (_device === "" || writer.running) return
        file.reload()
        file.waitForJob()
        _backlight = Number(file.text()) / _max
    }

    // Backlight

    property string _device: ""
    property int _max: 1
    property real _backlight: 1

    // The kernel recommends this order when there are several.
    Process {
        running: true
        command: ["sh", "-c", `cd /sys/class/backlight && for type in firmware platform raw; do
            for d in *; do [ "$(cat "$d/type")" = $type ] && echo "$d $(cat "$d/max_brightness")" && exit; done
        done`]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = text.trim().split(" ")
                if (found.length !== 2) return
                root._max = Number(found[1])
                root._device = found[0]
                root.refresh()
            }
        }
    }

    FileView {
        id: file
        path: root._device === "" ? "" : `/sys/class/backlight/${root._device}/brightness`
        blockLoading: true
    }

    // The login manager may write the file, other programs may not.
    function _write() {
        if (writer.running) {
            writer.again = true
            return
        }
        writer.command = ["gdbus", "call", "--system", "--dest", "org.freedesktop.login1",
            "--object-path", "/org/freedesktop/login1/session/auto",
            "--method", "org.freedesktop.login1.Session.SetBrightness",
            "backlight", _device, `${Math.max(1, Math.round(_backlight * _max))}`]
        writer.running = true
    }

    Process {
        id: writer
        property bool again: false
        stdout: StdioCollector {}
        onExited: code => {
            if (again) {
                again = false
                root._write()
            } else if (code !== 0) {
                root.refresh()
            }
        }
    }
}

pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Mango's numbered workspaces (it calls them tags). Every monitor has its own set.
Singleton {
    id: root

    // Monitor name -> list of { index, is_active, is_urgent, layout, client_count }
    property var byMonitor: ({})

    function show(monitor, index) {
        Quickshell.execDetached(["mmsg", "dispatch", `viewcrossmon,${index},${monitor}`])
    }

    // How the visible workspace arranges its windows, as mango's short name.
    function layoutOn(monitor) {
        return byMonitor[monitor]?.find(t => t.is_active)?.layout ?? ""
    }

    // Calls back with the name of the monitor in use.
    function withActive(callback) {
        _waiting.push(callback)
        focused.running = true
    }

    property var _waiting: []

    Process {
        id: focused
        command: ["mmsg", "get", "all-monitors"]
        stdout: StdioCollector { id: monitorList }
        onExited: code => {
            const monitors = code === 0 ? JSON.parse(monitorList.text).monitors : []
            const active = monitors.find(m => m.active)?.name ?? Quickshell.screens[0]?.name ?? ""
            for (const callback of root._waiting.splice(0)) callback(active)
        }
    }

    // Prints the full state once, then again after every change.
    Process {
        id: watcher
        running: true
        command: ["mmsg", "watch", "all-tags"]
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() === "") return
                const state = {}
                for (const m of JSON.parse(line).all_tags) state[m.monitor] = m.tags
                root.byMonitor = state
            }
        }
        onExited: restart.start()
    }

    Timer {
        id: restart
        interval: 1000
        onTriggered: watcher.running = true
    }
}

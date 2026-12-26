pragma Singleton
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell

// Knows which pictures there are and which monitor shows which one.
Singleton {
    id: root

    readonly property var options: Config.wallpaper
    readonly property string thumbnailDir: Quickshell.cachePath("thumbnails")

    // Pictures in the chosen folder: { path, name, thumbnail }
    property var files: []

    // Empty until the monitor has been identified.
    function pathFor(monitor) {
        const id = Monitors.idOf(monitor)
        return id === "" ? "" : options.monitors[id] ?? options.path
    }

    // Without a monitor, the picture goes on all of them.
    function set(path, monitor) {
        if (monitor) {
            options.monitors = Object.assign({}, options.monitors, { [Monitors.idOf(monitor)]: path })
        } else {
            options.monitors = {}
            options.path = path
        }
        // Give a picture chosen by hand its full time.
        if (rotation.running) rotation.restart()
    }

    // Move on to another picture. Monitors with their own picture get their own next one.
    function next() {
        const paths = files.map(f => f.path)
        if (paths.length < 2) return
        const after = current => {
            if (options.order === "name")
                return paths[(paths.indexOf(current) + 1) % paths.length]
            const others = paths.filter(p => p !== current)
            return others[Math.floor(Math.random() * others.length)]
        }
        const monitors = {}
        for (const name in options.monitors) monitors[name] = after(options.monitors[name])
        options.monitors = monitors
        options.path = after(options.path)
        if (rotation.running) rotation.restart()
    }

    function toUrl(path) {
        return path === "" ? "" : "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    readonly property string _dir: options.folder.trim()
        .replace(/^~(?=\/|$)/, Quickshell.env("HOME")).replace(/(.)\/+$/, "$1")

    function _list() {
        const list = []
        for (let i = 0; i < folder.count; i++) {
            const path = folder.get(i, "filePath")
            // Qt lists the current directory when the folder does not exist.
            if (path.slice(0, path.lastIndexOf("/")) !== _dir) continue
            // A changed file gets a new thumbnail.
            const version = path + folder.get(i, "fileModified").getTime() + folder.get(i, "fileSize")
            list.push({
                path: path,
                name: folder.get(i, "fileName"),
                thumbnail: `${thumbnailDir}/${Qt.md5(version)}.jpg`
            })
        }
        files = list
    }

    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", thumbnailDir])

    FolderListModel {
        id: folder
        folder: root.toUrl(root._dir)
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.avif", "*.bmp", "*.svg"]
        caseSensitive: false
        showDirs: false
        onCountChanged: Qt.callLater(root._list)
        onStatusChanged: Qt.callLater(root._list)
    }

    Timer {
        id: rotation
        interval: Math.max(1000, root.options.changeEvery * 60000)
        running: root.options.changeEvery > 0
        repeat: true
        onTriggered: root.next()
    }
}

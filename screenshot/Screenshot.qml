import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.common
import qs.services

// Takes screenshots, at once or after choosing an area, a window or a monitor.
//
// The monitors are captured first and shown as still pictures, so that menus and videos
// stay as they were while choosing.
Scope {
    id: root

    readonly property string folder: Quickshell.env("HOME") + "/Pictures/Screenshots"

    // "area", "window", "monitor" or "full". Empty when no screenshot is being taken.
    property string mode: ""
    // While choosing. The picture is taken once this is false.
    property bool choosing: false
    // The monitor in use. It has the buttons and the keyboard.
    property string home: ""
    // What to take: a part of this monitor.
    property string monitor: ""
    property rect area
    // It was clicked, so pointing at something else doesn't change it.
    property bool picked: false
    // Mango draws the pointer into the picture when it has no hardware cursors, so capturing
    // waits until the pointer is over one of these windows and hidden.
    property bool pointerHidden: false
    property bool copying: true
    property bool saving: true
    // The open windows, topmost first.
    property var windows: []

    // "window", "monitor" and "full" are taken at once, "area" lets the user choose.
    function take(what) {
        if (mode !== "" || finder.running) return
        finder.wanted = what
        finder.running = true
    }

    function _start(what, name) {
        if (mode !== "" || !Quickshell.screens.some(s => s.name === name)) return
        home = name
        copying = saving = true
        pointerHidden = false
        choosing = what === "area"
        if (what === "window") pickWindow(windows[0])
        else if (what === "area") pickWindow(null)
        else pickMonitor(name)
        if (choosing || monitor !== "") mode = what
    }

    function capture() { pointerHidden = true }

    // One of the buttons.
    function choose(what) {
        mode = what
        picked = false
        if (what === "monitor") pickMonitor(home)
        else pickWindow(null)
    }

    function pickMonitor(name) {
        const screen = Quickshell.screens.find(s => s.name === name)
        monitor = name
        area = Qt.rect(0, 0, screen.width, screen.height)
    }

    // Picks nothing when there is no window.
    function pickWindow(window) {
        const screen = Quickshell.screens.find(s => s.name === window?.monitor)
        monitor = screen?.name ?? ""
        area = screen ? Qt.rect(window.x - screen.x, window.y - screen.y, window.width, window.height) : Qt.rect(0, 0, 0, 0)
    }

    function finish(copy, save) {
        if (monitor === "") return
        copying = copy
        saving = save
        choosing = false
    }

    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", folder])

    Process {
        id: finder
        property string wanted
        command: ["mmsg", "get", wanted === "window" ? "focusing-client" : "all-clients"]
        stdout: StdioCollector { id: found }
        onExited: code => {
            const level = w => w.is_overlay ? 4 : w.is_fullscreen ? 3 : w.is_floating ? 2 : w.is_maximized ? 1 : 0
            const answer = code === 0 ? JSON.parse(found.text) : {}
            root.windows = (answer.clients ?? [answer]).filter(w => w.is_visible)
                .sort((a, b) => level(b) - level(a) || b.is_focused - a.is_focused)
            Workspaces.withActive(name => root._start(wanted, name))
        }
    }

    // In case the pointer is nowhere.
    Timer {
        interval: 500
        running: root.mode !== ""
        onTriggered: root.capture()
    }

    Variants {
        model: root.mode === "" ? [] : Quickshell.screens

        PanelWindow {
            id: view

            required property ShellScreen modelData

            // The monitors in the picture, and the part of them to keep. Coordinates start
            // at the corner of this monitor.
            readonly property bool needed: root.choosing || root.monitor === modelData.name
            readonly property var sources: !needed ? [] : root.mode === "full" ? Quickshell.screens : [modelData]
            readonly property rect part: {
                if (!needed || !root.choosing && root.mode !== "full") return area
                const left = Math.min(...sources.map(s => s.x)), top = Math.min(...sources.map(s => s.y))
                return Qt.rect(left - modelData.x, top - modelData.y,
                    Math.max(...sources.map(s => s.x + s.width)) - left,
                    Math.max(...sources.map(s => s.y + s.height)) - top)
            }

            // What is chosen, kept on this monitor and made of whole pixels.
            readonly property rect area: {
                if (root.monitor !== modelData.name) return Qt.rect(0, 0, 0, 0)
                const snap = (v, most, density) => Math.round(Math.max(0, Math.min(v, most)) * density) / density
                const x = [root.area.x, root.area.x + root.area.width].map(v => snap(v, modelData.width, density.width))
                const y = [root.area.y, root.area.y + root.area.height].map(v => snap(v, modelData.height, density.height))
                return Qt.rect(Math.min(...x), Math.min(...y), Math.abs(x[1] - x[0]), Math.abs(y[1] - y[0]))
            }

            readonly property bool ready: needed && sources.every((s, i) => i < frames.count && frames.itemAt(i).hasContent)
            readonly property bool decided: ready && !root.choosing
            // Pixels per unit. The sharpest monitor decides when there are several.
            readonly property size density: !ready ? Qt.size(1, 1) : Qt.size(
                Math.max(...sources.map((s, i) => frames.itemAt(i).sourceSize.width / s.width)),
                Math.max(...sources.map((s, i) => frames.itemAt(i).sourceSize.height / s.height)))

            function save() {
                const started = picture.width >= 1 && picture.height >= 1 && picture.grabToImage(result => {
                    const time = Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss-zzz")
                    const temporary = Quickshell.env("XDG_RUNTIME_DIR")
                    // Making a PNG of several monitors takes seconds, in which the shell would
                    // not respond. A plain picture is quick, and ffmpeg does the rest.
                    const plain = `${temporary}/Screenshot_${time}.bmp`
                    const png = `${root.saving ? root.folder : temporary}/Screenshot_${time}.png`
                    if (result.saveToFile(plain))
                        Quickshell.execDetached(["sh", "-c", `
                            ffmpeg -nostdin -v error -i "$1" -frames:v 1 -compression_level 1 -pred paeth "$2" &&
                                ${root.copying ? 'wl-copy --type image/png < "$2"' : "true"}
                            rm -f "$1" ${root.saving ? "" : '"$2"'}`, "sh", plain, png])
                    else console.error("Couldn't save", plain)
                    flash.start()
                })
                if (!started) root.mode = ""
            }

            // Later, because `density` and `part` change at the same time.
            onDecidedChanged: if (decided) Qt.callLater(save)

            screen: modelData
            anchors {
                left: true
                right: true
                top: true
                bottom: true
            }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "alma-screenshot"
            // Taking the keyboard closes menus, so wait until they are in the picture.
            WlrLayershell.keyboardFocus: ready && root.choosing && modelData.name === root.home
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            // Never leave an invisible window in the way.
            Timer {
                interval: 3000
                running: view.needed && !view.ready
                onTriggered: {
                    console.error("Couldn't capture", view.modelData.name)
                    root.mode = ""
                }
            }

            // Saving gives this one pixel for each pixel of the monitor, so it can be larger
            // or smaller than what it shows. `transform` only matters on the screen.
            Item {
                id: picture

                readonly property real xScale: view.density.width / view.devicePixelRatio
                readonly property real yScale: view.density.height / view.devicePixelRatio

                x: view.part.x
                y: view.part.y
                width: Math.round(view.part.width * view.density.width) / view.devicePixelRatio
                height: Math.round(view.part.height * view.density.height) / view.devicePixelRatio
                clip: true
                transform: Scale {
                    xScale: 1 / picture.xScale
                    yScale: 1 / picture.yScale
                }

                Repeater {
                    id: frames
                    model: view.sources

                    ScreencopyView {
                        required property ShellScreen modelData
                        x: (modelData.x - view.modelData.x - view.part.x) * picture.xScale
                        y: (modelData.y - view.modelData.y - view.part.y) * picture.yScale
                        width: modelData.width * picture.xScale
                        height: modelData.height * picture.yScale
                        captureSource: root.pointerHidden ? modelData : null
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                visible: !view.ready
                hoverEnabled: true
                cursorShape: Qt.BlankCursor
                onEntered: Qt.callLater(root.capture) // after Qt has told mango
            }

            // Choosing. Ctrl+C copies, Ctrl+S saves, Escape or a right-click cancels.
            MouseArea {
                id: mouse

                // What dragging from here does: the edges of the area that move.
                property var grip: gripAt(-1, -1)
                // When the drag started.
                property point start
                property rect from
                property string oldMonitor
                property rect oldArea

                // Near an edge, that edge. Inside the area, all of them. Elsewhere, a new area.
                function gripAt(x, y) {
                    // -1 at the start, 1 at the end, 0 between them.
                    const side = (v, low, size) => {
                        const reach = Math.min(8, size / 3)
                        return v < low + reach ? -1 : v > low + size - reach ? 1 : 0
                    }
                    const a = view.area
                    if (a.width === 0 || x < a.x - 8 || x > a.x + a.width + 8 || y < a.y - 8 || y > a.y + a.height + 8)
                        return { "right": true, "bottom": true, "cursor": Qt.CrossCursor }
                    const h = side(x, a.x, a.width), v = side(y, a.y, a.height), all = h === 0 && v === 0
                    return {
                        "all": all,
                        "left": all || h < 0,
                        "right": all || h > 0,
                        "top": all || v < 0,
                        "bottom": all || v > 0,
                        "cursor": all ? Qt.SizeAllCursor : v === 0 ? Qt.SizeHorCursor : h === 0 ? Qt.SizeVerCursor
                            : h === v ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                    }
                }

                function drag(x, y) {
                    // Whole pixels, so that moving the area doesn't change its size.
                    let dx = Math.round((x - start.x) * view.density.width) / view.density.width
                    let dy = Math.round((y - start.y) * view.density.height) / view.density.height
                    if (grip.all) {
                        dx = Math.max(-from.x, Math.min(dx, width - from.x - from.width))
                        dy = Math.max(-from.y, Math.min(dy, height - from.y - from.height))
                    }
                    const left = from.x + (grip.left ? dx : 0), top = from.y + (grip.top ? dy : 0)
                    root.monitor = view.modelData.name
                    root.area = Qt.rect(left, top, from.x + from.width + (grip.right ? dx : 0) - left,
                        from.y + from.height + (grip.bottom ? dy : 0) - top)
                }

                function pick(x, y) {
                    if (root.mode === "monitor") root.pickMonitor(view.modelData.name)
                    else root.pickWindow(root.windows.find(w => {
                        const wx = x + view.modelData.x - w.x, wy = y + view.modelData.y - w.y
                        return w.monitor === view.modelData.name && wx >= 0 && wy >= 0 && wx < w.width && wy < w.height
                    }))
                }

                anchors.fill: parent
                enabled: view.ready && root.choosing
                visible: enabled
                focus: true
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: root.mode === "area" ? grip.cursor : Qt.ArrowCursor
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) root.mode = ""
                    else if (event.matches(StandardKey.Copy)) root.finish(true, false)
                    else if (event.matches(StandardKey.Save)) root.finish(false, true)
                }

                onPressed: event => {
                    if (event.button === Qt.RightButton) root.mode = ""
                    else if (root.mode === "area") {
                        grip = gripAt(event.x, event.y)
                        start = Qt.point(event.x, event.y)
                        from = grip.cursor === Qt.CrossCursor ? Qt.rect(event.x, event.y, 0, 0) : view.area
                        oldMonitor = root.monitor
                        oldArea = root.area
                    } else {
                        pick(event.x, event.y)
                        root.picked = root.monitor !== ""
                    }
                }
                onPositionChanged: event => {
                    if (root.mode !== "area") {
                        if (!root.picked) pick(event.x, event.y)
                    } else if (pressed) drag(event.x, event.y)
                    else grip = gripAt(event.x, event.y)
                }
                // A click without dragging is not an area.
                onReleased: {
                    if (root.mode !== "area" || view.area.width >= 3 && view.area.height >= 3) return
                    root.monitor = oldMonitor
                    root.area = oldArea
                }

                // Darkens everything around what is chosen.
                Rectangle {
                    x: view.area.x - border.width
                    y: view.area.y - border.width
                    width: view.area.width + 2 * border.width
                    height: view.area.height + 2 * border.width
                    color: "transparent"
                    border.width: 10000
                    border.color: "#80000000"
                }
                Rectangle {
                    id: frame
                    x: view.area.x - 1
                    y: view.area.y - 1
                    width: view.area.width + 2
                    height: view.area.height + 2
                    visible: view.area.width > 0
                    color: "transparent"
                    border.color: Theme.accent

                    Repeater {
                        model: root.mode === "area" ? [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1]] : []

                        Rectangle {
                            required property var modelData
                            x: Math.round(modelData[0] * frame.width - width / 2)
                            y: Math.round(modelData[1] * frame.height - height / 2)
                            width: 8
                            height: 8
                            radius: 4
                            color: Theme.accent
                        }
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 16
                    width: buttons.width + 8
                    height: buttons.height + 8
                    visible: view.modelData.name === root.home && !mouse.pressed
                    radius: Theme.radius + 4
                    color: Theme.background
                    border.color: Theme.line

                    HoverHandler { cursorShape: Qt.ArrowCursor }

                    Row {
                        id: buttons
                        anchors.centerIn: parent
                        spacing: 4

                        Repeater {
                            model: ["Area", "Window", "Monitor"]

                            TextButton {
                                required property string modelData
                                text: modelData
                                primary: root.mode === modelData.toLowerCase()
                                focusPolicy: Qt.NoFocus
                                onClicked: root.choose(modelData.toLowerCase())
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - height - 16
                    width: keys.width + 32
                    height: Theme.controlHeight
                    visible: view.modelData.name === root.home && !mouse.pressed
                    radius: Theme.radius + 4
                    color: Theme.background
                    border.color: Theme.line

                    Text {
                        id: keys
                        anchors.centerIn: parent
                        text: "Ctrl+C  Copy      Ctrl+S  Save      Esc  Cancel"
                        color: Theme.text
                        font.pixelSize: Theme.fontNormal
                    }
                }
            }

            // Shows what was taken, once it is.
            Rectangle {
                x: view.part.x
                y: view.part.y
                width: view.part.width
                height: view.part.height
                color: "black"
                opacity: 0

                NumberAnimation on opacity {
                    id: flash
                    running: false
                    from: 0.5
                    to: 0
                    duration: 250
                    onFinished: root.mode = ""
                }
            }
        }
    }
}

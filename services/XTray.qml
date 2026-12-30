pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Background apps that Quickshell's SystemTray doesn't know about: Windows apps in Wine,
// and old X11 apps. The work is done by xtray.c, which needs a C compiler and the headers
// of libX11, libXext, libXcomposite, libXdamage and libXfixes.
Singleton {
    id: root

    readonly property var icons: [...found.instances]

    function click(window, button, x, y) {
        const number = { [Qt.LeftButton]: 1, [Qt.MiddleButton]: 2, [Qt.RightButton]: 3 }[button]
        helper.write(`click ${window} ${number} ${Math.round(x)} ${Math.round(y)}\n`)
    }

    // The menu of one of these apps is open. They don't notice clicks outside of X windows,
    // so tell them with leaveMenu.
    property bool menuOpen: false

    function leaveMenu(x, y) { helper.write(`leave ${Math.round(x)} ${Math.round(y)}\n`) }

    // Window -> { icon, title }
    property var _found: ({})

    Variants {
        id: found
        model: Object.keys(root._found)

        XTrayIcon {
            // Wine doesn't tell which app an icon belongs to.
            title: root._found[modelData]?.title || "Windows app"
            icon: root._found[modelData]?.icon ?? ""
        }
    }

    // Compiled the first time, and again after a change.
    Process {
        id: helper
        running: true
        stdinEnabled: true
        command: ["sh", "-c", `
            if ! [ "$2" -nt "$1" ]; then
                mkdir -p "\${2%/*}" && cc -O2 -o "$2.new" "$1" \
                    -lX11 -lXext -lXcomposite -lXdamage -lXfixes && mv "$2.new" "$2" || exit 2
            fi
            exec "$2"
        `, "sh", Quickshell.shellPath("services/xtray.c"), Quickshell.cachePath("xtray")]
        stdout: SplitParser {
            onRead: line => {
                const [what, window, icon, title] = line.split("\t")
                if (what === "menu") {
                    root.menuOpen = window === "open"
                    return
                }
                const next = Object.assign({}, root._found)
                if (what === "icon") next[window] = { icon, title }
                else delete next[window]
                root._found = next
            }
        }
        stderr: SplitParser { onRead: line => console.warn("xtray:", line) }
        onExited: code => {
            root._found = {}
            root.menuOpen = false
            // The X server quit or isn't there yet. After any other problem, trying again
            // would not help.
            if (code === 1) retry.start()
        }
    }

    Timer {
        id: retry
        interval: 5000
        onTriggered: helper.running = true
    }
}

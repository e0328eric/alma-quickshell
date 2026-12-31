pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Settings that survive a restart, kept in ~/.config/alma-quickshell/settings.json.
// Assigning to one saves it, and editing the file by hand applies right away.
//
// To store options for a new page, add another JsonObject here.
Singleton {
    readonly property alias wallpaper: options.wallpaper
    readonly property alias displays: options.displays
    readonly property alias launcher: options.launcher
    readonly property alias lock: options.lock
    readonly property alias sound: options.sound
    readonly property alias brightness: options.brightness
    readonly property alias tray: options.tray

    // Several settings often change together. Write them once.
    Timer {
        id: save
        interval: 50
        onTriggered: file.writeAdapter()
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/alma-quickshell/settings.json"
        blockLoading: true
        watchChanges: true
        printErrors: false // it does not exist the first time
        onLoadFailed: e => { if (e === FileViewError.FileNotFound) save.restart() }
        // While a save is waiting, the file is older than the settings in memory.
        onFileChanged: if (!save.running) reload()
        onAdapterUpdated: save.restart()
        // Watching only starts with a file that exists.
        onSaved: if (!loaded) reload()
        onSaveFailed: e => console.error("Couldn't save settings.json:", FileViewError.toString(e))

        JsonAdapter {
            id: options

            property JsonObject wallpaper: JsonObject {
                property string folder: "~/Pictures/Wallpapers"
                // The picture for every monitor without its own entry in `monitors`,
                // which goes by monitor and not by port.
                property string path: ""
                property var monitors: ({})
                // crop, fit, stretch, center or tile
                property string fill: "crop"
                // none, fade, wipe or circle
                property string transition: "fade"
                // Minutes between automatic changes. 0 turns them off.
                property real changeEvery: 0
                // random or name
                property string order: "random"
            }

            property JsonObject displays: JsonObject {
                // One entry for each set of monitors that has been used together:
                // { monitors: [{ id, enabled, width, height, ... }] }
                property var setups: []
            }

            property JsonObject launcher: JsonObject {
                property JsonObject apps: JsonObject {
                    property bool enabled: true
                    // "hide" leaves out the apps in `list`, "only" leaves out the rest.
                    property string mode: "hide"
                    property var list: []
                }

                property JsonObject files: JsonObject {
                    property bool enabled: true
                    // Files and folders that start with a dot.
                    property bool hidden: false
                    // How many to show among the other results.
                    property int shown: 6
                    property var folders: ["~"]
                    // Names, patterns such as *.o, or full paths.
                    property var skip: ["node_modules", "__pycache__"]
                    // Opens folders. Empty means the system's choice.
                    property string folderApp: ""
                }

                property JsonObject web: JsonObject {
                    property bool enabled: true
                    // The keyword of the site that is offered for every search.
                    property string engine: "g"
                    property var sites: [
                        { keyword: "g", name: "Google", url: "https://www.google.com/search?q={query}" },
                        { keyword: "n", name: "Naver", url: "https://search.naver.com/search.naver?query={query}" },
                        { keyword: "ddg", name: "DuckDuckGo", url: "https://duckduckgo.com/?q={query}" },
                        { keyword: "yt", name: "YouTube", url: "https://www.youtube.com/results?search_query={query}" },
                        { keyword: "wiki", name: "Wikipedia", url: "https://en.wikipedia.org/w/index.php?search={query}" },
                        { keyword: "gh", name: "GitHub", url: "https://github.com/search?q={query}" }
                    ]
                }

                property bool calculator: true
                // Lines that start with > run in the terminal.
                property bool commands: true
                property string terminal: "kitty"
            }

            property JsonObject lock: JsonObject {
                // Minutes without input. 0 turns them off.
                property real after: 0
                property real afterOnBattery: 0
                property real suspend: 0
                property real suspendOnBattery: 0
                property real screensOff: 0
                property bool beforeSleep: false
                // wallpaper, picture or plain
                property string background: "wallpaper"
                property string picture: ""
                property bool blur: true
                // How much darker the background gets, in percent.
                property int dim: 40
                // 24 or 12
                property string clock: "24"
                property bool date: true
            }

            property JsonObject sound: JsonObject {
                // Percent per key press.
                property int step: 5
                property bool over100: false
                property bool popup: true
            }

            property JsonObject tray: JsonObject {
                // Keeps background apps behind an arrow.
                property bool grouped: true
            }

            property JsonObject brightness: JsonObject {
                property int step: 5
                // Keys change every monitor, not only the one in use.
                property bool together: false
                property bool popup: true
                // Levels of the monitors without a backlight, by monitor and not by port.
                property var monitors: ({})
            }
        }
    }
}

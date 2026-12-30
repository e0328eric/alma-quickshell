// Where the icons of the bar come from, and those that apps ask for by name. Read when the
// shell starts.
//@ pragma IconTheme Adwaita
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.background
import qs.bar
import qs.common
import qs.launcher
import qs.lock
import qs.screenshot
import qs.services
import qs.settings

ShellRoot {
    // One wallpaper window per monitor.
    Variants {
        model: Quickshell.screens
        Wallpaper {}
    }

    // One bar per monitor. Bars appear and disappear as monitors do.
    Variants {
        model: Quickshell.screens
        Bar {}
    }

    // Below the menus of old background apps, to close them with a click anywhere else.
    Variants {
        model: XTray.menuOpen ? Quickshell.screens : []

        PanelWindow {
            required property ShellScreen modelData

            screen: modelData
            anchors {
                left: true
                right: true
                top: true
                bottom: true
            }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "alma-menu"

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: event => XTray.leaveMenu(modelData.x + event.x, modelData.y + event.y)
            }
        }
    }

    LazyLoader {
        active: Ui.settingsOpen
        SettingsWindow {}
    }

    Variants {
        model: Ui.launcherOn === "" ? [] : Quickshell.screens
        Launcher {}
    }

    // qs ipc -p <this folder> call launcher toggle
    IpcHandler {
        target: "launcher"
        function toggle(): void { Search.toggle() }
    }

    LockScreen {}

    LevelPopup {}

    // Darkens the monitors that have no backlight of their own.
    Variants {
        model: Quickshell.screens.filter(s => Brightness.shadeOf(s.name) > 0
            || Brightness.adjusting && !Brightness.hasBacklight(s.name))

        PanelWindow {
            required property ShellScreen modelData

            screen: modelData
            anchors {
                left: true
                right: true
                top: true
                bottom: true
            }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            mask: Region {} // clicks go through
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "alma-shade"

            Shade {}
        }
    }

    // Quickshell doesn't answer "qs ipc" while its "Config reloaded" notice is open, so
    // key bindings would do nothing. The notice about errors still appears.
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
    }

    // qs ipc -p <this folder> call lock lock
    IpcHandler {
        target: "lock"
        function lock(): void { Lock.lock() }
    }

    Screenshot { id: screenshot }

    // qs ipc -p <this folder> call screenshot area
    // "area" can be switched to a window or a monitor. The others are taken at once.
    IpcHandler {
        target: "screenshot"
        function area(): void { screenshot.take("area") }
        function window(): void { screenshot.take("window") }
        function monitor(): void { screenshot.take("monitor") }
        function full(): void { screenshot.take("full") }
    }

    // qs ipc -p <this folder> call volume up
    IpcHandler {
        target: "volume"
        function up(): void { Sound.change(1) }
        function down(): void { Sound.change(-1) }
        function mute(): void { Sound.toggleMute(Sound.output) }
        function muteMicrophone(): void { Sound.toggleMute(Sound.input) }
    }

    IpcHandler {
        target: "brightness"
        function up(): void { Brightness.change(1) }
        function down(): void { Brightness.change(-1) }
    }

    IpcHandler {
        target: "media"
        function playPause(): void { if (Sound.player?.canTogglePlaying) Sound.player.togglePlaying() }
        function next(): void { if (Sound.player?.canGoNext) Sound.player.next() }
        function previous(): void { if (Sound.player?.canGoPrevious) Sound.player.previous() }
    }

    // Lets a key binding open the settings: qs ipc -p <this folder> call settings toggle
    IpcHandler {
        target: "settings"
        function toggle(): void { Ui.settingsOpen = !Ui.settingsOpen }
    }

    // qs ipc -p <this folder> call wallpaper next
    IpcHandler {
        target: "wallpaper"
        function next(): void { Wallpapers.next() }
        function set(path: string): void { Wallpapers.set(path, "") }
    }
}

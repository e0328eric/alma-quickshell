import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.services

// The wallpaper of one monitor, behind every window.
PanelWindow {
    id: window

    required property var modelData
    readonly property string wanted: Wallpapers.toUrl(Wallpapers.pathFor(modelData.name))

    // Two pictures take turns. The new one loads out of sight and is revealed over
    // the old one once it is ready.
    property WallpaperPicture front: first
    readonly property WallpaperPicture back: front === first ? second : first

    screen: modelData
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    color: Theme.sunken
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "alma-wallpaper"
    // Let clicks through to the desktop.
    mask: Region {}

    function load() {
        // Cut a running transition short.
        reveal.stop()
        front.shown = 1
        if (front.url === wanted) {
            back.url = ""
            return
        }
        if (wanted === "") {
            front.url = ""
            return
        }
        back.shown = 0
        back.url = wanted
        // Already decoded, for example when another monitor shows it.
        if (back.ready) swap()
    }

    function swap() {
        const hadPicture = front.ready
        front = back
        if (hadPicture && Config.wallpaper.transition !== "none") {
            reveal.start()
        } else {
            front.shown = 1
            back.url = ""
        }
    }

    onWantedChanged: load()
    Component.onCompleted: load()

    WallpaperPicture {
        id: first
        anchors.fill: parent
        z: window.front === this ? 1 : 0
        pixelRatio: window.devicePixelRatio
        onLoaded: if (window.back === this) window.swap()
    }

    WallpaperPicture {
        id: second
        anchors.fill: parent
        z: window.front === this ? 1 : 0
        pixelRatio: window.devicePixelRatio
        onLoaded: if (window.back === this) window.swap()
    }

    NumberAnimation {
        id: reveal
        target: window.front
        property: "shown"
        from: 0
        to: 1
        duration: 900
        easing.type: Easing.InOutCubic
        // Frees the old picture.
        onFinished: window.back.url = ""
    }
}

import QtQuick
import Quickshell.Widgets
import qs.services

// One picture filling the monitor. `shown` goes from 0 to 1 to reveal it.
Item {
    id: root

    property string url: ""
    property real shown: 0
    property real pixelRatio: 1
    readonly property bool ready: image.status === Image.Ready
    signal loaded()

    readonly property string fill: Config.wallpaper.fill
    readonly property string transition: shown < 1 ? Config.wallpaper.transition : "none"
    readonly property real diameter: shown * Math.hypot(width, height)

    visible: shown > 0
    opacity: transition === "fade" ? shown : 1

    // The visible part of the picture: a growing strip, a growing circle, or all of it.
    ClippingRectangle {
        id: opening
        x: root.transition === "circle" ? (root.width - width) / 2 : 0
        y: root.transition === "circle" ? (root.height - height) / 2 : 0
        width: root.transition === "circle" ? root.diameter
            : root.transition === "wipe" ? root.width * root.shown : root.width
        height: root.transition === "circle" ? root.diameter : root.height
        radius: root.transition === "circle" ? root.diameter / 2 : 0
        color: "transparent"

        Image {
            id: image
            x: -opening.x
            y: -opening.y
            width: root.width
            height: root.height
            source: root.url
            asynchronous: true
            // Pictures are often much larger than the monitor. Shrink them while
            // loading, unless the mode shows them at their own size.
            sourceSize: root.fill === "crop" || root.fill === "fit"
                ? Qt.size(root.width * root.pixelRatio, root.height * root.pixelRatio) : undefined
            fillMode: ({
                crop: Image.PreserveAspectCrop,
                fit: Image.PreserveAspectFit,
                stretch: Image.Stretch,
                center: Image.Pad,
                tile: Image.Tile
            })[root.fill] ?? Image.PreserveAspectCrop
            onStatusChanged: if (status === Image.Ready) root.loaded()
        }
    }
}

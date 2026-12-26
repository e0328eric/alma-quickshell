import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

ColumnLayout {
    id: page

    readonly property var monitors: Quickshell.screens.map(s => s.name).sort()
    // The monitor being changed. Empty means all of them.
    property string monitor: ""
    readonly property var options: Config.wallpaper

    spacing: 16

    RowLayout {
        spacing: 8

        Repeater {
            model: page.monitors.length > 1 ? ["", ...page.monitors] : []

            TextButton {
                required property string modelData
                text: modelData || "All monitors"
                primary: page.monitor === modelData
                onClicked: page.monitor = modelData
            }
        }

        Item { Layout.fillWidth: true }

        TextButton {
            text: "Next picture"
            enabled: Wallpapers.files.length > 1
            onClicked: Wallpapers.next()
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Theme.radius
        color: Theme.sunken

        GridView {
            id: grid
            anchors.fill: parent
            anchors.margins: 8
            anchors.rightMargin: 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.floor((width - 12) / 4)
            cellHeight: Math.round(cellWidth * 0.625)
            model: ScriptModel {
                values: Wallpapers.files
                objectProp: "thumbnail"
            }
            ScrollBar.vertical: ScrollBar {}

            delegate: WallpaperTile {
                width: grid.cellWidth
                height: grid.cellHeight
                shownOn: page.monitors.filter(m => Wallpapers.pathFor(m) === modelData.path)
                everywhere: shownOn.length === page.monitors.length
                selected: page.monitor === "" ? everywhere : shownOn.includes(page.monitor)
                onClicked: Wallpapers.set(modelData.path, page.monitor)
            }
        }

        Text {
            anchors.centerIn: parent
            visible: Wallpapers.files.length === 0
            text: "No pictures found. Check the folder below."
            color: Theme.muted
            font.pixelSize: Theme.fontNormal
        }
    }

    Field {
        label: "Folder"
        TextBox {
            Layout.fillWidth: true
            value: page.options.folder
            onEdited: v => page.options.folder = v
        }
    }

    RowLayout {
        spacing: 16

        Field {
            label: "Fill"
            Dropdown {
                Layout.fillWidth: true
                options: [
                    { label: "Crop to fill", value: "crop" },
                    { label: "Fit inside", value: "fit" },
                    { label: "Stretch", value: "stretch" },
                    { label: "Center", value: "center" },
                    { label: "Tile", value: "tile" }
                ]
                value: page.options.fill
                onPicked: v => page.options.fill = v
            }
        }

        Field {
            label: "Transition"
            Dropdown {
                Layout.fillWidth: true
                options: [
                    { label: "None", value: "none" },
                    { label: "Fade", value: "fade" },
                    { label: "Wipe", value: "wipe" },
                    { label: "Circle", value: "circle" }
                ]
                value: page.options.transition
                onPicked: v => page.options.transition = v
            }
        }

        Field {
            label: "Change automatically"
            Dropdown {
                Layout.fillWidth: true
                options: {
                    const list = [
                        { label: "Never", value: 0 },
                        { label: "Every 5 minutes", value: 5 },
                        { label: "Every 15 minutes", value: 15 },
                        { label: "Every 30 minutes", value: 30 },
                        { label: "Every hour", value: 60 },
                        { label: "Every day", value: 1440 }
                    ]
                    // A value typed into settings.json.
                    const now = page.options.changeEvery
                    if (!list.some(o => o.value === now))
                        list.push({ label: `Every ${now} minutes`, value: now })
                    return list
                }
                value: page.options.changeEvery
                onPicked: v => page.options.changeEvery = v
            }
        }

        Field {
            label: "Order"
            Dropdown {
                Layout.fillWidth: true
                options: [
                    { label: "Random", value: "random" },
                    { label: "By name", value: "name" }
                ]
                value: page.options.order
                onPicked: v => page.options.order = v
            }
        }
    }
}

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common

// The new level, shown for a moment after a volume or brightness key.
PanelWindow {
    id: root

    property string icon
    property real level

    Connections {
        target: Ui
        function onShowLevel(monitor, icon, level) {
            root.screen = Quickshell.screens.find(s => s.name === monitor) ?? root.screen
            root.icon = icon
            root.level = level
            root.visible = true
            hide.restart()
        }
    }

    Timer {
        id: hide
        interval: 1500
        onTriggered: root.visible = false
    }

    visible: false
    anchors.bottom: true
    margins.bottom: 80
    implicitWidth: 280
    implicitHeight: 48
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {} // clicks go through
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "alma-level"

    Rectangle {
        anchors.fill: parent
        radius: 24
        color: Theme.background
        border.color: Theme.line

        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 18
            text: root.icon
            color: Theme.text
            font.family: Theme.iconFont
            font.pixelSize: 20
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: 52
            width: 160
            height: 6
            radius: 3
            color: Theme.line

            Rectangle {
                width: parent.width * Math.min(root.level, 1)
                height: parent.height
                radius: 3
                color: root.level > 1 ? Theme.warning : Theme.accent
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: 18
            text: Math.round(root.level * 100)
            color: Theme.text
            font.pixelSize: Theme.fontNormal
        }
    }
}

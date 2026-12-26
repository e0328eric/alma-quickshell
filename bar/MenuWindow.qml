import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common

// A panel next to something in the bar, or next to something in another panel.
//
// This covers the whole monitor, so that a click anywhere else closes the panel. A
// PopupWindow would be simpler, but it turns blank when its size changes.
PanelWindow {
    id: root

    required property Item target
    property alias panel: panel
    default property alias content: panel.data

    function open() {
        const corner = target.mapToItem(null, target.width, target.height)
        panel.x = corner.x + 6
        panel.bottomEdge = corner.y
        visible = true
    }

    visible: false
    screen: target.QsWindow.window?.screen ?? null
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "alma-menu"

    // Clicks on the other monitors close it too.
    Variants {
        model: root.visible ? Quickshell.screens.filter(s => s !== root.screen) : []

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
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "alma-menu"

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: root.visible = false
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: root.visible = false
    }

    Rectangle {
        id: panel

        property real bottomEdge: 0

        // Level with the icon, but always on the screen.
        y: Math.max(8, Math.min(bottomEdge, root.height - 8) - height)
        radius: Theme.radius
        color: Theme.raised
        border.color: Theme.line

        // Clicks between the entries should not close it.
        MouseArea { anchors.fill: parent }
        Shade { radius: Theme.radius }
    }
}

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.common

// One open window. Click to focus it, click again to minimize it, middle-click to
// close it.
Item {
    id: root

    required property Toplevel modelData

    // modelData becomes null for a moment while a window closes.
    readonly property string appId: modelData?.appId ?? ""
    readonly property bool activated: modelData?.activated ?? false
    readonly property bool minimized: modelData?.minimized ?? false
    readonly property string iconPath: {
        DesktopEntries.applications.values // look again once the app list has loaded
        const entry = DesktopEntries.heuristicLookup(appId)
        return Quickshell.iconPath(entry?.icon || appId, true)
    }

    height: 40

    Rectangle {
        anchors.centerIn: parent
        width: 40
        height: 40
        radius: Theme.radius
        color: mouse.containsMouse ? Theme.hover
            : root.activated ? Theme.raised : "transparent"
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: 20
        radius: 1.5
        color: Theme.accent
        visible: root.activated
    }

    IconImage {
        anchors.centerIn: parent
        implicitSize: 26
        source: root.iconPath
        visible: root.iconPath !== ""
        opacity: root.minimized ? 0.45 : 1
    }

    // Stands in for apps without an icon. The only window of this shell is the
    // settings, so that one gets the gear.
    Text {
        readonly property bool isSettings: root.appId === "org.quickshell"

        anchors.centerIn: parent
        visible: root.iconPath === ""
        text: isSettings ? "\u{F0493}" : (root.appId || "?").charAt(0).toUpperCase()
        font.family: isSettings ? Theme.iconFont : Qt.application.font.family
        color: Theme.text
        opacity: root.minimized ? 0.45 : 1
        font.pixelSize: 18
        font.weight: Font.DemiBold
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: event => {
            const window = root.modelData
            if (event.button === Qt.MiddleButton) {
                window.close()
            } else if (window.activated) {
                window.minimized = true
            } else {
                window.minimized = false
                window.activate()
            }
        }
    }

    Timer {
        id: hoverDelay
        interval: 350
        running: mouse.containsMouse
    }

    PopupWindow {
        visible: mouse.containsMouse && !hoverDelay.running
        color: "transparent"
        implicitWidth: Math.min(Math.ceil(title.implicitWidth), 360) + 20
        implicitHeight: title.implicitHeight + 14
        anchor {
            item: root
            edges: Edges.Right
            gravity: Edges.Right
            margins.right: -6
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius
            color: Theme.raised
            border.color: Theme.line
        }
        Text {
            id: title
            anchors.fill: parent
            anchors.margins: 7
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            text: root.modelData?.title || root.appId
            color: Theme.text
            font.pixelSize: Theme.fontNormal
            elide: Text.ElideRight
        }
    }
}

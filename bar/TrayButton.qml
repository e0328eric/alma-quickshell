import QtQuick
import Quickshell.Services.SystemTray
import qs.common

// One background app. Left-click opens it, right-click shows its menu.
Item {
    id: root

    required property SystemTrayItem modelData

    property int size: Theme.barButton
    property int iconSize: 16
    // The app was opened, or its menu has closed.
    signal done()

    readonly property string name: modelData?.tooltipTitle || modelData?.title || modelData?.id || "?"
    width: size
    height: size

    Rectangle {
        anchors.fill: parent
        radius: 4
        color: mouse.containsMouse || menu.visible ? Theme.hover : "transparent"
    }

    AppIcon {
        id: picture
        anchors.centerIn: parent
        implicitSize: root.iconSize
        icon: root.modelData?.icon ?? ""
    }

    Text {
        anchors.centerIn: parent
        visible: picture.missing
        text: root.name.charAt(0).toUpperCase()
        color: Theme.text
        font.pixelSize: root.iconSize - 4
        font.weight: Font.DemiBold
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: event => {
            const item = root.modelData
            if (event.button === Qt.MiddleButton) item.secondaryActivate()
            else if (event.button === Qt.LeftButton && !item.onlyMenu) {
                item.activate()
                root.done()
            } else if (item.hasMenu) menu.open()
        }
        onWheel: event => root.modelData.scroll(event.angleDelta.y, false)
    }

    Tooltip {
        target: root
        text: root.name
        shown: mouse.containsMouse && !menu.visible
    }

    TrayMenu {
        id: menu
        target: root
        handle: root.modelData?.menu ?? null
        onVisibleChanged: if (!visible) root.done()
    }
}

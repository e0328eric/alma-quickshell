import QtQuick
import Quickshell
import qs.common
import qs.services

// One background app. Left-click opens it, right-click shows its menu.
Item {
    id: root

    // A SystemTrayItem or an XTrayIcon.
    required property var modelData

    property int size: Theme.barButton
    property int iconSize: 16
    // The app was opened, or its menu has closed.
    signal done()

    readonly property bool old: modelData instanceof XTrayIcon
    readonly property string name: modelData?.tooltipTitle || modelData?.title || modelData?.id || "?"
    width: size
    height: size

    // Old apps draw their own menu, next to the bar when told that the mouse is there.
    function clickOld(button) {
        const screen = QsWindow.window.screen
        const middle = mapToItem(null, 0, height / 2).y
        modelData.click(button, screen.x + Theme.barWidth + 6, screen.y + middle)
        // Many of them open with a double click.
        if (button === Qt.LeftButton) secondClick.restart()
        else done()
    }

    Timer {
        id: secondClick
        interval: Application.styleHints.mouseDoubleClickInterval
        onTriggered: root.done()
    }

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
            if (root.old) root.clickOld(event.button)
            else if (event.button === Qt.MiddleButton) item.secondaryActivate()
            else if (event.button === Qt.LeftButton && !item.onlyMenu) {
                item.activate()
                root.done()
            } else if (item.hasMenu) menu.open()
        }
        onWheel: event => { if (!root.old) root.modelData.scroll(event.angleDelta.y, false) }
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

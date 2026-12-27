import QtQuick
import QtQuick.Templates as T
import qs.common

// One line of a tray menu. `mark` is an icon such as a check box.
T.Button {
    id: root

    property bool separator: false
    property bool submenu: false
    property string mark
    property string image

    width: parent?.width ?? 0
    height: separator ? 9 : 28
    hoverEnabled: true

    background: Rectangle {
        anchors.fill: parent
        anchors.topMargin: root.separator ? 4 : 0
        anchors.bottomMargin: root.separator ? 4 : 0
        radius: root.separator ? 0 : 4
        color: root.separator ? Theme.line
            : root.hovered || root.visualFocus ? Theme.hover : "transparent"
    }

    contentItem: Item {
        visible: !root.separator
        opacity: root.enabled ? 1 : 0.45

        AppIcon {
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            name: root.mark
        }
        AppIcon {
            x: 6
            anchors.verticalCenter: parent.verticalCenter
            visible: root.mark === "" && !missing
            icon: root.image
        }
        Text {
            x: 30
            width: parent.width - x - 24
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: Theme.text
            font.pixelSize: Theme.fontNormal
            elide: Text.ElideRight
        }
        AppIcon {
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            visible: root.submenu
            name: "pan-end"
            color: Theme.muted
        }
    }
}

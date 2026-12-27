import QtQuick
import QtQuick.Templates as T

// Shows the icon `icon.name` of the icon theme.
T.Button {
    id: root

    property bool active: false
    property int iconSize: 16

    implicitWidth: 36
    implicitHeight: 36
    hoverEnabled: true

    contentItem: Item {
        AppIcon {
            anchors.centerIn: parent
            implicitSize: root.iconSize
            name: root.icon.name
            color: root.active ? Theme.accent : root.hovered ? Theme.text : Theme.muted
        }
    }

    background: Rectangle {
        radius: Theme.radius
        color: root.hovered ? Theme.hover : "transparent"
        border.width: root.visualFocus ? 2 : 0
        border.color: Theme.accent
    }
}

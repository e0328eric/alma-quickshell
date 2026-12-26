import QtQuick
import QtQuick.Templates as T

// `text` is a glyph from the icon font.
T.Button {
    id: root

    property bool active: false
    property int iconSize: 20

    implicitWidth: 36
    implicitHeight: 36
    hoverEnabled: true

    contentItem: Text {
        text: root.text
        color: root.active ? Theme.accent : root.hovered ? Theme.text : Theme.muted
        font.family: Theme.iconFont
        font.pixelSize: root.iconSize
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    background: Rectangle {
        radius: Theme.radius
        color: root.hovered ? Theme.hover : "transparent"
        border.width: root.visualFocus ? 2 : 0
        border.color: Theme.accent
    }
}

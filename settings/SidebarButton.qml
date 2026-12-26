import QtQuick
import QtQuick.Templates as T
import qs.common

T.Button {
    id: root

    property string glyph
    property bool active: false

    implicitHeight: 36
    hoverEnabled: true

    contentItem: Row {
        leftPadding: 10
        spacing: 10

        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            horizontalAlignment: Text.AlignHCenter
            text: root.glyph
            color: root.active ? Theme.accent : Theme.muted
            font.family: Theme.iconFont
            font.pixelSize: 18
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.active || root.hovered ? Theme.text : Theme.muted
            font.pixelSize: Theme.fontNormal
        }
    }

    background: Rectangle {
        radius: Theme.radius
        color: root.active ? Theme.raised : root.hovered ? Theme.hover : "transparent"
        border.width: root.visualFocus ? 2 : 0
        border.color: Theme.accent
    }
}

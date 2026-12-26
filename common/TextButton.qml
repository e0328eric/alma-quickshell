import QtQuick
import QtQuick.Templates as T

T.Button {
    id: root

    property bool primary: false

    implicitWidth: label.implicitWidth + 32
    implicitHeight: Theme.controlHeight
    opacity: enabled ? 1 : 0.4
    hoverEnabled: true

    contentItem: Text {
        id: label
        text: root.text
        color: root.primary ? Theme.accentText : Theme.text
        font.pixelSize: Theme.fontNormal
        font.weight: Font.Medium
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    background: Rectangle {
        radius: Theme.radius
        color: root.primary
            ? (root.hovered ? Qt.lighter(Theme.accent, 1.12) : Theme.accent)
            : (root.hovered ? Theme.hover : Theme.raised)
        border.width: root.visualFocus ? 2 : 0
        border.color: Theme.text
    }
}

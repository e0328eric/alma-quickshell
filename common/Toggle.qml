import QtQuick
import QtQuick.Templates as T

T.Switch {
    id: root

    implicitWidth: contentItem.implicitWidth
    implicitHeight: Theme.controlHeight
    spacing: 10
    opacity: enabled ? 1 : 0.4

    indicator: Rectangle {
        y: (root.height - height) / 2
        width: 40
        height: 22
        radius: 11
        color: root.checked ? Theme.accent : Theme.hover
        border.width: root.visualFocus ? 2 : 0
        border.color: Theme.text

        Rectangle {
            x: root.checked ? parent.width - width - 3 : 3
            y: 3
            width: 16
            height: 16
            radius: 8
            color: root.checked ? Theme.accentText : Theme.muted
            Behavior on x { NumberAnimation { duration: 100 } }
        }
    }

    contentItem: Text {
        leftPadding: 40 + root.spacing
        text: root.text
        color: Theme.text
        font.pixelSize: Theme.fontNormal
        verticalAlignment: Text.AlignVCenter
    }
}

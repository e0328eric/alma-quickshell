import QtQuick
import QtQuick.Templates as T

// The owner changes `value` in response to edited().
T.TextField {
    id: root

    property string value
    signal edited(string value)

    text: value
    onEditingFinished: {
        if (text !== value) edited(text)
        // Typing replaces the binding, so show the accepted value again.
        text = Qt.binding(() => value)
    }

    implicitWidth: 240
    implicitHeight: Theme.controlHeight
    leftPadding: 12
    rightPadding: 12
    opacity: enabled ? 1 : 0.4
    color: Theme.text
    selectionColor: Theme.accent
    selectedTextColor: Theme.accentText
    selectByMouse: true
    font.pixelSize: Theme.fontNormal
    verticalAlignment: TextInput.AlignVCenter

    background: Rectangle {
        radius: Theme.radius
        color: root.hovered ? Theme.hover : Theme.raised
        border.width: root.activeFocus ? 2 : 0
        border.color: Theme.accent
    }
}

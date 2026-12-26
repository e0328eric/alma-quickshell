import QtQuick
import QtQuick.Templates as T

// The owner changes `value` in response to edited().
T.TextField {
    id: root

    property int value: 0
    signal edited(int value)

    function commit() {
        const typed = parseInt(text)
        if (!isNaN(typed) && typed !== value) edited(typed)
        // Typing replaces the binding, so show the accepted value again.
        text = Qt.binding(() => String(value))
    }

    text: String(value)
    validator: IntValidator { bottom: -99999; top: 99999 }
    onEditingFinished: commit()

    implicitWidth: 80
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

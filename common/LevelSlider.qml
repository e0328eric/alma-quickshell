import QtQuick
import QtQuick.Templates as T

// Drag, click or scroll. The owner changes `value` in response to picked().
T.Slider {
    id: root

    property real wheelStep: 0.05
    signal picked(real value)

    implicitWidth: 160
    implicitHeight: 24
    opacity: enabled ? 1 : 0.4
    hoverEnabled: true
    onMoved: picked(value)

    WheelSteps {
        onStepped: n => root.picked(Math.max(root.from, Math.min(root.value + n * root.wheelStep, root.to)))
    }

    background: Rectangle {
        y: (root.height - height) / 2
        width: root.width
        height: 4
        radius: 2
        color: Theme.line

        Rectangle {
            width: root.handle.x + root.handle.width / 2
            height: parent.height
            radius: 2
            color: Theme.accent
        }
    }

    handle: Rectangle {
        x: root.visualPosition * (root.width - width)
        y: (root.height - height) / 2
        width: 14
        height: 14
        radius: 7
        color: root.pressed || root.hovered ? Theme.text : Theme.accent
        border.width: root.visualFocus ? 2 : 0
        border.color: Theme.text
    }
}

import QtQuick
import QtQuick.Templates as T
import qs.common

// One workspace number. Filled when it is showing, bright when it has windows,
// dim when empty.
T.Button {
    id: root

    property bool active: false
    property bool urgent: false
    property bool occupied: false

    implicitWidth: Theme.barButton
    implicitHeight: Theme.barButton
    hoverEnabled: true

    contentItem: Text {
        text: root.text
        color: root.active ? Theme.accentText
            : root.urgent ? Theme.warning
            : root.occupied ? Theme.text : Theme.muted
        opacity: root.active || root.urgent || root.occupied || root.hovered ? 1 : 0.7
        font.pixelSize: 12
        font.weight: root.active || root.occupied ? Font.DemiBold : Font.Normal
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    background: Rectangle {
        radius: 4
        color: root.active ? Theme.accent : root.hovered ? Theme.hover : "transparent"
    }
}

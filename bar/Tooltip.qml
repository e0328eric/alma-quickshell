import QtQuick
import Quickshell
import qs.common

// A label next to something in the bar, after resting on it for a moment.
PopupWindow {
    id: root

    required property Item target
    property string text
    property bool shown: false

    visible: shown && !delay.running && text !== ""
    color: "transparent"
    implicitWidth: Math.min(Math.ceil(label.implicitWidth), 360) + 20
    implicitHeight: label.implicitHeight + 14
    anchor {
        item: root.target
        edges: Edges.Right
        gravity: Edges.Right
        margins.right: -6
    }

    Timer {
        id: delay
        interval: 350
        running: root.shown
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.raised
        border.color: Theme.line
    }

    Text {
        id: label
        anchors.centerIn: parent
        width: parent.width - 20
        text: root.text
        textFormat: Text.PlainText
        color: Theme.text
        font.pixelSize: Theme.fontNormal
        elide: Text.ElideRight
    }
}

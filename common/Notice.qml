import QtQuick
import QtQuick.Layouts
import Quickshell

// A message, with an optional line of text to copy.
Rectangle {
    id: root

    property string text
    property string code

    implicitHeight: content.implicitHeight + 24
    radius: Theme.radius
    color: Theme.sunken

    RowLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 12
        anchors.leftMargin: 16
        spacing: 16

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: root.text
                color: Theme.warning
                font.pixelSize: Theme.fontNormal
                wrapMode: Text.Wrap
            }
            Text {
                Layout.fillWidth: true
                visible: root.code !== ""
                text: root.code
                color: Theme.text
                font.family: "monospace"
                font.pixelSize: Theme.fontNormal
                wrapMode: Text.WrapAnywhere
            }
        }

        TextButton {
            visible: root.code !== ""
            text: "Copy"
            onClicked: Quickshell.clipboardText = root.code
        }
    }
}

import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

Rectangle {
    id: root

    color: Qt.alpha(Theme.sunken, 0.8)
    onVisibleChanged: if (visible) keepButton.forceActiveFocus()

    // Block the page underneath.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onWheel: {}
    }

    Rectangle {
        anchors.centerIn: parent
        width: 380
        height: content.implicitHeight + 48
        radius: Theme.radius
        color: Theme.background
        border.color: Theme.line

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 24
            spacing: 8

            Text {
                text: "Keep these settings?"
                color: Theme.text
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: `Going back in ${Monitors.secondsLeft} s. If you keep them, they return whenever these monitors are connected.`
                color: Theme.muted
                font.pixelSize: Theme.fontNormal
            }
            RowLayout {
                Layout.topMargin: 12
                Layout.alignment: Qt.AlignRight
                spacing: 8

                TextButton {
                    text: "Go back"
                    onClicked: Monitors.revert()
                }
                TextButton {
                    id: keepButton
                    text: "Keep"
                    primary: true
                    onClicked: Monitors.keep()
                }
            }
        }
    }
}

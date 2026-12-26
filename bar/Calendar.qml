import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.common

// A month calendar that opens next to the clock.
//
// Keep the size fixed: a PopupWindow turns blank when it changes while open.
PopupWindow {
    id: root

    required property Item target
    property date today
    // The month on screen. January is 0.
    property int year
    property int month

    function move(by) {
        const d = new Date(year, month + by, 1)
        year = d.getFullYear()
        month = d.getMonth()
    }

    visible: false
    grabFocus: true
    // Always opens on the current month.
    onVisibleChanged: if (visible) {
        year = today.getFullYear()
        month = today.getMonth()
    }

    color: "transparent"
    implicitWidth: 260
    implicitHeight: 280
    anchor {
        item: root.target
        edges: Edges.Right | Edges.Bottom
        gravity: Edges.Right | Edges.Top
        margins.right: -8
        adjustment: PopupAdjustment.Slide
    }

    // While this is open it also gets the clicks outside of it, so the area reaches
    // far past the window. Clicking the clock again closes it this way.
    MouseArea {
        anchors.fill: parent
        anchors.margins: -9999
        onPressed: root.visible = false
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.raised
        border.color: Theme.line

        // Clicks between the days should not close it.
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10

            RowLayout {
                TextButton { text: "<"; onClicked: root.move(-1) }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: `${root.year}. ${root.month + 1}`
                    color: Theme.text
                    font.pixelSize: Theme.fontNormal
                    font.weight: Font.DemiBold
                }
                TextButton { text: ">"; onClicked: root.move(1) }
            }

            DayOfWeekRow {
                Layout.fillWidth: true
                locale: grid.locale
                delegate: Text {
                    required property string shortName
                    text: shortName
                    color: Theme.muted
                    font.pixelSize: Theme.fontSmall
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            MonthGrid {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                year: root.year
                month: root.month
                locale: Qt.locale("ko_KR")
                delegate: Rectangle {
                    required property var model
                    radius: 4
                    color: model.today ? Theme.accent : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: parent.model.day
                        color: parent.model.today ? Theme.accentText : Theme.text
                        opacity: parent.model.month === grid.month ? 1 : 0.35
                        font.pixelSize: Theme.fontNormal
                    }
                }
            }
        }
    }
}

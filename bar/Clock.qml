import QtQuick
import Quickshell
import qs.common

// The time and date. Click to open a calendar.
Column {
    id: root

    TapHandler {
        onTapped: calendar.visible = true
    }

    Calendar {
        id: calendar
        target: root
        today: clock.date
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.formatDateTime(clock.date, "HH\nmm")
        color: Theme.text
        font.pixelSize: 13
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
        lineHeight: 0.95
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        topPadding: 4
        text: Qt.formatDateTime(clock.date, "MMM\nd")
        color: Theme.muted
        font.pixelSize: 10
        horizontalAlignment: Text.AlignHCenter
    }
}

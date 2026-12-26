import QtQuick
import Quickshell
import qs.services

// Darkens what is below it, on monitors without a backlight. Windows that open above
// the dark window need their own.
Rectangle {
    property string monitor: QsWindow.window?.screen?.name ?? ""

    anchors.fill: parent
    z: 100
    color: "black"
    opacity: Brightness.shadeOf(monitor)
}

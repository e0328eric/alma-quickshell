import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs.common
import qs.services

// The bar on the left edge of one monitor.
PanelWindow {
    id: bar

    required property var modelData

    screen: modelData
    anchors {
        left: true
        top: true
        bottom: true
    }
    implicitWidth: Theme.barWidth
    color: Theme.background
    WlrLayershell.namespace: "alma-bar"

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 4
        anchors.bottomMargin: 4
        spacing: 2

        LayoutIcon {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 4
            layout: Workspaces.layoutOn(bar.modelData.name)
        }

        // Workspaces of this monitor. The numbers match SUPER+1 to SUPER+9.
        Repeater {
            model: Workspaces.byMonitor[bar.modelData.name]?.length ?? 0

            WorkspaceButton {
                required property int index
                readonly property var info: Workspaces.byMonitor[bar.modelData.name]?.[index]

                Layout.alignment: Qt.AlignHCenter
                text: info?.index ?? ""
                active: info?.is_active ?? false
                urgent: info?.is_urgent ?? false
                occupied: (info?.client_count ?? 0) > 0
                onClicked: Workspaces.show(bar.modelData.name, info.index)
            }
        }

        Item { Layout.fillHeight: true }

        Tray {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 4
        }

        // Pauses and resumes what is playing.
        IconButton {
            id: playButton
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Theme.barButton
            implicitHeight: Theme.barButton
            iconSize: 16
            visible: Sound.player !== null
            text: Sound.player?.isPlaying ? "\u{F03E4}" : "\u{F040A}"
            Accessible.name: "Play or pause"
            onClicked: Sound.player.togglePlaying()

            Tooltip {
                target: playButton
                text: [Sound.player?.trackTitle, Sound.player?.trackArtist].filter(t => t).join(" - ")
                shown: playButton.hovered
            }
        }

        // Scroll to change the volume, middle-click to mute.
        IconButton {
            id: soundButton
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 4
            implicitWidth: Theme.barButton
            implicitHeight: Theme.barButton
            iconSize: 16
            text: Sound.iconOf(Sound.output)
            active: controls.visible
            Accessible.name: "Sound and brightness"
            onClicked: controls.open()

            WheelSteps { onStepped: n => Sound.change(n) }
            TapHandler {
                acceptedButtons: Qt.MiddleButton
                onTapped: Sound.toggleMute(Sound.output)
            }
            ControlPanel {
                id: controls
                target: soundButton
            }
        }

        Clock {
            Layout.alignment: Qt.AlignHCenter
        }

        // Battery charge. Hidden on computers without a battery.
        Column {
            id: battery

            readonly property real level: UPower.displayDevice?.percentage ?? 0
            // From empty to full, in steps of 10%. The second set has a bolt.
            readonly property var icons: UPower.onBattery
                ? ["\u{F008E}", "\u{F007A}", "\u{F007B}", "\u{F007C}", "\u{F007D}", "\u{F007E}",
                    "\u{F007F}", "\u{F0080}", "\u{F0081}", "\u{F0082}", "\u{F0079}"]
                : ["\u{F089F}", "\u{F089C}", "\u{F0086}", "\u{F0087}", "\u{F0088}", "\u{F089D}",
                    "\u{F0089}", "\u{F089E}", "\u{F008A}", "\u{F008B}", "\u{F0085}"]

            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 4
            visible: UPower.displayDevice?.isLaptopBattery ?? false

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: battery.icons[Math.round(battery.level * 10)] ?? ""
                color: Theme.muted
                font.family: Theme.iconFont
                font.pixelSize: 16
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: `${Math.round(battery.level * 100)}%`
                color: Theme.muted
                // The largest size at which 100% fits the bar.
                font.pixelSize: 9
            }
        }

        IconButton {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 4
            implicitWidth: Theme.barButton
            implicitHeight: Theme.barButton
            iconSize: 16
            text: "\u{F0493}"
            active: Ui.settingsOpen
            Accessible.name: "Settings"
            onClicked: Ui.settingsOpen = !Ui.settingsOpen
        }
    }
}

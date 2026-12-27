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

        Wifi {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Theme.barButton
            implicitHeight: Theme.barButton
        }

        BluetoothButton {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Theme.barButton
            implicitHeight: Theme.barButton
        }

        // Pauses and resumes what is playing.
        IconButton {
            id: playButton
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Theme.barButton
            implicitHeight: Theme.barButton
            visible: Sound.player !== null
            icon.name: Sound.player?.isPlaying ? "media-playback-pause" : "media-playback-start"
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
            icon.name: Sound.iconOf(Sound.output)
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
            // There is an icon for every 10%.
            readonly property int step: Math.round(level * 10) * 10

            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 4
            visible: UPower.displayDevice?.isLaptopBattery ?? false

            AppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: `battery-level-${battery.step}${UPower.onBattery ? "" : battery.step === 100 ? "-charged" : "-charging"}`
                color: Theme.muted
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
            icon.name: "emblem-system"
            active: Ui.settingsOpen
            Accessible.name: "Settings"
            onClicked: Ui.settingsOpen = !Ui.settingsOpen
        }
    }
}

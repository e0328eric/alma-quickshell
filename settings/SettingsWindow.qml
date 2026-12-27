import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

FloatingWindow {
    id: window

    // Every settings page. The sidebar shows them in this order.
    readonly property list<SettingsPage> pages: [
        SettingsPage {
            name: "Displays"
            icon: "\u{F0379}"
            DisplaysPage {}
        },
        SettingsPage {
            name: "Wallpaper"
            icon: "\u{F0E09}"
            WallpaperPage {}
        },
        SettingsPage {
            name: "Launcher"
            icon: "\u{F0349}"
            LauncherPage {}
        },
        SettingsPage {
            name: "Lock screen"
            icon: "\u{F033E}"
            LockPage {}
        },
        SettingsPage {
            name: "Controls"
            icon: "\u{F057E}"
            ControlsPage {}
        }
    ]
    readonly property SettingsPage page: pages.find(p => p.name === Ui.settingsPage) ?? pages[0]

    title: "Settings"
    color: Theme.background
    implicitWidth: 1048
    implicitHeight: 700
    // Mango floats windows that have a fixed size.
    minimumSize: Qt.size(1048, 700)
    maximumSize: Qt.size(1048, 700)
    onClosed: Ui.settingsOpen = false

    Rectangle {
        id: sidebar
        width: 168
        height: parent.height
        color: Theme.sunken

        Column {
            anchors.fill: parent
            anchors.margins: 12
            anchors.topMargin: 24
            spacing: 4

            Repeater {
                model: window.pages

                SidebarButton {
                    required property SettingsPage modelData

                    width: parent.width
                    text: modelData.name
                    glyph: modelData.icon
                    active: window.page === modelData
                    onClicked: Ui.settingsPage = modelData.name
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        anchors.leftMargin: sidebar.width + 24
        spacing: 16

        RowLayout {
            Text {
                Layout.fillWidth: true
                text: window.page.name
                color: Theme.text
                font.pixelSize: Theme.fontTitle
                font.weight: Font.DemiBold
            }
            IconButton {
                icon.name: "window-close"
                Accessible.name: "Close"
                onClicked: Ui.settingsOpen = false
            }
        }

        Loader {
            Layout.fillWidth: true
            Layout.fillHeight: true
            sourceComponent: window.page.content
        }
    }

    // Covers the whole window, so it can't be missed from another page.
    ConfirmPrompt {
        anchors.fill: parent
        visible: Monitors.confirming
    }
}

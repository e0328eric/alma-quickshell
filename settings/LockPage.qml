import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs.common
import qs.lock
import qs.services

ColumnLayout {
    id: page

    readonly property var options: Config.lock
    readonly property bool laptop: UPower.displayDevice?.isLaptopBattery ?? false

    spacing: 16

    RowLayout {
        spacing: 24

        // The lock screen, smaller.
        Rectangle {
            id: frame
            readonly property var screen: Quickshell.screens[0]

            implicitWidth: 368
            implicitHeight: 230
            color: Theme.sunken
            clip: true

            LockView {
                anchors.centerIn: parent
                width: frame.screen?.width ?? 1920
                height: frame.screen?.height ?? 1200
                scale: Math.min(frame.width / width, frame.height / height)
                monitor: frame.screen?.name ?? ""
                preview: true
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignTop
            spacing: 12

            TextButton {
                text: "Lock now"
                primary: true
                onClicked: Lock.lock()
            }
            Text {
                Layout.fillWidth: true
                Layout.topMargin: 12
                text: "Make sure your password is accepted before you lock for the first time. Mistakes count as failed logins."
                color: Theme.muted
                font.pixelSize: Theme.fontSmall
                wrapMode: Text.Wrap
            }
            RowLayout {
                spacing: 8

                TextBox {
                    id: password
                    Layout.fillWidth: true
                    echoMode: TextInput.Password
                    enabled: !Lock.checking
                    onAccepted: checkButton.clicked()
                }
                TextButton {
                    id: checkButton
                    text: "Check"
                    enabled: !Lock.checking
                    onClicked: {
                        Lock.tryPassword(password.text)
                        password.clear()
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                visible: Lock.trying
                text: Lock.checking ? "Checking…" : Lock.worked ? "Your password works." : Lock.message
                color: Lock.worked || Lock.checking ? Theme.text : Theme.error
                font.pixelSize: Theme.fontNormal
                wrapMode: Text.Wrap
            }
        }
    }

    RowLayout {
        spacing: 16

        IdleField {
            label: page.laptop ? "Lock when idle, plugged in" : "Lock when idle"
            option: "after"
        }
        IdleField {
            label: "Lock when idle, on battery"
            option: "afterOnBattery"
            visible: page.laptop
        }
        IdleField {
            label: "Turn screens off when idle"
            option: "screensOff"
        }
    }

    RowLayout {
        spacing: 16

        IdleField {
            label: page.laptop ? "Suspend when idle, plugged in" : "Suspend when idle"
            option: "suspend"
        }
        IdleField {
            label: "Suspend when idle, on battery"
            option: "suspendOnBattery"
            visible: page.laptop
        }
        Field {
            label: "Lock before sleep"
            Toggle {
                text: checked ? "On" : "Off"
                checked: page.options.beforeSleep
                onToggled: page.options.beforeSleep = checked
            }
            Item { Layout.fillWidth: true } // makes it as wide as the fields above
        }
    }

    RowLayout {
        spacing: 16

        Field {
            label: "Background"
            Dropdown {
                Layout.fillWidth: true
                options: [
                    { label: "Same as the wallpaper", value: "wallpaper" },
                    { label: "Another picture", value: "picture" },
                    { label: "Plain", value: "plain" }
                ]
                value: page.options.background
                onPicked: v => page.options.background = v
            }
        }
        Field {
            label: "Darken"
            Dropdown {
                Layout.fillWidth: true
                options: [0, 20, 40, 60, 80].map(n => ({ label: n === 0 ? "No" : `${n}%`, value: n }))
                value: page.options.dim
                onPicked: v => page.options.dim = v
            }
        }
        Field {
            label: "Blur"
            Toggle {
                text: checked ? "On" : "Off"
                checked: page.options.blur
                onToggled: page.options.blur = checked
            }
        }
    }

    Field {
        label: "Picture"
        visible: page.options.background === "picture"
        TextBox {
            Layout.fillWidth: true
            value: page.options.picture
            onEdited: v => page.options.picture = v.trim()
        }
    }

    RowLayout {
        spacing: 16

        Field {
            label: "Clock"
            Dropdown {
                Layout.fillWidth: true
                options: [{ label: "24 hours", value: "24" }, { label: "12 hours", value: "12" }]
                value: page.options.clock
                onPicked: v => page.options.clock = v
            }
        }
        Field {
            label: "Date"
            Toggle {
                text: checked ? "Shown" : "Hidden"
                checked: page.options.date
                onToggled: page.options.date = checked
            }
        }
        Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }
    }

    Item { Layout.fillHeight: true }
}

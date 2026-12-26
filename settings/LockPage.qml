import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.lock
import qs.services

ColumnLayout {
    id: page

    readonly property var options: Config.lock

    // Choices in minutes, with one for a value typed into settings.json.
    function minutes(now) {
        const list = [1, 2, 5, 10, 15, 30, 60]
        if (now > 0 && !list.includes(now)) list.push(now)
        return [{ label: "Never", value: 0 }].concat(list.map(n =>
            ({ label: n === 1 ? "After 1 minute" : n === 60 ? "After 1 hour" : `After ${n} minutes`, value: n })))
    }

    spacing: 16

    RowLayout {
        spacing: 24

        // The lock screen, smaller.
        Rectangle {
            id: frame
            readonly property var screen: Quickshell.screens[0]

            implicitWidth: 480
            implicitHeight: 300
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

        Field {
            label: "Lock when idle"
            Dropdown {
                Layout.fillWidth: true
                options: page.minutes(page.options.after)
                value: page.options.after
                onPicked: v => page.options.after = v
            }
        }
        Field {
            label: "Turn screens off when idle"
            Dropdown {
                Layout.fillWidth: true
                options: page.minutes(page.options.screensOff)
                value: page.options.screensOff
                onPicked: v => page.options.screensOff = v
            }
        }
        Field {
            label: "Lock before sleep"
            Toggle {
                text: checked ? "On" : "Off"
                checked: page.options.beforeSleep
                onToggled: page.options.beforeSleep = checked
            }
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

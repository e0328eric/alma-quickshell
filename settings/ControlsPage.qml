import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

ColumnLayout {
    id: page

    readonly property var sound: Config.sound
    readonly property var brightness: Config.brightness

    component Section: Text {
        Layout.topMargin: 8
        color: Theme.text
        font.pixelSize: Theme.fontNormal
        font.weight: Font.DemiBold
    }

    component StepField: Field {
        id: field
        property int value
        signal picked(int value)

        label: "Each key press changes it by"
        Dropdown {
            Layout.fillWidth: true
            options: [1, 2, 5, 10].map(n => ({ label: `${n}%`, value: n }))
            value: field.value
            onPicked: v => field.picked(v)
        }
    }

    component ToggleField: Field {
        id: toggleField
        property bool value
        signal picked(bool value)

        Toggle {
            text: checked ? "On" : "Off"
            checked: toggleField.value
            onToggled: toggleField.picked(checked)
        }
    }

    spacing: 16

    Text {
        Layout.fillWidth: true
        text: "The volumes, devices and brightness themselves are behind the speaker in the bar."
        color: Theme.muted
        font.pixelSize: Theme.fontSmall
        wrapMode: Text.Wrap
    }

    Section { text: "Volume" }
    RowLayout {
        spacing: 16

        StepField {
            value: page.sound.step
            onPicked: v => page.sound.step = v
        }
        ToggleField {
            label: "Allow up to 150%"
            value: page.sound.over100
            onPicked: v => page.sound.over100 = v
        }
        ToggleField {
            label: "Show the level on screen"
            value: page.sound.popup
            onPicked: v => page.sound.popup = v
        }
    }

    Section { text: "Brightness" }
    RowLayout {
        spacing: 16

        StepField {
            value: page.brightness.step
            onPicked: v => page.brightness.step = v
        }
        ToggleField {
            label: "Keys change every monitor"
            value: page.brightness.together
            onPicked: v => page.brightness.together = v
        }
        ToggleField {
            label: "Show the level on screen"
            value: page.brightness.popup
            onPicked: v => page.brightness.popup = v
        }
    }

    Section { text: "Background apps" }
    ToggleField {
        label: "Group them behind an arrow"
        value: Config.tray.grouped
        onPicked: v => Config.tray.grouped = v
    }

    Item { Layout.fillHeight: true }
}

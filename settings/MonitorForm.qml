import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

// Settings of the selected monitor.
ColumnLayout {
    id: form

    // Placeholder values keep the bindings valid until the list has loaded.
    readonly property var output: Monitors.selected ?? ({
        name: "", label: "", modes: [], enabled: false, width: 0, height: 0,
        refresh: 0, x: 0, y: 0, scale: 1, transform: 0, vrr: false
    })
    readonly property bool lastOne: output.enabled
        && Monitors.draft.filter(o => o.enabled).length === 1

    function set(changes) {
        Monitors.edit(output.name, changes)
    }

    function hertz(refresh) {
        return parseFloat(refresh.toFixed(2)) + " Hz"
    }

    function scales(current) {
        const list = [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 2.25, 2.5, 3]
        if (!list.includes(current)) list.push(current)
        return list.sort((a, b) => a - b)
            .map(s => ({ label: Math.round(s * 100) + "%", value: s }))
    }

    spacing: 16

    RowLayout {
        spacing: 8

        Repeater {
            model: Monitors.draft.map(o => o.name)

            TextButton {
                id: tab
                required property string modelData
                readonly property bool on: Monitors.draft.find(o => o.name === modelData)?.enabled ?? false

                text: on ? modelData : modelData + " (off)"
                primary: Monitors.selectedName === modelData
                onClicked: Monitors.selectedName = modelData
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            text: form.output.label
            color: Theme.muted
            font.pixelSize: Theme.fontNormal
            elide: Text.ElideRight
        }

        Toggle {
            text: "Enabled"
            checked: form.output.enabled
            // Turning off the only monitor would leave nothing to see.
            enabled: form.output.name !== "" && !form.lastOne
            onToggled: {
                form.set({ enabled: checked })
                checked = Qt.binding(() => form.output.enabled)
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 3
        columnSpacing: 16
        rowSpacing: 14
        enabled: form.output.enabled

        Field {
            label: "Resolution"
            Dropdown {
                Layout.fillWidth: true
                options: Monitors.resolutions(form.output).map(r => ({
                    label: `${r.width} × ${r.height}`, value: `${r.width}x${r.height}`
                }))
                value: `${form.output.width}x${form.output.height}`
                onPicked: v => {
                    const [w, h] = v.split("x").map(Number)
                    Monitors.setResolution(form.output.name, w, h)
                }
            }
        }

        Field {
            label: "Refresh rate"
            Dropdown {
                Layout.fillWidth: true
                options: Monitors.refreshRates(form.output, form.output.width, form.output.height)
                    .map(r => ({ label: form.hertz(r), value: r }))
                value: form.output.refresh
                onPicked: v => form.set({ refresh: v })
            }
        }

        Field {
            label: "Scale"
            Dropdown {
                Layout.fillWidth: true
                options: form.scales(form.output.scale)
                value: form.output.scale
                onPicked: v => form.set({ scale: v })
            }
        }

        Field {
            label: "Rotation"
            Dropdown {
                Layout.fillWidth: true
                options: ["None", "90°", "180°", "270°", "Flipped", "Flipped, 90°",
                          "Flipped, 180°", "Flipped, 270°"]
                    .map((label, i) => ({ label: label, value: i }))
                value: form.output.transform
                onPicked: v => form.set({ transform: v })
            }
        }

        Field {
            label: "Position (x, y)"
            NumberField {
                Layout.fillWidth: true
                value: form.output.x
                onEdited: v => Monitors.move(form.output.name, v, form.output.y, 0)
            }
            NumberField {
                Layout.fillWidth: true
                value: form.output.y
                onEdited: v => Monitors.move(form.output.name, form.output.x, v, 0)
            }
        }

        Field {
            label: "Variable refresh rate"
            Toggle {
                text: checked ? "On" : "Off"
                checked: form.output.vrr
                onToggled: {
                    form.set({ vrr: checked })
                    checked = Qt.binding(() => form.output.vrr)
                }
            }
        }
    }
}

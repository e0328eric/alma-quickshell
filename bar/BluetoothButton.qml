import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.common

// The connected Bluetooth devices, and the ones nearby.
IconButton {
    id: root

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.state === BluetoothAdapterState.Enabled
    readonly property var devices: adapter?.devices.values ?? []
    readonly property var connected: devices.filter(isConnected)

    // The device that was told to connect, which pairs it first when it is new.
    property BluetoothDevice wanted: null
    // The device for which that didn't work.
    property BluetoothDevice failed: null
    property bool wasPairable: false
    property bool searching: false

    // Pairing opens a connection too.
    function isConnected(device) { return device !== null && device.connected && !device.pairing }

    function iconOf(device) {
        return Quickshell.hasThemeIcon(`${device?.icon}-symbolic`) ? device.icon : "bluetooth"
    }

    function stateOf(device) {
        if (device?.pairing) return "Pairing"
        if (device?.connected && device.batteryAvailable) return `Connected, ${Math.round(device.battery * 100)}%`
        if (device && device.state !== BluetoothDeviceState.Disconnected) return BluetoothDeviceState.toString(device.state)
        return device?.paired ? "Paired" : ""
    }

    function connect(device) {
        failed = null
        wanted = device
        if (device.paired) {
            device.connect()
            return
        }
        // Devices are only remembered while this is on.
        wasPairable = adapter.pairable
        adapter.pairable = true
        device.pair()
    }

    Connections {
        target: root.wanted

        function onPairingChanged() {
            const device = root.wanted
            if (device.pairing) return
            root.adapter.pairable = root.wasPairable
            if (!device.paired) {
                root.failed = device
                return
            }
            device.trusted = true // may connect by itself from now on
            // Pairing leaves a connection without sound or input, which connect() takes for a
            // finished one.
            if (device.connected) {
                Quickshell.execDetached(["dbus-send", "--system", "--type=method_call", "--dest=org.bluez",
                    device.dbusPath, "org.bluez.Device1.Connect"])
                root.wanted = null
            } else device.connect()
        }
        function onStateChanged() {
            const device = root.wanted
            if (device.pairing || !device.paired) return
            if (device.state === BluetoothDeviceState.Disconnected) root.failed = device
            if (device.state === BluetoothDeviceState.Connected) root.wanted = null
        }
    }

    // Looking for devices costs power and can disturb the sound, so only while the panel is
    // open. BlueZ takes a moment to start, and can't be stopped before it has.
    function search() {
        if (!on) searching = false
        else if (menu.visible && !searching) searching = adapter.discovering = true
        else if (!menu.visible && searching && adapter.discovering) searching = adapter.discovering = false
    }

    onOnChanged: search()

    Connections {
        target: root.adapter
        function onDiscoveringChanged() { root.search() }
    }

    visible: adapter !== null
    icon.name: !on ? "bluetooth-disabled" : connected.length > 0 ? "bluetooth-active" : "bluetooth-disconnected"
    active: menu.visible
    Accessible.name: "Bluetooth"
    onClicked: menu.open()

    Tooltip {
        target: root
        text: !root.on ? "Bluetooth is off" : root.connected.map(d => d.name).join(", ") || "Not connected"
        shown: root.hovered && !menu.visible
    }

    MenuWindow {
        id: menu

        // The device that was clicked.
        property BluetoothDevice picked: null

        function pick(device) {
            picked = device
            root.failed = null
        }

        onVisibleChanged: {
            pick(null)
            root.search()
        }

        target: root
        panel.color: Theme.background
        panel.width: 320
        // Always the same while on, so that devices don't move as others are found.
        panel.height: Math.min(root.on ? 420 : header.height + 20, height - 16)

        RowLayout {
            id: header
            x: 14
            y: 10
            width: parent.width - 28

            Text {
                Layout.fillWidth: true
                text: "Bluetooth"
                color: Theme.text
                font.pixelSize: Theme.fontNormal
                font.weight: Font.DemiBold
            }
            Toggle {
                text: checked ? "On" : "Off"
                enabled: root.adapter?.state !== BluetoothAdapterState.Blocked
                checked: root.adapter?.enabled ?? false
                onToggled: root.adapter.enabled = checked
            }
        }

        Text {
            anchors.centerIn: parent
            visible: root.on && list.count === 0
            text: "Looking for devices"
            color: Theme.muted
            font.pixelSize: Theme.fontSmall
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 6
            anchors.topMargin: header.y + header.height + 6
            visible: root.on
            contentHeight: rows.height
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: rows
                width: parent.width

                Repeater {
                    id: list

                    // Most devices without a name are beacons and the like.
                    model: ScriptModel {
                        values: !menu.visible ? [] : root.devices
                            .filter(d => d.paired || d.connected || d.deviceName !== "")
                            .sort((a, b) => root.isConnected(b) - root.isConnected(a) || b.paired - a.paired || a.name.localeCompare(b.name))
                    }

                    Rectangle {
                        id: row

                        required property BluetoothDevice modelData
                        readonly property bool open: modelData !== null && menu.picked === modelData

                        width: rows.width
                        height: 36 + (open ? details.height + 10 : 0)
                        radius: 4
                        color: open ? Theme.sunken : mouse.containsMouse ? Theme.hover : "transparent"

                        MouseArea {
                            id: mouse
                            width: parent.width
                            height: 36
                            hoverEnabled: true
                            onClicked: menu.pick(row.open ? null : row.modelData)
                        }

                        RowLayout {
                            x: 8
                            width: parent.width - 16
                            height: 36
                            spacing: 10

                            AppIcon {
                                name: root.iconOf(row.modelData)
                                color: root.isConnected(row.modelData) ? Theme.accent : Theme.muted
                            }
                            Text {
                                Layout.fillWidth: true
                                text: row.modelData?.name ?? ""
                                textFormat: Text.PlainText
                                color: Theme.text
                                font.pixelSize: Theme.fontNormal
                                elide: Text.ElideRight
                            }
                            Text {
                                text: root.stateOf(row.modelData)
                                color: Theme.muted
                                font.pixelSize: Theme.fontSmall
                            }
                        }

                        ColumnLayout {
                            id: details
                            x: 8
                            y: 36
                            width: parent.width - 16
                            visible: row.open
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                visible: row.open && root.failed === row.modelData
                                text: row.modelData?.paired ? "Could not connect. Check that it is on and nearby."
                                    : "Could not pair. Check that it is in pairing mode."
                                color: Theme.warning
                                font.pixelSize: Theme.fontSmall
                                wrapMode: Text.Wrap
                            }
                            RowLayout {
                                Layout.alignment: Qt.AlignRight
                                spacing: 8

                                TextButton {
                                    visible: row.modelData?.paired ?? false
                                    text: "Forget"
                                    onClicked: row.modelData.forget()
                                }
                                TextButton {
                                    readonly property bool connected: root.isConnected(row.modelData)
                                    enabled: row.modelData !== null && !root.devices.some(d => d.pairing)
                                        && [BluetoothDeviceState.Connected, BluetoothDeviceState.Disconnected].includes(row.modelData.state)
                                    primary: !connected
                                    text: connected ? "Disconnect" : "Connect"
                                    onClicked: {
                                        if (!connected) {
                                            root.connect(row.modelData)
                                            return
                                        }
                                        root.wanted = null
                                        row.modelData.disconnect()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

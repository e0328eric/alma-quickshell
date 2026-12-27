import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import Quickshell.Wayland
import qs.common

// The Wi-Fi connection, and the networks nearby.
IconButton {
    id: root

    readonly property WifiDevice device: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var networks: device?.networks.values ?? []
    readonly property WifiNetwork current: networks.find(n => n.state === ConnectionState.Connecting)
        ?? networks.find(n => n.connected) ?? null

    // From 0 to 4 arcs.
    function strengthOf(network) { return Math.min(4, Math.ceil(network.signalStrength * 4)) }

    function iconOf(network) {
        return "network-wireless-signal-" + ["none", "weak", "ok", "good", "excellent"][strengthOf(network)]
    }

    function stateOf(network) {
        switch (network?.state) {
        case ConnectionState.Connecting: return "Connecting"
        case ConnectionState.Connected: return "Connected"
        case ConnectionState.Disconnecting: return "Disconnecting"
        }
        return network?.known ? "Saved" : network?.security === WifiSecurityType.Open ? "Open" : ""
    }

    visible: device !== null
    icon.name: !Networking.wifiEnabled ? "network-wireless-disabled"
        : current?.connected ? iconOf(current) : "network-wireless-offline"
    active: menu.visible
    Accessible.name: "Wi-Fi"
    onClicked: menu.open()

    Tooltip {
        target: root
        text: !Networking.wifiEnabled ? "Wi-Fi is off"
            : root.current ? `${root.current.name} - ${root.stateOf(root.current)}` : "Not connected"
        shown: root.hovered && !menu.visible
    }

    MenuWindow {
        id: menu

        // The network that was clicked, and why connecting to it failed.
        property WifiNetwork picked: null
        property string problem: ""

        readonly property bool takesPassword: [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae]
            .includes(picked?.security)
        // Saved networks only ask again after a failure.
        readonly property bool asking: takesPassword && !picked.connected && !picked.stateChanging
            && (!picked.known || problem !== "")

        function pick(network) {
            picked = network
            problem = ""
        }

        onVisibleChanged: {
            pick(null)
            // Looking for networks costs power and slows the connection down.
            if (root.device) root.device.scannerEnabled = visible
        }

        target: root
        panel.color: Theme.background
        panel.width: 320
        // Always the same while on, so that networks don't move as others are found.
        panel.height: Math.min(Networking.wifiEnabled ? 420 : header.height + 20, height - 16)
        WlrLayershell.keyboardFocus: visible && asking ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Connections {
            target: menu.picked
            function onConnectionFailed(reason) {
                menu.problem = reason === ConnectionFailReason.NoSecrets ? "Wrong password"
                    : reason === ConnectionFailReason.WifiNetworkLost ? "The network is out of reach"
                    : "Could not connect"
            }
        }

        RowLayout {
            id: header
            x: 14
            y: 10
            width: parent.width - 28

            Text {
                Layout.fillWidth: true
                text: "Wi-Fi"
                color: Theme.text
                font.pixelSize: Theme.fontNormal
                font.weight: Font.DemiBold
            }
            Toggle {
                text: checked ? "On" : "Off"
                enabled: Networking.wifiHardwareEnabled
                checked: Networking.wifiEnabled
                onToggled: Networking.wifiEnabled = checked
            }
        }

        Text {
            anchors.centerIn: parent
            visible: Networking.wifiEnabled && list.count === 0
            text: "Looking for networks"
            color: Theme.muted
            font.pixelSize: Theme.fontSmall
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 6
            anchors.topMargin: header.y + header.height + 6
            visible: Networking.wifiEnabled
            contentHeight: rows.height
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: rows
                width: parent.width

                Repeater {
                    id: list

                    // Saved networks that are not around have no signal.
                    model: ScriptModel {
                        values: !menu.visible ? [] : root.networks
                            .filter(n => n.signalStrength > 0 || n.connected || n.stateChanging)
                            .sort((a, b) => (b === root.current) - (a === root.current) || b.known - a.known
                                || root.strengthOf(b) - root.strengthOf(a) || a.name.localeCompare(b.name))
                    }

                    Rectangle {
                        id: row

                        required property WifiNetwork modelData
                        readonly property bool open: modelData !== null && menu.picked === modelData

                        function connect() {
                            if (password.visible && password.text !== "") modelData.connectWithPsk(password.text)
                            else modelData.connect()
                            menu.problem = ""
                        }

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
                                name: row.modelData ? root.iconOf(row.modelData) : ""
                                color: row.modelData?.connected ? Theme.accent : Theme.muted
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

                            // Offices often use networks that ask for more than a password.
                            readonly property bool possible: menu.takesPassword || (row.modelData?.known ?? false)
                                || [WifiSecurityType.Open, WifiSecurityType.Owe].includes(row.modelData?.security)

                            x: 8
                            y: 36
                            width: parent.width - 16
                            visible: row.open
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                visible: text !== ""
                                text: details.possible ? menu.problem
                                    : "This network needs more than a password. Add it with nmcli first."
                                color: Theme.warning
                                font.pixelSize: Theme.fontSmall
                                wrapMode: Text.Wrap
                            }
                            TextBox {
                                id: password
                                Layout.fillWidth: true
                                visible: row.open && menu.asking
                                echoMode: TextInput.Password
                                Accessible.name: "Password"
                                // Clicking the button takes the focus, which must not undo the typing.
                                onEdited: typed => value = typed
                                onVisibleChanged: {
                                    value = ""
                                    clear()
                                    if (visible) forceActiveFocus()
                                }
                                onAccepted: if (connectButton.enabled) row.connect()
                                Keys.onEscapePressed: menu.visible = false

                                Text {
                                    x: password.leftPadding
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: password.length === 0
                                    text: "Password"
                                    color: Theme.muted
                                    font: password.font
                                }
                            }
                            RowLayout {
                                Layout.alignment: Qt.AlignRight
                                visible: details.possible
                                spacing: 8

                                TextButton {
                                    visible: row.modelData?.known ?? false
                                    text: "Forget"
                                    onClicked: row.modelData.forget()
                                }
                                TextButton {
                                    visible: row.modelData?.connected ?? false
                                    text: "Disconnect"
                                    onClicked: row.modelData.disconnect()
                                }
                                TextButton {
                                    id: connectButton
                                    // WPA passwords have at least 8 characters. An empty one means the saved one.
                                    readonly property int shortest:
                                        row.modelData?.security === WifiSecurityType.Sae ? 1 : 8

                                    visible: details.possible && !(row.modelData?.connected ?? false)
                                    enabled: !(row.modelData?.stateChanging ?? false) && (!menu.asking
                                        || password.length >= shortest || row.modelData.known && password.length === 0)
                                    primary: true
                                    text: "Connect"
                                    onClicked: row.connect()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

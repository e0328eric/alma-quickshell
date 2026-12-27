import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import qs.common
import qs.services

// What is playing, every volume, and the brightness of every monitor.
MenuWindow {
    id: root

    readonly property MprisPlayer player: Sound.player

    onVisibleChanged: {
        Brightness.adjusting = visible
        if (visible) Brightness.refresh()
    }

    panel.color: Theme.background
    panel.width: 340
    panel.height: Math.min(sections.implicitHeight + 28, root.height - 16)

    component Heading: Text {
        color: Theme.muted
        font.pixelSize: Theme.fontSmall
        elide: Text.ElideRight
    }

    component PlayerButton: IconButton {
        implicitWidth: 32
        implicitHeight: 32
        opacity: enabled ? 1 : 0.3
    }

    // An icon to click, a slider and the number.
    component LevelRow: RowLayout {
        id: row
        property alias icon: button.icon.name
        property alias slider: slider
        signal iconClicked()

        Layout.fillWidth: true
        spacing: 6

        IconButton {
            id: button
            implicitWidth: 28
            implicitHeight: 28
            onClicked: row.iconClicked()
        }
        LevelSlider {
            id: slider
            Layout.fillWidth: true
        }
        Text {
            Layout.preferredWidth: 38
            text: `${Math.round(slider.value * 100)}%`
            color: Theme.text
            font.pixelSize: Theme.fontSmall
            horizontalAlignment: Text.AlignRight
        }
    }

    component VolumeRow: LevelRow {
        property var node
        enabled: !!node?.audio
        icon: Sound.iconOf(node)
        opacity: node?.audio?.muted ? 0.5 : 1
        slider.to: Sound.limit
        slider.value: node?.audio?.volume ?? 0
        slider.wheelStep: Sound.options.step / 100
        slider.onPicked: v => Sound.setVolume(node, v)
        onIconClicked: node.audio.muted = !node.audio.muted
    }

    component DevicePicker: Dropdown {
        property var nodes
        Layout.fillWidth: true
        visible: nodes.length > 1
        options: nodes.map(n => ({ label: Sound.nameOf(n), value: n }))
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 14
        contentHeight: sections.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ColumnLayout {
            id: sections
            width: parent.width
            spacing: 8

            // Playing

            Heading {
                visible: !root.player
                text: "Nothing is playing"
            }

            Dropdown {
                Layout.fillWidth: true
                visible: Sound.players.length > 1
                options: Sound.players.map(p => ({ label: p.identity, value: p }))
                value: root.player
                onPicked: v => Sound.pick(v)
            }

            RowLayout {
                visible: !!root.player
                spacing: 12

                Rectangle {
                    implicitWidth: 64
                    implicitHeight: 64
                    radius: 4
                    color: Theme.hover

                    AppIcon {
                        anchors.centerIn: parent
                        visible: cover.status !== Image.Ready
                        implicitSize: 24
                        name: "audio-x-generic"
                        color: Theme.muted
                    }
                    Image {
                        id: cover
                        anchors.fill: parent
                        source: root.visible ? root.player?.trackArtUrl ?? "" : ""
                        sourceSize: Qt.size(128, 128)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // Brings the app to the front.
                    TapHandler { onTapped: if (root.player.canRaise) root.player.raise() }
                }

                ColumnLayout {
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: root.player?.trackTitle || root.player?.identity || ""
                        color: Theme.text
                        font.pixelSize: Theme.fontNormal
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                    }
                    Heading {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: root.player?.trackArtist ?? ""
                    }
                    Heading {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: root.player?.trackAlbum ?? ""
                    }
                }
            }

            // Live streams have no length, or one of years.
            RowLayout {
                id: progress
                readonly property real length: root.player?.lengthSupported ? root.player.length : 0
                readonly property real position: root.player?.positionSupported ? root.player.position : 0

                function time(seconds) {
                    const s = Math.floor(seconds), two = n => `${n}`.padStart(2, "0")
                    return s >= 3600 ? `${Math.floor(s / 3600)}:${two(Math.floor(s / 60) % 60)}:${two(s % 60)}`
                        : `${Math.floor(s / 60)}:${two(s % 60)}`
                }

                visible: length > 0 && length < 1e6
                spacing: 8

                // Players don't report the position by themselves.
                Timer {
                    interval: 500
                    repeat: true
                    running: root.visible && (root.player?.isPlaying ?? false)
                    onTriggered: root.player.positionChanged()
                }

                Heading { text: progress.time(progress.position) }
                LevelSlider {
                    Layout.fillWidth: true
                    enabled: root.player?.canSeek ?? false
                    to: Math.max(1, progress.length)
                    value: progress.position
                    wheelStep: 5
                    onPicked: v => root.player.position = v
                }
                Heading { text: progress.time(progress.length) }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                visible: !!root.player
                spacing: 8

                PlayerButton {
                    visible: root.player?.shuffleSupported ?? false
                    icon.name: "media-playlist-shuffle"
                    active: root.player?.shuffle ?? false
                    Accessible.name: "Shuffle"
                    onClicked: root.player.shuffle = !root.player.shuffle
                }
                PlayerButton {
                    icon.name: "media-skip-backward"
                    enabled: root.player?.canGoPrevious ?? false
                    Accessible.name: "Previous"
                    onClicked: root.player.previous()
                }
                PlayerButton {
                    icon.name: root.player?.isPlaying ? "media-playback-pause" : "media-playback-start"
                    iconSize: 20
                    enabled: root.player?.canTogglePlaying ?? false
                    Accessible.name: "Play or pause"
                    onClicked: root.player.togglePlaying()
                }
                PlayerButton {
                    icon.name: "media-skip-forward"
                    enabled: root.player?.canGoNext ?? false
                    Accessible.name: "Next"
                    onClicked: root.player.next()
                }
                // Off, the whole playlist, one track.
                PlayerButton {
                    readonly property int loop: root.player?.loopState ?? MprisLoopState.None
                    visible: root.player?.loopSupported ?? false
                    icon.name: loop === MprisLoopState.Track ? "media-playlist-repeat-song" : "media-playlist-repeat"
                    active: loop !== MprisLoopState.None
                    Accessible.name: "Repeat"
                    onClicked: root.player.loopState = loop === MprisLoopState.None ? MprisLoopState.Playlist
                        : loop === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
                }
            }

            // Volumes

            Heading { Layout.topMargin: 6; text: "Sound" }
            DevicePicker {
                nodes: Sound.outputs
                value: Sound.output
                onPicked: v => Sound.useOutput(v)
            }
            VolumeRow { node: Sound.output }

            Heading {
                Layout.topMargin: 6
                visible: !!Sound.input
                text: "Microphone"
            }
            DevicePicker {
                nodes: Sound.inputs
                value: Sound.input
                onPicked: v => Sound.useInput(v)
            }
            VolumeRow {
                visible: !!Sound.input
                node: Sound.input
            }

            Repeater {
                model: Sound.apps

                ColumnLayout {
                    required property var modelData
                    spacing: 0

                    Heading {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        text: [Sound.nameOf(parent.modelData), parent.modelData.properties["media.name"]]
                            .filter(t => t).join(" - ")
                    }
                    VolumeRow { node: parent.modelData }
                }
            }

            // Brightness

            Repeater {
                model: Quickshell.screens

                ColumnLayout {
                    id: monitor
                    required property ShellScreen modelData
                    readonly property string name: Brightness.hasBacklight(modelData.name) ? "Built-in screen"
                        : ["", "Unknown"].includes(modelData.model) ? modelData.name : modelData.model
                    spacing: 0

                    Heading {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        text: `Brightness - ${monitor.name}`
                    }
                    LevelRow {
                        icon: "display-brightness"
                        slider.from: Brightness.lowest
                        slider.value: Brightness.levelOf(monitor.modelData.name)
                        slider.wheelStep: Brightness.options.step / 100
                        slider.onPicked: v => Brightness.set(monitor.modelData.name, v)
                        onIconClicked: Brightness.set(monitor.modelData.name, 1)
                    }
                }
            }
        }
    }
}

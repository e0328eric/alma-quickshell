import QtQuick
import QtQuick.Effects
import Quickshell
import qs.common
import qs.services

// What a locked monitor shows. The settings page uses it as a preview.
Item {
    id: root

    property string monitor
    property bool preview: false
    readonly property var options: Lock.options

    // Keys are read directly, so that the input method can't get in between.
    Keys.onPressed: event => {
        if (preview) return
        event.accepted = true
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) Lock.submit()
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_U && event.modifiers & Qt.ControlModifier) Lock.typed = ""
        else if (event.key === Qt.Key_Backspace) Lock.typed = Lock.typed.slice(0, -1)
        else if (event.text !== "" && event.text >= " " && event.key !== Qt.Key_Delete) {
            Lock.typed += event.text
            Lock.message = ""
            const letter = event.text.toLowerCase() !== event.text.toUpperCase()
            const shift = (event.modifiers & Qt.ShiftModifier) !== 0
            if (letter) capsLock.visible = (event.text === event.text.toUpperCase()) !== shift
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.sunken
    }

    Image {
        id: picture
        anchors.fill: parent
        source: root.options.background === "wallpaper" ? Wallpapers.toUrl(Wallpapers.pathFor(root.monitor))
            : root.options.background === "picture" ? Wallpapers.toUrl(root.options.picture) : ""
        sourceSize: Qt.size(root.width, root.height)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: !root.options.blur
    }
    MultiEffect {
        anchors.fill: parent
        source: picture
        visible: root.options.blur && picture.status === Image.Ready
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1
        blurMax: 48
    }
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: root.options.dim / 100
    }
    Shade {
        monitor: root.monitor
        visible: !root.preview
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, root.options.clock === "12" ? "h:mm AP" : "HH:mm")
            color: Theme.text
            font.pixelSize: 112
            font.weight: Font.Light
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.options.date
            text: clock.date.toLocaleDateString(Qt.locale(), "dddd, d MMMM")
            color: Theme.text
            font.pixelSize: 24
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.66
        spacing: 14

        Rectangle {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            width: 300
            height: 48
            radius: 24
            color: Qt.alpha(Theme.background, 0.75)
            border.color: Lock.message !== "" ? Theme.error : Theme.line
            clip: true

            Text {
                anchors.centerIn: parent
                visible: Lock.typed === ""
                text: Lock.checking ? "Checking…" : "Enter your password"
                color: Theme.muted
                font.pixelSize: 15
            }
            Row {
                anchors.centerIn: parent
                spacing: 7
                Repeater {
                    model: Math.min(Lock.typed.length, 18)
                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: Theme.text
                    }
                }
            }

            transform: Translate { id: shift }
            SequentialAnimation {
                id: shake
                loops: 2
                NumberAnimation { target: shift; property: "x"; to: 10; duration: 50 }
                NumberAnimation { target: shift; property: "x"; to: -10; duration: 90 }
                NumberAnimation { target: shift; property: "x"; to: 0; duration: 50 }
            }
            Connections {
                target: Lock
                enabled: !root.preview
                function onFailed() { shake.restart() }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !root.preview && text !== ""
            text: Lock.message
            color: Theme.error
            font.pixelSize: 15
        }
        Text {
            id: capsLock
            anchors.horizontalCenter: parent.horizontalCenter
            visible: false
            text: "Caps Lock is on"
            color: Theme.warning
            font.pixelSize: 15
        }
    }
}

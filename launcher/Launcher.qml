import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.services

// The launcher. There is one of these on every monitor while it is open, so that a
// click anywhere else closes it, but only the monitor in use shows the box.
PanelWindow {
    id: root

    required property var modelData
    readonly property bool here: modelData.name === Ui.launcherOn
    readonly property var results: Search.results

    // The result chosen with the arrow keys. Otherwise it is the first one.
    property string pickedKey: ""
    readonly property int picked: Math.max(0, results.findIndex(r => r.key === pickedKey))

    function pick(index) {
        if (results.length > 0) pickedKey = results[Math.max(0, Math.min(index, results.length - 1))].key
    }

    screen: modelData
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "alma-launcher"
    WlrLayershell.keyboardFocus: here ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: Ui.launcherOn = ""
    }

    Rectangle {
        visible: root.here
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.18)
        width: Math.min(680, parent.width - 80)
        height: box.height + list.height + footer.height
        radius: 10
        color: Theme.background
        border.color: Theme.line

        // Clicks on the box should not close it.
        MouseArea { anchors.fill: parent }
        Shade { radius: 10 }

        RowLayout {
            id: box
            x: 16
            width: parent.width - 32
            height: 56
            spacing: 12

            Text {
                text: Search.filesOnly ? "\u{F0968}" : "\u{F0349}"
                color: Theme.muted
                font.family: Theme.iconFont
                font.pixelSize: 22
            }

            TextInput {
                id: input

                Layout.fillWidth: true
                focus: true
                clip: true
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: Theme.accentText
                font.pixelSize: 20

                // Counts a Korean syllable while it is still being typed.
                readonly property string typed:
                    text.slice(0, cursorPosition) + preeditText + text.slice(cursorPosition)
                onTypedChanged: if (root.here) {
                    root.pickedKey = ""
                    Search.query = typed
                }

                Keys.onPressed: event => {
                    const ctrl = event.modifiers & Qt.ControlModifier
                    const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                    const number = event.modifiers & Qt.AltModifier ? event.key - Qt.Key_1 : -1
                    event.accepted = true
                    if (enter && ctrl) Search.reveal(root.results[root.picked])
                    else if (enter) Search.launch(root.results[root.picked])
                    else if (number >= 0 && number < 9) Search.launch(root.results[number])
                    else if (event.key === Qt.Key_Down || ctrl && event.key === Qt.Key_N) root.pick(root.picked + 1)
                    else if (event.key === Qt.Key_Up || ctrl && event.key === Qt.Key_P) root.pick(root.picked - 1)
                    else if (event.key === Qt.Key_PageDown) root.pick(root.picked + 8)
                    else if (event.key === Qt.Key_PageUp) root.pick(root.picked - 8)
                    else if (event.key === Qt.Key_Tab) Search.filesOnly = !Search.filesOnly && Search.options.files.enabled
                    else if (event.key === Qt.Key_Escape && Search.filesOnly) Search.filesOnly = false
                    else if (event.key === Qt.Key_Escape) Ui.launcherOn = ""
                    else event.accepted = false
                }

                Text {
                    visible: input.typed === ""
                    text: Search.filesOnly ? "Search files" : "Search apps, files and the web"
                    color: Theme.muted
                    font: input.font
                }
            }
        }

        ListView {
            id: list

            readonly property int rowHeight: 44

            anchors.top: box.bottom
            x: 8
            width: parent.width - 16
            height: Math.min(count, 9) * rowHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: -1
            model: ScriptModel {
                values: root.results
                objectProp: "key"
            }

            Connections {
                target: root
                function onPickedChanged() { list.positionViewAtIndex(root.picked, ListView.Contain) }
            }

            delegate: Rectangle {
                id: row

                required property var modelData
                required property int index

                width: list.width
                height: list.rowHeight
                radius: Theme.radius
                color: index === root.picked ? Theme.hover : mouse.containsMouse ? Theme.raised : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 12
                    spacing: 12

                    Item {
                        implicitWidth: 24
                        implicitHeight: 24

                        AppIcon {
                            id: picture
                            anchors.centerIn: parent
                            implicitSize: 24
                            icon: row.modelData.icon ?? ""
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: picture.missing
                            text: row.modelData.glyph
                            color: Theme.muted
                            font.family: Theme.iconFont
                            font.pixelSize: 22
                        }
                    }

                    Text {
                        Layout.maximumWidth: row.width * 0.6
                        text: row.modelData.title
                        textFormat: Text.PlainText
                        color: Theme.text
                        font.pixelSize: 15
                        elide: Text.ElideMiddle
                    }
                    Text {
                        Layout.fillWidth: true
                        text: row.modelData.detail ?? ""
                        textFormat: Text.PlainText
                        color: Theme.muted
                        font.pixelSize: Theme.fontSmall
                        elide: Text.ElideMiddle
                    }
                    Text {
                        text: row.modelData.kind
                        color: Theme.muted
                        font.pixelSize: Theme.fontSmall
                    }
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Search.launch(row.modelData)
                }
            }
        }

        Text {
            id: footer
            anchors.top: list.bottom
            x: 18
            width: parent.width - 36
            height: 34
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            color: Theme.muted
            font.pixelSize: Theme.fontSmall
            text: {
                if (Search.filesOnly && input.typed === "")
                    return "All words must match  ·  \"exact phrase\"  ·  *.pdf  ·  ext:jpg;png  ·  folder:  ·  !without"
                if (root.results.length === 0) return "Nothing found"
                const keys = ["Enter  open"]
                if (root.results[root.picked].path) keys.push("Ctrl+Enter  show in folder")
                if (Search.options.files.enabled) keys.push(Search.filesOnly ? "Tab  everything" : "Tab  files only")
                return keys.join("     ")
            }
        }
    }
}

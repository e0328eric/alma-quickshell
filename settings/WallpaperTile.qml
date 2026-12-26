import QtQuick
import QtQuick.Templates as T
import Quickshell.Io
import qs.common
import qs.services

// A picture to choose. Its thumbnail is made once and kept on disk, because
// opening a full-size picture takes a while.
T.Button {
    id: root

    required property var modelData
    property var shownOn: []
    property bool everywhere: false
    property bool selected: false

    enabled: preview.status !== Image.Error
    hoverEnabled: true
    padding: 4
    Accessible.name: modelData.name

    contentItem: Rectangle {
        color: Theme.raised

        Image {
            id: preview
            anchors.fill: parent
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(400, 250)

            property bool fromOriginal: false
            onStatusChanged: {
                if (status !== Image.Ready || !fromOriginal) return
                const file = root.modelData.thumbnail
                grabToImage(result => result.saveToFile(file), Qt.size(400, 250))
            }
        }

        // Looks for a saved thumbnail.
        FileView {
            path: root.modelData.thumbnail
            printErrors: false
            onLoaded: preview.source = Wallpapers.toUrl(root.modelData.thumbnail)
            onLoadFailed: {
                preview.fromOriginal = true
                preview.source = Wallpapers.toUrl(root.modelData.path)
            }
        }

        // Until the thumbnail is there, or when the file can't be opened.
        Text {
            anchors.fill: parent
            anchors.margins: 8
            visible: preview.status !== Image.Ready
            text: preview.status === Image.Error
                ? `Can't open ${root.modelData.name}` : root.modelData.name
            color: Theme.muted
            font.pixelSize: Theme.fontSmall
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            elide: Text.ElideRight
        }

        // Which monitors show it, when they differ.
        Rectangle {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 6
            visible: root.shownOn.length > 0 && !root.everywhere
            width: names.implicitWidth + 12
            height: names.implicitHeight + 6
            radius: 4
            color: Theme.background

            Text {
                id: names
                anchors.centerIn: parent
                text: root.shownOn.join(", ")
                color: Theme.text
                font.pixelSize: Theme.fontSmall
            }
        }
    }

    background: Rectangle {
        color: root.selected ? Theme.accent
            : root.hovered || root.visualFocus ? Theme.line : "transparent"
        radius: Theme.radius
    }
}

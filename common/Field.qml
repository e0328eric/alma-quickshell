import QtQuick
import QtQuick.Layouts

// A labelled control.
ColumnLayout {
    property string label
    default property alias control: slot.data

    Layout.fillWidth: true
    // Equal columns, whatever the controls ask for.
    Layout.preferredWidth: 1
    spacing: 6

    Text {
        text: parent.label
        color: Theme.muted
        font.pixelSize: Theme.fontSmall
    }
    RowLayout {
        id: slot
        spacing: 8
    }
}

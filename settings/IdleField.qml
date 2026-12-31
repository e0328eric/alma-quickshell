import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

// Minutes without input until something happens. `option` is its name in Config.lock.
Field {
    id: root

    required property string option

    NumberField {
        id: box
        Layout.fillWidth: true
        // Part of a minute, typed into settings.json, is not the same as never.
        value: Math.ceil(Config.lock[root.option])
        validator: RegularExpressionValidator { regularExpression: /\d{1,3}/ }
        rightPadding: unit.width + 20
        onEdited: v => Config.lock[root.option] = v

        // Also save without Enter, and show the old value again when left empty.
        onActiveFocusChanged: if (!activeFocus) commit()
        Component.onDestruction: commit()

        Text {
            id: unit
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: box.text === "" ? "0 for never" : Number(box.text) === 0 ? "never" : Number(box.text) === 1 ? "minute" : "minutes"
            color: Theme.muted
            font.pixelSize: Theme.fontNormal
        }
    }
}

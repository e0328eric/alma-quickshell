import QtQuick
import QtQuick.Layouts
import qs.common
import qs.services

// Minutes without input until something happens. `option` is its name in Config.lock.
Field {
    id: root

    required property string option
    readonly property real minutes: Config.lock[option]

    Dropdown {
        Layout.fillWidth: true
        options: {
            // With one for a value typed into settings.json.
            const list = [1, 2, 5, 10, 15, 30, 60]
            if (root.minutes > 0 && !list.includes(root.minutes)) list.push(root.minutes)
            return [{ label: "Never", value: 0 }].concat(list.map(n =>
                ({ label: n === 1 ? "After 1 minute" : n === 60 ? "After 1 hour" : `After ${n} minutes`, value: n })))
        }
        value: root.minutes
        onPicked: v => Config.lock[root.option] = v
    }
}

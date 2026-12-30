import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.common
import qs.services

// Icons of apps running in the background, behind an arrow like on Windows.
Column {
    id: root

    readonly property var apps: [...SystemTray.items.values, ...XTray.icons]
    // An app that asks for attention comes out by itself.
    readonly property var grouped: Config.tray.grouped
        ? apps.filter(i => i.status !== Status.NeedsAttention) : []
    // The last app behind the arrow may quit while it is open.
    onGroupedChanged: if (grouped.length === 0) group.visible = false

    spacing: 2

    IconButton {
        id: arrow
        visible: root.grouped.length > 0
        implicitWidth: Theme.barButton
        implicitHeight: Theme.barButton
        icon.name: "pan-end"
        active: group.visible
        Accessible.name: "More background apps"
        onClicked: group.open()

        Tooltip {
            target: arrow
            text: "More background apps"
            shown: arrow.hovered && !group.visible
        }

        MenuWindow {
            id: group
            target: arrow
            panel.width: icons.width + 12
            panel.height: icons.height + 12

            Grid {
                id: icons
                x: 6
                y: 6
                columns: 4

                Repeater {
                    model: ScriptModel { values: root.grouped }
                    TrayButton {
                        size: 40
                        iconSize: 20
                        onDone: group.visible = false
                    }
                }
            }
        }
    }

    Repeater {
        model: ScriptModel { values: root.apps.filter(i => !root.grouped.includes(i)) }
        TrayButton {}
    }
}

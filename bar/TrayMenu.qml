import QtQuick
import Quickshell
import qs.common

// The menu of a background app. Submenus open in place, with a way back.
MenuWindow {
    id: root

    property var handle: null
    // The submenus opened so far, innermost last.
    property var path: []

    onVisibleChanged: if (!visible) path = []

    panel.width: 240
    panel.height: entries.implicitHeight + 12
    panel.visible: opener.children.values.length > 0

    // Loads the entries that are on screen.
    QsMenuOpener {
        id: opener
        menu: !root.visible ? null
            : root.path.length > 0 ? root.path[root.path.length - 1] : root.handle
    }

    // Leaving a menu unloads everything inside it, submenus included, so hold on to
    // each one until the whole menu closes.
    Variants {
        model: root.visible && root.handle ? [root.handle, ...root.path] : []

        QsMenuOpener {
            required property var modelData
            menu: modelData
        }
    }

    Column {
        id: entries
        x: 6
        y: 6
        width: parent.width - 12

        TrayMenuRow {
            visible: root.path.length > 0
            text: root.path[root.path.length - 1]?.text ?? ""
            mark: "pan-start"
            onClicked: root.path = root.path.slice(0, -1)
        }

        Repeater {
            model: opener.children

            TrayMenuRow {
                required property QsMenuEntry modelData

                separator: modelData?.isSeparator ?? false
                enabled: !separator && (modelData?.enabled ?? false)
                text: modelData?.text ?? ""
                image: modelData?.icon ?? ""
                submenu: modelData?.hasChildren ?? false
                mark: {
                    if (!modelData || modelData.buttonType === QsMenuButtonType.None) return ""
                    const on = modelData.checkState === Qt.Checked
                    if (modelData.buttonType === QsMenuButtonType.RadioButton)
                        return on ? "radio-checked" : "radio"
                    return on ? "checkbox-checked" : "checkbox"
                }
                onClicked: {
                    if (submenu) {
                        root.path = root.path.concat([modelData])
                    } else {
                        modelData.triggered()
                        root.visible = false
                    }
                }
            }
        }
    }
}

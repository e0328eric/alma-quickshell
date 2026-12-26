import QtQuick
import qs.common

// A small picture of how mango arranges the windows on this workspace.
Item {
    id: root

    // Mango's short name for the layout, such as "S" for scroller.
    property string layout

    // The windows to draw, as [x, y, width, height] on a 16 x 14 area.
    readonly property var _layouts: ({
        T: { name: "Tile", windows: [[0, 0, 9, 14], [11, 0, 5, 6], [11, 8, 5, 6]] },
        RT: { name: "Right tile", windows: [[7, 0, 9, 14], [0, 0, 5, 6], [0, 8, 5, 6]] },
        CT: { name: "Center tile", windows: [[0, 0, 3, 14], [5, 0, 6, 14], [13, 0, 3, 14]] },
        VT: { name: "Vertical tile", windows: [[0, 0, 16, 8], [0, 10, 7, 4], [9, 10, 7, 4]] },
        S: { name: "Scroller", windows: [[0, 3, 2, 8], [4, 0, 8, 14], [14, 3, 2, 8]] },
        VS: { name: "Vertical scroller", windows: [[3, 0, 10, 2], [0, 4, 16, 6], [3, 12, 10, 2]] },
        G: { name: "Grid", windows: [[0, 0, 7, 6], [9, 0, 7, 6], [0, 8, 7, 6], [9, 8, 7, 6]] },
        VG: { name: "Vertical grid", windows: [[0, 0, 7, 4], [9, 0, 7, 4], [0, 5, 7, 4], [9, 5, 7, 4], [0, 10, 7, 4], [9, 10, 7, 4]] },
        M: { name: "Monocle", windows: [[0, 0, 16, 14]] },
        K: { name: "Deck", windows: [[0, 0, 8, 14], [10, 0, 4, 12], [15, 2, 1, 12], [11, 13, 4, 1]] },
        VK: { name: "Vertical deck", windows: [[0, 0, 16, 6], [0, 8, 14, 4], [15, 9, 1, 5], [1, 13, 14, 1]] },
        DW: { name: "Dwindle", windows: [[0, 0, 7, 14], [9, 0, 7, 6], [9, 8, 3, 6], [13, 8, 3, 6]] },
        F: { name: "Fair", windows: [[0, 0, 4, 6], [0, 8, 4, 6], [6, 0, 4, 6], [6, 8, 4, 6], [12, 0, 4, 14]] },
        VF: { name: "Vertical fair", windows: [[0, 0, 7, 4], [9, 0, 7, 4], [0, 5, 7, 4], [9, 5, 7, 4], [0, 10, 16, 4]] }
    })
    readonly property var _known: _layouts[layout]

    implicitWidth: Theme.barButton
    implicitHeight: Theme.barButton

    Item {
        anchors.centerIn: parent
        width: 16
        height: 14

        Repeater {
            model: root._known?.windows ?? []

            Rectangle {
                required property var modelData
                x: modelData[0]
                y: modelData[1]
                width: modelData[2]
                height: modelData[3]
                radius: Math.min(width, height) > 2 ? 1 : 0
                color: Theme.text
            }
        }
    }

    // A layout added in a later version of mango.
    Text {
        anchors.centerIn: parent
        visible: root._known === undefined
        text: root.layout
        color: Theme.text
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }

    HoverHandler { id: hover }

    Tooltip {
        target: root
        text: root._known?.name ?? root.layout
        shown: hover.hovered
    }
}

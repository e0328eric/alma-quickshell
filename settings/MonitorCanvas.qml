import QtQuick
import Quickshell
import qs.common
import qs.services
import "../services/layout.js" as Layout

// The monitors drawn to scale. Drag one to move it.
Rectangle {
    id: canvas

    readonly property var shown: Monitors.draft.filter(o => o.enabled)
    readonly property var area: Layout.bounds(shown)
    // Leaves room around the edges to drag into.
    readonly property real ratio: area.w > 0
        ? Math.min(width * 0.72 / area.w, height * 0.72 / area.h) : 1
    readonly property real originX: (width - area.w * ratio) / 2 - area.x * ratio
    readonly property real originY: (height - area.h * ratio) / 2 - area.y * ratio
    readonly property real snap: 14 / ratio

    // Where the dragged monitor would land, in layout pixels.
    property var landing: null

    color: Theme.sunken
    radius: Theme.radius
    clip: true

    Repeater {
        model: ScriptModel {
            values: canvas.shown.map(o => o.name)
        }

        Rectangle {
            id: monitor

            required property string modelData
            readonly property var output: Monitors.draft.find(o => o.name === modelData) ?? null
            readonly property var box: output ? Layout.rect(output) : ({ x: 0, y: 0, w: 0, h: 0 })
            readonly property bool selected: Monitors.selectedName === modelData
            property point offset: Qt.point(0, 0)

            function dropPosition() {
                return Qt.point(box.x + offset.x / canvas.ratio, box.y + offset.y / canvas.ratio)
            }

            x: canvas.originX + box.x * canvas.ratio + offset.x
            y: canvas.originY + box.y * canvas.ratio + offset.y
            z: drag.active ? 2 : 0
            width: box.w * canvas.ratio
            height: box.h * canvas.ratio
            radius: 4
            opacity: drag.active ? 0.85 : 1
            color: selected ? Qt.tint(Theme.raised, Qt.alpha(Theme.accent, 0.22)) : Theme.raised
            border.width: selected ? 2 : 1
            border.color: selected ? Theme.accent : Theme.line

            Column {
                anchors.centerIn: parent
                width: parent.width - 12
                spacing: 2

                Text {
                    width: parent.width
                    text: monitor.modelData
                    color: Theme.text
                    font.pixelSize: Theme.fontNormal
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: monitor.output ? `${monitor.output.width} × ${monitor.output.height}` : ""
                    color: Theme.muted
                    font.pixelSize: Theme.fontSmall
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                }
            }

            HoverHandler {
                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            }

            TapHandler {
                onPressedChanged: if (pressed) Monitors.selectedName = monitor.modelData
            }

            DragHandler {
                id: drag
                target: null
                enabled: canvas.shown.length > 1

                onActiveTranslationChanged: {
                    if (!active) return
                    monitor.offset = Qt.point(activeTranslation.x, activeTranslation.y)
                    const p = monitor.dropPosition()
                    canvas.landing = Layout.landing(Monitors.draft, monitor.modelData, p.x, p.y, canvas.snap)
                }
                onActiveChanged: {
                    if (active) return
                    const p = monitor.dropPosition()
                    canvas.landing = null
                    monitor.offset = Qt.point(0, 0)
                    Monitors.move(monitor.modelData, p.x, p.y, canvas.snap)
                }
            }
        }
    }

    Rectangle {
        visible: canvas.landing !== null
        z: 1
        x: canvas.originX + (canvas.landing?.x ?? 0) * canvas.ratio
        y: canvas.originY + (canvas.landing?.y ?? 0) * canvas.ratio
        width: (canvas.landing?.w ?? 0) * canvas.ratio
        height: (canvas.landing?.h ?? 0) * canvas.ratio
        radius: 4
        color: Qt.alpha(Theme.accent, 0.12)
        border.color: Theme.accent
    }
}

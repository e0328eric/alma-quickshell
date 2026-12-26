import QtQuick
import QtQuick.Templates as T

// `options` is a list of { label, value }. `value` picks the one shown. The owner
// changes `value` in response to picked().
T.ComboBox {
    id: root

    property var options: []
    property var value
    signal picked(var value)

    model: options
    textRole: "label"
    currentIndex: options.findIndex(o => o.value === value)
    displayText: options.find(o => o.value === value)?.label ?? ""
    onActivated: index => {
        const choice = options[index].value
        // Choosing an item replaces the binding above. Put it back.
        currentIndex = Qt.binding(() => options.findIndex(o => o.value === value))
        picked(choice)
    }

    implicitWidth: 160
    implicitHeight: Theme.controlHeight
    opacity: enabled ? 1 : 0.4
    hoverEnabled: true

    contentItem: Text {
        leftPadding: 12
        rightPadding: 28
        text: root.displayText
        color: Theme.text
        font.pixelSize: Theme.fontNormal
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    indicator: Text {
        x: root.width - width - 10
        y: (root.height - height) / 2
        text: "\u{F0140}"
        color: Theme.muted
        font.family: Theme.iconFont
        font.pixelSize: 16
    }

    background: Rectangle {
        radius: Theme.radius
        color: root.hovered || root.popup.visible ? Theme.hover : Theme.raised
        border.width: root.visualFocus ? 2 : 0
        border.color: Theme.accent
    }

    delegate: T.ItemDelegate {
        id: item
        required property int index
        required property var modelData

        width: ListView.view?.width ?? 0
        height: 32
        highlighted: root.highlightedIndex === index

        contentItem: Text {
            leftPadding: 8
            text: item.modelData.label
            color: item.modelData.value === root.value ? Theme.accent : Theme.text
            font.pixelSize: Theme.fontNormal
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            radius: Theme.radius - 2
            color: item.highlighted ? Theme.hover : "transparent"
        }
    }

    popup: T.Popup {
        y: root.height + 4
        width: root.width
        height: Math.min(contentItem.implicitHeight + 8, 268)
        margins: 8
        padding: 4

        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: root.popup.visible ? root.delegateModel : null
            currentIndex: root.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
        }
        background: Rectangle {
            radius: Theme.radius
            color: Theme.raised
            border.color: Theme.line
        }
    }
}

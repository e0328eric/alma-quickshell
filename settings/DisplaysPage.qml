import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.services

Item {
    ColumnLayout {
        anchors.fill: parent
        spacing: 16

        MonitorCanvas {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !Monitors.toolMissing
        }

        MonitorForm {
            Layout.fillWidth: true
            visible: !Monitors.toolMissing
        }

        Notice {
            Layout.fillWidth: true
            visible: Monitors.toolMissing
            text: "This page needs wlr-randr to read and change monitor settings. Install it, then try again."
            code: "sudo emerge --ask gui-apps/wlr-randr"
        }

        Item {
            Layout.fillHeight: true
            visible: Monitors.toolMissing
        }

        Notice {
            Layout.fillWidth: true
            visible: !Monitors.toolMissing && Monitors.rulesConflict
            text: `config.${Monitors.usesToml ? "toml" : "conf"} has its own monitor rules. Remove them, or they may override what you save here.`
        }

        RowLayout {
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: Monitors.error || Monitors.note || (Monitors.toolMissing || Monitors.dirty || Monitors.confirming ? ""
                    : Monitors.remembered ? "Saved for this set of monitors."
                    : "Not saved for this set of monitors yet.")
                color: Monitors.error ? Theme.error : Monitors.note ? Theme.warning : Theme.muted
                font.pixelSize: Theme.fontNormal
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
            TextButton {
                visible: Monitors.toolMissing
                text: "Try again"
                primary: true
                onClicked: Monitors.refresh()
            }
            TextButton {
                visible: !Monitors.toolMissing && !Monitors.remembered && !Monitors.dirty
                enabled: !Monitors.applying
                text: "Save as it is"
                onClicked: Monitors.keep()
            }
            TextButton {
                visible: !Monitors.toolMissing
                enabled: Monitors.dirty && !Monitors.applying
                text: "Discard"
                onClicked: Monitors.reset()
            }
            TextButton {
                visible: !Monitors.toolMissing
                enabled: Monitors.dirty && !Monitors.applying
                text: "Apply"
                primary: true
                onClicked: Monitors.apply()
            }
        }
    }
}

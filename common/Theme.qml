pragma Singleton
import QtQuick
import Quickshell

// Every colour and size used by the shell.
Singleton {
    readonly property color background: "#17181a"
    readonly property color sunken: "#101113"
    readonly property color raised: "#24262a"
    readonly property color hover: "#303338"
    readonly property color line: "#3a3d43"
    readonly property color text: "#eceae6"
    readonly property color muted: "#a0a2a8"
    readonly property color accent: "#7cb7d9"
    readonly property color accentText: "#0f1a21"
    readonly property color warning: "#e2b46a"
    readonly property color error: "#e98478"

    readonly property int barWidth: 26
    // Buttons in the bar are squares with a small gap on each side.
    readonly property int barButton: barWidth - 4
    readonly property int radius: 6
    readonly property int controlHeight: 34

    readonly property int fontSmall: 12
    readonly property int fontNormal: 14
    readonly property int fontTitle: 22

    // Icons in the launcher and the settings are glyphs from this font.
    readonly property string iconFont: "Symbols Nerd Font"
}

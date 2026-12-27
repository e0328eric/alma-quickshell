import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets

// An icon from the icon theme, or a picture from another app.
IconImage {
    id: root

    // One of the shell's own icons, such as "bluetooth".
    property string name
    property color color: Theme.text
    // What another app asked for, as a picture or as a name from the icon theme.
    property string icon: name === "" ? "" : `image://icon/${name}-symbolic`

    // The name, when it is only a name. Themes may lack it, or have just the
    // symbolic version.
    readonly property string _name: icon.match(/^image:\/\/icon\/([^?\/]+)$/)?.[1] ?? ""
    readonly property string _found: _name === "" ? icon
        : Quickshell.hasThemeIcon(_name) ? icon
        : Quickshell.hasThemeIcon(_name + "-symbolic") ? icon + "-symbolic" : ""
    readonly property bool missing: _found === ""

    implicitSize: 16
    source: _found
    visible: !missing

    // Symbolic icons are meant to be recolored. Contrast and brightness first turn every
    // color in them white.
    layer.enabled: _found.endsWith("-symbolic")
    layer.effect: MultiEffect {
        contrast: -1
        brightness: 0.5
        colorization: 1
        colorizationColor: root.color
    }
}

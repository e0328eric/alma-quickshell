import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets

// An icon that another app asked for, as a picture or as a name from the icon theme.
IconImage {
    id: root

    property string icon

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

    // Symbolic icons have one dark color and are meant to be recolored.
    layer.enabled: _found.endsWith("-symbolic")
    layer.effect: MultiEffect {
        brightness: 1
        colorization: 1
        colorizationColor: Theme.text
    }
}

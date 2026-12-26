import QtQuick

// One entry in the settings sidebar, and the page it opens.
QtObject {
    required property string name
    required property string icon
    default property Component content
}

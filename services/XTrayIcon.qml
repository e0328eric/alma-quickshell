import QtQuick

// The icon of an app that only knows the tray of old X11 desktops.
QtObject {
    // Its window, which is what XTray knows it by.
    required property string modelData
    property string title
    // A picture, as a data URL.
    property string icon

    // The app believes that the mouse is at this point of the whole desktop.
    function click(button, x, y) {
        XTray.click(modelData, button, x, y)
    }
}

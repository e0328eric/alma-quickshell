pragma Singleton
import Quickshell

// State shared between separate windows.
Singleton {
    property bool settingsOpen: false
    property string settingsPage: "Displays"
    // The monitor that shows the launcher. Empty while it is closed.
    property string launcherOn: ""

    // Shows a volume or brightness from 0 to 1 for a moment.
    signal showLevel(string monitor, string icon, real level)
}

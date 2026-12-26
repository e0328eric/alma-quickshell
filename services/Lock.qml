pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import qs.common

// Locks the screen, checks the password, and does both when nobody is around.
//
// If the shell dies while locked, mango keeps everything covered. The file below makes
// a restarted shell lock again, so that the password can be entered.
Singleton {
    id: root

    readonly property var options: Config.lock
    readonly property bool locked: state.locked

    property string typed: ""
    // What went wrong with the last password.
    property string message: ""
    readonly property bool checking: pam.active
    signal failed()

    // Set by the settings page to try a password without locking.
    property bool trying: false
    property bool worked: false

    function lock() {
        if (state.locked) return
        pam.abort()
        typed = ""
        message = ""
        trying = false
        Ui.launcherOn = ""
        marker.setText("locked\n")
        state.locked = true
    }

    function _unlock() {
        typed = ""
        message = ""
        marker.setText("")
        state.locked = false
    }

    // The lock ended without a password: mango refused it.
    function dropped() {
        console.error("mango ended the screen lock.")
        _unlock()
    }

    function submit() {
        // An empty password would count as a failed login.
        if (typed === "" || pam.active) return
        message = ""
        pam.password = typed
        typed = ""
        if (!pam.start()) message = "Couldn't check the password."
    }

    function tryPassword(password) {
        if (state.locked || password === "" || pam.active) return
        trying = true
        worked = false
        typed = password
        submit()
    }

    // Reloading while locked would crash Quickshell 0.3.2, with no way left to unlock.
    // So files changed meanwhile wait until one is saved after unlocking.
    Binding {
        target: Quickshell
        property: "watchFiles"
        value: !state.locked
    }

    // Survives a reload.
    PersistentProperties {
        id: state
        reloadableId: "lock"
        property bool locked: false
        property bool screensOff: false
        // Input from before a reload went unnoticed.
        onReloaded: if (screensOff) root._screens(true)
    }

    FileView {
        id: marker
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/alma-quickshell.locked"
        blockLoading: true
        printErrors: false
        Component.onCompleted: if (text().trim() !== "") root.lock()
    }

    // Uses the same rules as logging in, including the pause after too many mistakes.
    PamContext {
        id: pam

        property string password: ""

        config: "login"
        onPamMessage: {
            if (responseRequired) {
                respond(password)
                password = ""
            } else {
                root.message = [root.message, message].filter(m => m !== "").join(" ")
            }
        }
        onCompleted: result => {
            password = ""
            if (result === PamResult.Success) {
                if (root.trying) root.worked = true
                else root._unlock()
                root.message = ""
                return
            }
            if (root.message === "")
                root.message = result === PamResult.Failed ? "Wrong password" : "Couldn't check the password."
            root.failed()
        }
    }

    // Away from the computer. Playing a video counts as being there.
    //
    // A new time needs a new monitor: in Quickshell 0.3.2 one whose timeout changes
    // can stop reporting.

    Variants {
        model: root.options.after > 0 ? [root.options.after] : []

        IdleMonitor {
            required property real modelData
            timeout: modelData * 60
            onIsIdleChanged: if (isIdle) root.lock()
        }
    }

    Variants {
        model: root.options.screensOff > 0 ? [root.options.screensOff] : []

        IdleMonitor {
            required property real modelData
            timeout: modelData * 60
            onIsIdleChanged: root._screens(!isIdle)
        }
    }

    function _screens(on) {
        state.screensOff = !on
        for (const screen of Quickshell.screens)
            Quickshell.execDetached(["mmsg", "dispatch", `${on ? "wakeup" : "sleep"}_monitor,^${screen.name}$`])
    }

    // Sleep, and "loginctl lock-session" and "unlock-session"

    readonly property string _session: (Quickshell.env("XDG_SESSION_ID") ?? "").replace(/^\d/, d => "_3" + d)
    // Whether the lock is on screen. Sleep waits for this.
    property bool secure: false
    onSecureChanged: if (secure && logind.sleeping) logind.running = false

    Process {
        id: logind

        property bool sleeping: false
        readonly property var watch: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1"]

        // The inhibitor holds sleep back for a moment, until this process ends.
        command: root.options.beforeSleep ? ["elogind-inhibit", "--what=sleep", "--mode=delay", "--who=Quickshell",
            "--why=Lock the screen first", ...watch] : watch
        stdout: SplitParser {
            onRead: line => {
                if (line.includes(`/session/${root._session}: org.freedesktop.login1.Session.Lock `)) root.lock()
                else if (line.includes(`/session/${root._session}: org.freedesktop.login1.Session.Unlock `)) root._unlock()
                else if (root.options.beforeSleep && line.includes("Manager.PrepareForSleep (true")) {
                    logind.sleeping = true
                    if (root.secure) logind.running = false
                    else root.lock()
                }
            }
        }
        onExited: {
            sleeping = false
            again.start()
        }
    }

    Connections {
        target: root.options
        // The timer starts it again, with the new command.
        function onBeforeSleepChanged() { logind.running = false }
    }

    Timer {
        id: again
        interval: 2000
        running: true // the first time, once settings.json has been read
        onTriggered: logind.running = true
    }
}

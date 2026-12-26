import QtQuick
import Quickshell.Wayland
import qs.common
import qs.services

// Covers every monitor while the screen is locked.
WlSessionLock {
    reloadableId: "lockScreen"
    locked: Lock.locked
    onSecureStateChanged: Lock.secure = secure
    onLockStateChanged: if (!locked && Lock.locked) Lock.dropped()

    WlSessionLockSurface {
        id: surface
        color: Theme.sunken

        LockView {
            anchors.fill: parent
            monitor: surface.screen?.name ?? ""
            focus: true
        }
    }
}

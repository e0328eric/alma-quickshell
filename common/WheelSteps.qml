import QtQuick

// Turns scrolling into whole steps. A mouse wheel sends one step at a time, a touchpad
// many small parts of one.
WheelHandler {
    property real _rest: 0
    signal stepped(int steps)

    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: event => {
        _rest += event.angleDelta.y / 120
        const steps = Math.trunc(_rest)
        _rest -= steps
        if (steps !== 0) stepped(steps)
    }
    onActiveChanged: if (!active) _rest = 0
}

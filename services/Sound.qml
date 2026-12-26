pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import qs.common

// Volumes, and the apps that are playing something.
Singleton {
    id: root

    readonly property var options: Config.sound
    readonly property real limit: options.over100 ? 1.5 : 1

    readonly property PwNode output: Pipewire.defaultAudioSink
    readonly property PwNode input: Pipewire.defaultAudioSource
    readonly property var outputs: _nodes(n => n.isSink && !n.isStream)
    readonly property var inputs: _nodes(n => !n.isSink && !n.isStream)
    // Apps that are playing sound.
    readonly property var apps: _nodes(n => n.isSink && n.isStream)

    function _nodes(wanted) {
        return Pipewire.nodes.values.filter(n => n.audio && wanted(n))
    }

    // Pipewire only tells the volume of nodes that are tracked.
    PwObjectTracker {
        objects: [...root.outputs, ...root.inputs, ...root.apps]
    }

    function nameOf(node) {
        const app = node.isStream ? node.properties["application.name"] : ""
        return app || node.description || node.nickname || node.name
    }

    function iconOf(node) {
        const audio = node?.audio
        if (!audio) return "\u{F0581}"
        const silent = audio.muted || audio.volume === 0
        if (node === input) return silent ? "\u{F036D}" : "\u{F036C}"
        if (silent) return "\u{F0581}"
        return audio.volume < 0.34 ? "\u{F057F}" : audio.volume < 0.67 ? "\u{F0580}" : "\u{F057E}"
    }

    function setVolume(node, volume) {
        if (!node?.audio) return
        node.audio.volume = volume
        if (volume > 0) node.audio.muted = false
    }

    function useOutput(node) { Pipewire.preferredDefaultAudioSink = node }
    function useInput(node) { Pipewire.preferredDefaultAudioSource = node }

    // For keys and the mouse wheel

    function change(steps) {
        const audio = output?.audio
        if (!audio) return
        // While a key is held, the volume Pipewire reports can be a step behind.
        const now = recent.running ? recent.volume : audio.volume
        const wanted = Math.round(now * 100 + steps * options.step) / 100
        // Louder never means going back to the limit.
        recent.volume = Math.max(0, Math.min(wanted, Math.max(limit, now)))
        recent.restart()
        setVolume(output, recent.volume)
        _show(output)
    }

    Timer {
        id: recent
        property real volume
        interval: 200
    }

    function toggleMute(node) {
        if (!node?.audio) return
        node.audio.muted = !node.audio.muted
        _show(node)
    }

    function _show(node) {
        if (options.popup)
            Workspaces.withActive(monitor => Ui.showLevel(monitor, iconOf(node), node.audio.muted ? 0 : node.audio.volume))
    }

    // Playing

    readonly property var players: Mpris.players.values
    // The one that started last, unless another one was picked.
    readonly property MprisPlayer player: players.includes(_recent) ? _recent
        : players.find(p => p.isPlaying) ?? players[0] ?? null
    property MprisPlayer _recent: null

    function pick(player) { _recent = player }

    Variants {
        model: root.players

        Connections {
            required property MprisPlayer modelData
            target: modelData
            function onIsPlayingChanged() { if (modelData.isPlaying) root._recent = modelData }
        }
    }
}

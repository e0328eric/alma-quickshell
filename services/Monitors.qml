pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "layout.js" as Layout

// Reads and changes monitor settings.
//
// `current` is what mango reports. `draft` is the copy being edited. apply()
// sends the draft to mango through wlr-randr, then waits for keep(). Without an
// answer it goes back by itself.
//
// Kept settings belong to the set of monitors that is connected, so home and
// office each have their own. When a known set appears, its settings return.
//
// If mango's config sources monitors.conf, the settings are written there as well, so
// that mango already has them at login. The shell does not depend on that.
Singleton {
    id: root

    readonly property int confirmSeconds: 15
    readonly property string configDir: Quickshell.env("HOME") + "/.config/mango"

    property var current: []
    property var draft: []
    property string selectedName: ""
    readonly property var selected: draft.find(o => o.name === selectedName) ?? null

    readonly property bool dirty: JSON.stringify(current) !== JSON.stringify(draft)
    property bool toolMissing: false
    // Set when the monitor list can't be read at all.
    property bool failed: false

    // Whether settings are saved for the monitors connected now.
    readonly property bool remembered: _setupFor(current) !== undefined
    property string error: ""
    property string note: ""

    property bool applying: false
    property int secondsLeft: 0
    readonly property bool confirming: secondsLeft > 0

    // mango only reads config.toml when there is no config.conf.
    readonly property bool usesToml: {
        confFile.text() // waits until it is known whether the file exists
        return !confFile.loaded
    }
    // Without comments. A # inside quotes doesn't start one.
    readonly property string _toml: tomlFile.text()
        .replace(/("(?:\\.|[^"\\\n])*"|'[^'\n]*')|#.*/g, (all, quoted) => quoted ?? "")

    // Whether mango reads monitors.conf. In TOML, `source` can be a list.
    readonly property bool rulesLoaded: usesToml
        ? /^\s*source(_optional)?\s*=\s*(\[[^\]]*)?["'][^"'\n]*monitors\.conf["']/m.test(_toml)
        : /^\s*source(_optional)?\s*=.*monitors\.conf\s*$/m.test(confFile.text())
    // Rules in mango's config would compete with the ones written here.
    readonly property bool rulesConflict: usesToml
        ? /^\s*(\[+\s*(rule\.)?monitor_rule\s*\]|monitor_rule\s*=)/m.test(_toml)
        : /^\s*monitor_rule\s*=/m.test(confFile.text())

    property var _before: []
    property var _target: []
    // Why settings were last sent: "try", "revert" or "restore".
    property string _purpose: "try"
    property bool _ready: false
    property bool _retried: false

    // Editing

    function edit(name, changes) {
        draft = Layout.change(draft, name, changes)
    }

    function move(name, x, y, snap) {
        draft = Layout.move(draft, name, x, y, snap)
    }

    function setResolution(name, width, height) {
        const o = draft.find(o => o.name === name)
        const refresh = refreshRates(o, width, height)
            .reduce((a, b) => Math.abs(b - o.refresh) < Math.abs(a - o.refresh) ? b : a)
        edit(name, { width: width, height: height, refresh: refresh })
    }

    function reset() {
        draft = current
        error = ""
        note = ""
    }

    // Lists for the form

    function resolutions(o) {
        const seen = {}
        return o.modes
            .filter(m => {
                const key = m.width + "x" + m.height
                return seen[key] ? false : (seen[key] = true)
            })
            .map(m => ({ width: m.width, height: m.height }))
            .sort((a, b) => b.width * b.height - a.width * a.height)
    }

    function refreshRates(o, width, height) {
        return o.modes
            .filter(m => m.width === width && m.height === height)
            .map(m => m.refresh)
            .sort((a, b) => b - a)
    }

    // Applying

    function refresh() {
        if (!lister.running) lister.running = true
    }

    function apply() {
        if (applying || confirming || !dirty) return
        _before = current
        _send(draft, "try")
    }

    function keep() {
        secondsLeft = 0
        _remember()
        _writeRules()
    }

    function revert() {
        secondsLeft = 0
        _send(_before, "revert")
    }

    function _send(outputs, purpose) {
        _purpose = purpose
        error = ""
        note = ""
        applying = true
        _retried = false
        _target = outputs
        setter.command = _command(outputs)
        setter.running = true
    }

    function _command(outputs) {
        const args = ["wlr-randr"]
        for (const o of outputs) {
            args.push("--output", o.name)
            if (!o.enabled) {
                args.push("--off")
                continue
            }
            const listed = o.modes.some(m =>
                m.width === o.width && m.height === o.height && m.refresh === o.refresh)
            args.push("--on",
                listed ? "--mode" : "--custom-mode", `${o.width}x${o.height}@${o.refresh}Hz`,
                "--pos", `${o.x},${o.y}`,
                "--scale", String(o.scale),
                "--transform", _transforms[o.transform],
                "--adaptive-sync", o.vrr ? "enabled" : "disabled")
        }
        return args
    }

    function _misplaced() {
        return _target.some(t => {
            const o = current.find(o => o.name === t.name)
            return t.enabled && o && o.enabled && (o.x !== t.x || o.y !== t.y)
        })
    }

    // Called with the state mango reports after a change was sent.
    function _settled() {
        // mango ignores the position of a monitor that was just switched on if
        // that position is 0,0, so ask once more.
        if ((error === "" || _purpose !== "try") && _misplaced() && !_retried) {
            _retried = true
            setter.running = true
            return
        }
        applying = false
        if (_purpose === "restore" && error === "") _writeRules()
        if (_purpose !== "try") return
        if (error !== "") {
            // mango changes monitors one by one, so some may have changed before
            // it refused. Put those back.
            if (JSON.stringify(current) !== JSON.stringify(_before)) {
                const reason = error
                revert()
                error = reason
            }
            return
        }
        const refused = _target.filter(t => t.enabled && t.vrr
            && !current.find(o => o.name === t.name)?.vrr)
        if (refused.length > 0)
            note = `No variable refresh rate on ${refused.map(o => o.name).join(", ")}.`
        secondsLeft = confirmSeconds
    }

    // Reading

    // The position in this list is the number mango uses for `rr`.
    readonly property var _transforms: ["normal", "90", "180", "270",
        "flipped", "flipped-90", "flipped-180", "flipped-270"]

    // Names the monitor itself, so it is recognized on any port.
    function idOf(name) {
        return current.find(o => o.name === name)?.id ?? (failed ? name : "")
    }

    function _identify(outputs) {
        const ids = outputs.map(o =>
            [o.make, o.model, o.serial].filter(s => s && s !== "Unknown").join(" ") || o.name)
        // Two of the same model without serial numbers: tell them apart by port.
        return ids.map((id, i) =>
            ids.indexOf(id) === ids.lastIndexOf(id) ? id : `${id} (${outputs[i].name})`)
    }

    function _parse(json) {
        const outputs = JSON.parse(json)
        const ids = _identify(outputs)
        return outputs.map((o, i) => {
            const modes = o.modes.map(m => ({ width: m.width, height: m.height, refresh: m.refresh }))
            const mode = o.modes.find(m => m.current) ?? o.modes.find(m => m.preferred)
                ?? o.modes[0] ?? { width: 1920, height: 1080, refresh: 60 }
            const known = current.find(c => c.id === ids[i])
            const base = {
                id: ids[i],
                name: o.name,
                make: o.make ?? "",
                model: o.model ?? "",
                serial: o.serial ?? "",
                label: [o.make, o.model].filter(s => s && s !== "Unknown").join(" "),
                modes: modes,
                enabled: o.enabled
            }
            // A monitor that is off reports no settings. Remember the last ones.
            if (!o.enabled && known)
                return Object.assign({}, known, base)
            return Object.assign(base, {
                width: mode.width,
                height: mode.height,
                refresh: mode.refresh,
                x: o.position?.x ?? 0,
                y: o.position?.y ?? 0,
                scale: o.scale ?? 1,
                transform: Math.max(0, _transforms.indexOf(o.transform ?? "normal")),
                vrr: o.adaptive_sync ?? false
            })
        }).sort((a, b) => a.name < b.name ? -1 : 1)
    }

    function _load(json) {
        const editing = dirty && !applying
        const before = current
        current = _parse(json)
        const arrived = !_ready || _key(before) !== _key(current)
            || mangoReloaded.running && !applying && !confirming
        _ready = true

        // Do not throw away edits because of an unrelated refresh, and keep them
        // on screen when mango refused them.
        if (arrived || !editing && !(applying && error !== "" && _purpose === "try"))
            draft = current
        if (!current.some(o => o.name === selectedName))
            selectedName = current[0]?.name ?? ""

        if (arrived) _arrived()
        else if (applying) _settled()
    }

    // Setups

    // The same for the same monitors, in any order and on any port.
    function _key(monitors) {
        return monitors.map(o => o.id).sort().join("\n")
    }

    function _setupFor(outputs) {
        return Config.displays.setups.find(s => _key(s.monitors) === _key(outputs))
    }

    function _remember() {
        const setup = {
            monitors: current.map(o => ({
                id: o.id, enabled: o.enabled, width: o.width, height: o.height,
                refresh: o.refresh, x: o.x, y: o.y, scale: o.scale,
                transform: o.transform, vrr: o.vrr
            }))
        }
        Config.displays.setups = Config.displays.setups
            .filter(s => _key(s.monitors) !== _key(current)).concat([setup])
    }

    // A different set of monitors is connected, or the shell just started.
    function _arrived() {
        // An unanswered change was meant for the previous monitors.
        applying = false
        secondsLeft = 0
        error = ""
        note = ""

        const setup = _setupFor(current)
        if (setup) {
            const target = current.map(o => _restored(o, setup.monitors.find(m => m.id === o.id)))
            // mango reports nothing about monitors that are off, so fill that in.
            current = current.map((o, i) =>
                o.enabled ? o : Object.assign({}, target[i], { enabled: false }))
            draft = current
            if (JSON.stringify(target) === JSON.stringify(current)) _writeRules()
            else _send(target, "restore")
        } else if (!current.some(o => o.enabled)) {
            // The only monitor that was on has been unplugged.
            _send(current.reduce((list, o) =>
                Layout.change(list, o.name, { enabled: true }), current), "restore")
        } else if (Config.displays.setups.length === 0) {
            // First run: what is on screen now is what the user has been using.
            keep()
        }
    }

    function _restored(o, saved) {
        const next = Object.assign({}, o, saved)
        const modes = o.modes.filter(m => m.width === next.width && m.height === next.height)
        if (modes.length > 0) {
            next.refresh = modes.reduce((a, b) =>
                Math.abs(b.refresh - next.refresh) < Math.abs(a.refresh - next.refresh) ? b : a).refresh
        } else if (o.modes.length > 0) {
            // Never force a resolution the monitor doesn't list.
            Object.assign(next, { width: o.width, height: o.height, refresh: o.refresh })
        }
        return next
    }

    // Saving

    function _rule(o, extra) {
        const listed = o.modes.some(m => m.width === o.width && m.height === o.height)
        // mango splits rules at commas, so leave out names that have one.
        const hardware = ["make", "model", "serial"]
            .filter(k => o[k] !== "" && !o[k].includes(",")).map(k => `,${k}:${o[k]}`).join("")
        return `monitor_rule=name:^${o.name}$${hardware},width:${o.width},height:${o.height}`
            + `,refresh:${o.refresh},x:${o.x},y:${o.y},scale:${o.scale}`
            + `,rr:${o.transform},vrr:${o.vrr ? 1 : 0}`
            + (listed ? "" : ",custom:1")
            + (o.enabled ? "" : ",disable:1")
            + extra.map(e => "," + e).join("")
    }

    function _writeRules() {
        if (!rulesLoaded) return
        const ours = ["name", "make", "model", "serial", "width", "height", "refresh", "x", "y", "scale",
                      "rr", "vrr", "custom", "disable"]
        const extras = {}
        // Leave comments, rules for other monitors, and options this page does
        // not know (hdr, icc, primary) as they are.
        const others = rules.text().split("\n").filter(line => {
            const match = line.match(/^\s*monitor_rule\s*=\s*(.*)$/)
            if (!match) return line.trim() !== ""
            const fields = match[1].split(",").map(f => f.trim())
            const value = key => fields.find(f => f.startsWith(key + ":"))?.slice(key.length + 1)
            const o = current.find(o => value("name")?.replace(/^\^|\$$/g, "") === o.name
                && ["make", "model", "serial"].every(k => (value(k) ?? o[k]) === o[k]))
            if (!o) return true
            extras[o.name] = fields.filter(f => !ours.includes(f.split(":")[0].trim()))
            return false
        })
        const text = others
            .concat(current.map(o => _rule(o, extras[o.name] ?? [])))
            .join("\n") + "\n"
        // Every write makes mango reload its config.
        if (text !== rules.text()) rules.setText(text)
    }

    Component.onCompleted: refresh()

    // Changes when a monitor is plugged in, or when another program such as
    // wlr-randr moves or resizes one.
    readonly property string _screens: Quickshell.screens
        .map(s => [s.name, s.x, s.y, s.width, s.height].join()).join(";")
    on_ScreensChanged: hotplug.restart()

    // These changes arrive in bursts, so wait for the last one.
    Timer {
        id: hotplug
        interval: 300
        onTriggered: {
            if (root.applying) restart()
            else root.refresh()
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.confirming
        onTriggered: {
            if (root.secondsLeft > 1) root.secondsLeft--
            else root.revert()
        }
    }

    Process {
        id: lister
        // Exit code 127 means wlr-randr is not installed.
        command: ["sh", "-c", "command -v wlr-randr >/dev/null || exit 127; exec wlr-randr --json"]
        stdout: StdioCollector { id: listing }
        onExited: code => {
            root.toolMissing = code === 127
            root.failed = code !== 0
            if (code === 0) {
                root._load(listing.text)
                return
            }
            root.applying = false
            if (!root.toolMissing) root.error = "Couldn't read the monitor list from mango."
        }
    }

    Process {
        id: setter
        stderr: StdioCollector { id: complaints }
        onExited: code => {
            if (code !== 0)
                root.error = "mango refused these settings. " + complaints.text.trim()
            root.refresh()
        }
    }

    FileView {
        id: confFile
        path: root.configDir + "/config.conf"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: {
            reload()
            mangoReloaded.restart()
        }
    }

    FileView {
        id: tomlFile
        path: root.configDir + "/config.toml"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: {
            reload()
            mangoReloaded.restart()
        }
    }

    // mango reloads its config when the file changes, and that turns on monitors
    // that were off. Until this runs out, the saved settings are put back.
    Timer {
        id: mangoReloaded
        interval: 3000
    }

    FileView {
        id: rules
        path: root.configDir + "/monitors.conf"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onSaveFailed: e => root.error = "Couldn't save monitors.conf: " + FileViewError.toString(e)
    }
}

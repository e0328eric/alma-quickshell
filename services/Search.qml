pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// What the launcher finds for `query`: apps, files, web searches, sums and commands.
//
// Files come from a list of every path in the chosen folders. It is made again each
// time the launcher opens, which takes a fraction of a second, and searched with grep.
Singleton {
    id: root

    readonly property var options: Config.launcher
    readonly property string home: Quickshell.env("HOME")

    property string query: ""
    property bool filesOnly: false

    // Best first: { key, title, detail, kind, icon, glyph, run(), folder, path }
    readonly property var results: Ui.launcherOn === "" ? [] : _results(query.trim())

    readonly property var allApps: [...DesktopEntries.applications.values]
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property var apps: !options.apps.enabled ? [] : allApps.filter(a =>
        options.apps.list.includes(a.id) === (options.apps.mode === "only"))

    // Launcher window

    function toggle() {
        if (Ui.launcherOn !== "") Ui.launcherOn = ""
        else Workspaces.withActive(_open)
    }

    function _open(monitor) {
        query = ""
        filesOnly = false
        Ui.launcherOn = monitor
        refreshFiles()
    }

    function launch(item) {
        if (!item) return
        if (item.stay) {
            item.run()
            return
        }
        Ui.launcherOn = ""
        _remember(item.key)
        item.run()
    }

    // Shows a file in its folder.
    function reveal(item) {
        if (!item?.path) return
        Ui.launcherOn = ""
        _openPath(item.path.replace(/\/[^\/]*\/?$/, "/"))
    }

    // Results

    function _results(text) {
        if (filesOnly) return _files(text, 200)
        if (text === "") return _suggestions()

        const words = text.toLowerCase()
        const ranked = apps.map(app => ({ app, score: _appScore(app, words) }))
            .filter(r => r.score >= 0)
            .sort((a, b) => b.score - a.score)
            .slice(0, 8)
            .map(r => _app(r.app))

        return [
            ..._sum(text), ..._command(text), ..._address(text), ..._site(text),
            ...ranked, ..._lock(words),
            ..._files(text, options.files.shown),
            ..._fallbacks(text)
        ]
    }

    // Before typing: what is opened most, then every app.
    function _suggestions() {
        const recent = Object.keys(history.uses)
            .sort((a, b) => _boost(b) - _boost(a))
            .map(key => {
                if (key.startsWith("file:")) return options.files.enabled ? _file(key.slice(5)) : null
                const app = apps.find(a => "app:" + a.id === key)
                return app ? _app(app) : null
            })
            .filter(item => item !== null)
            .slice(0, 6)
        return [...recent, ...apps.map(_app).filter(a => !recent.some(r => r.key === a.key))]
    }

    function _fallbacks(text) {
        const list = []
        const engine = options.web.sites.find(s => s.keyword === options.web.engine) ?? options.web.sites[0]
        if (options.web.enabled && engine) list.push({
            key: "search web", title: `Search ${engine.name} for “${text}”`, kind: "Web", glyph: "\u{F059F}",
            run: () => _openSite(engine, text)
        })
        if (options.files.enabled) list.push({
            key: "search files", title: `Search only files for “${text}”`, kind: "Tab", glyph: "\u{F0968}",
            stay: true, run: () => filesOnly = true
        })
        return list
    }

    // Apps

    function _app(app) {
        return {
            key: "app:" + app.id, title: app.name, detail: app.genericName || app.comment, kind: "App",
            icon: Quickshell.iconPath(app.icon, true), glyph: "\u{F08C6}",
            run: () => {
                if (app.runInTerminal) _inTerminal(app.command, app.workingDirectory)
                else app.execute()
            }
        }
    }

    function _appScore(app, words) {
        const others = [app.genericName, app.id.split(".").pop(), ...app.keywords]
        const score = Math.max(_match(app.name, words), ...others.map(o => _match(o, words) - 150))
        return score < 0 ? -1 : score + _boost("app:" + app.id)
    }

    // How well `words` (in lower case) fits a name. Negative when it does not.
    function _match(name, words) {
        const lower = name.toLowerCase()
        if (lower === "") return -1
        if (lower === words) return 1000
        if (lower.startsWith(words)) return 900 - Math.min(lower.length - words.length, 100)

        // Capitals start a word too: "LibreOffice".
        const parts = name.replace(/([a-z])([A-Z])/g, "$1 $2").toLowerCase().split(/[\s\-_.]+/).filter(p => p)
        const typed = words.split(/\s+/)
        if (typed.length > 1) {
            if (typed.every(t => parts.some(p => p.startsWith(t)))) return 780
            return typed.every(t => lower.includes(t)) ? 700 : -1
        }
        if (parts.some(p => p.startsWith(words))) return 800 - Math.min(lower.length, 60)
        // The start of every word: "vsc" or "vscode" for "Visual Studio Code".
        if (words.length > 1 && _startsWords(parts, words)) return 740 - Math.min(lower.length, 60)
        // First consonants: "ㅁㅁㅈ" for "메모장".
        if (/^[ㄱ-ㅎ]+$/.test(words) && _consonants(name).includes(words)) return 720
        return lower.includes(words) ? 600 - Math.min(lower.indexOf(words), 60) : -1
    }

    function _startsWords(parts, words) {
        if (words === "") return true
        return parts.some((part, i) => {
            for (let n = 1; n <= part.length && part.startsWith(words.slice(0, n)) && n <= words.length; n++)
                if (_startsWords(parts.slice(i + 1), words.slice(n))) return true
            return false
        })
    }

    function _consonants(text) {
        return text.replace(/[가-힣]/g, c =>
            "ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ"[Math.floor((c.charCodeAt(0) - 0xAC00) / 588)])
    }

    // Files

    readonly property string _index: Quickshell.cachePath("files")
    property var _found: []
    property int fileCount: 0
    property date filesRead
    readonly property bool readingFiles: indexer.running

    // Every word has to be in the path, and at least one in the name. Also: !word,
    // "two words", *.pdf, ext:jpg;png, file: and folder:
    readonly property var _filters: _parse(query.trim())
    on_FiltersChanged: _search()

    function _parse(text) {
        // grep and JavaScript read these the same way.
        const plain = s => s.replace(/[.*+?^${()|[\\]/g, "\\$&")
        const filters = []
        const names = []
        for (const token of text.match(/!?"[^"]+"?|[^\s"]+/g) ?? []) {
            const not = token.startsWith("!")
            const quoted = token.includes('"')
            const word = token.replace(/^!/, "").replace(/"/g, "")
            if (word === "") continue
            const add = pattern => filters.push({ pattern, not })
            if (word === "folder:") add("/$")
            else if (word === "file:") add("[^/]$")
            else if (/^ext:./.test(word)) add(`\\.(${word.slice(4).split(/[;,]/).filter(e => e).map(plain).join("|")})$`)
            else if (!quoted && /[*?]/.test(word)) add(`/${plain(word).replace(/\\\*/g, "[^/]*").replace(/\\\?/g, "[^/]")}/?$`)
            else {
                add(plain(word))
                if (!not && !word.includes("/")) names.push(plain(word))
            }
        }
        if (names.length > 0) filters.unshift({ pattern: `(${names.join("|")})[^/]*/?$`, not: false })
        return { filters, names }
    }

    function _search() {
        const wanted = Ui.launcherOn !== "" && options.files.enabled && _filters.filters.length > 0
            && (filesOnly || query.trim().length > 1)
        if (!wanted) return
        if (searcher.running) {
            searcher.again = true
            return
        }
        const args = [].concat(..._filters.filters.map(f => [f.not ? "-ivE" : "-iE", f.pattern]))
        // Names that start with a word go first, in case there are too many.
        const start = _filters.names.length > 0 ? `/(${_filters.names.join("|")})[^/]*/?$` : "^"
        searcher.command = ["sh", "-c", `
            narrow() {
                [ $# -eq 0 ] && { cat; return; }
                how=$1 what=$2; shift 2
                grep "$how" -- "$what" | narrow "$@"
            }
            index=$1 start=$2; shift 2
            grep -iE -- "$start" "$index" | narrow "$@" | head -n 1000
            narrow "$@" < "$index" | head -n 2000`,
            "sh", _index, start, ...args]
        searcher.running = true
    }

    Process {
        id: searcher
        property bool again: false
        stdout: StdioCollector {
            onStreamFinished: root._found = [...new Set(text.split("\n"))].filter(p => p)
        }
        onExited: {
            if (!again) return
            again = false
            root._search()
        }
    }

    function _files(text, count) {
        if (!options.files.enabled || text === "") return []
        // The last answer may still be for an earlier query.
        const filters = _filters.filters.map(f => ({ test: new RegExp(f.pattern, "i"), not: f.not }))
        if (filters.length === 0) return []
        const words = _filters.names.map(n => n.replace(/\\/g, "").toLowerCase())
        return _found.filter(p => filters.every(f => f.test.test(p) !== f.not))
            .map(path => ({ path, score: _fileScore(path, words) }))
            .sort((a, b) => b.score - a.score)
            .slice(0, count)
            .map(r => _file(r.path))
    }

    function _fileScore(path, words) {
        const parts = path.replace(/\/$/, "").split("/")
        const name = parts[parts.length - 1].toLowerCase()
        // In "photos cat" the last word is the most likely to be the name.
        const scores = words.map((w, i) => name.includes(w) ? _nameScore(name, w) + i * 1000 : 0).filter(s => s !== 0)
        let score = scores.length > 0 ? Math.max(...scores) + scores.length * 3000 : -name.length * 4
        if (parts.some(p => p.startsWith("."))) score -= 2500
        return score - parts.length * 60 + _boost("file:" + path) * 10
    }

    function _nameScore(name, word) {
        const at = name.indexOf(word)
        const extra = Math.min(name.length - word.length, 200)
        if (extra === 0) return 10000
        if (at === 0) return name.lastIndexOf(".") === word.length ? 9500 : 8000 - extra * 8
        return (/[^a-z0-9가-힣]/.test(name[at - 1]) ? 6000 : 4000) - at * 6 - extra * 5
    }

    function _file(path) {
        const folder = path.endsWith("/")
        const parts = path.replace(/\/$/, "").split("/")
        return {
            key: "file:" + path, path, title: parts[parts.length - 1],
            detail: parts.slice(0, -1).join("/").replace(home, "~"), kind: folder ? "Folder" : "File",
            glyph: folder ? "\u{F024B}" : "\u{F0214}", run: () => _openPath(path)
        }
    }

    function refreshFiles() {
        if (!options.files.enabled || indexer.running) return
        const full = p => p.replace(/^~(?=\/|$)/, home).replace(/(.)\/+$/, "$1")
        const skip = [].concat(...options.files.skip.map(s => ["-o", ...s.includes("/") ? ["-path", full(s)] : ["-iname", s]]))
        if (!options.files.hidden) skip.push("-o", "-name", ".*")
        indexer.command = ["sh", "-c", `
            umask 077; index=$1; shift
            find "$@" -prune -o -type d -printf '%d %p/\\n' -o -printf '%d %p\\n' 2>/dev/null |
                LC_ALL=C sort -n -s -k1,1 | cut -d' ' -f2- > "$index.new" &&
                mv "$index.new" "$index" && wc -l < "$index"`,
            "sh", _index, ...options.files.folders.map(full), "-mindepth", "1", "(", "-false", ...skip, ")"]
        indexer.running = true
    }

    readonly property string _fileOptions: JSON.stringify([options.files.enabled, options.files.folders,
        options.files.skip, options.files.hidden])
    on_FileOptionsChanged: indexSoon.restart()

    Timer {
        id: indexSoon
        interval: 300
        onTriggered: {
            if (indexer.running) restart()
            else root.refreshFiles()
        }
    }

    Process {
        id: indexer
        stdout: StdioCollector { id: indexed }
        onExited: {
            root.fileCount = parseInt(indexed.text) || 0
            root.filesRead = new Date()
            root._search()
        }
    }

    // Web

    function _openSite(site, text) {
        Quickshell.execDetached(["xdg-open", site.url.replace("{query}", encodeURIComponent(text))])
    }

    // "gh quickshell" searches the site with the keyword gh.
    function _site(text) {
        const [, keyword, rest] = text.match(/^(\S+)\s+(.+)$/) ?? []
        const site = options.web.enabled && options.web.sites.find(s => s.keyword !== "" && s.keyword === keyword)
        if (!site) return []
        return [{
            key: "site", title: `Search ${site.name} for “${rest}”`, kind: "Web", glyph: "\u{F059F}",
            run: () => _openSite(site, rest)
        }]
    }

    function _address(text) {
        // notes.txt is a file, not a website.
        const files = /\.(txt|md|pdf|docx?|xlsx?|pptx?|hwpx?|zip|gz|7z|png|jpe?g|gif|svg|mp[34]|mkv|qml|js|ts|py|rs|sh|json|toml|ya?ml|conf|c|h|cpp|html|css|csv|log)$/i
        const url = /^https?:\/\/\S+$/i.test(text) ? text
            : /^[\w-]+(\.[\w-]+)*\.[a-z]{2,}(:\d+)?(\/\S*)?$/i.test(text) && !files.test(text) ? "https://" + text : ""
        if (!options.web.enabled || url === "") return []
        return [{
            key: "address", title: `Open ${url}`, kind: "Web", glyph: "\u{F059F}",
            run: () => Quickshell.execDetached(["xdg-open", url])
        }]
    }

    // Sums and commands

    function _sum(text) {
        if (!options.calculator) return []
        const functions = ["sqrt", "cbrt", "abs", "round", "floor", "ceil", "sin", "cos", "tan", "asin", "acos",
            "atan", "log10", "log2", "exp", "min", "max"]
        const known = { pi: "Math.PI", e: "Math.E", ln: "Math.log", log: "Math.log10" }
        for (const f of functions) known[f] = "Math." + f

        const sum = text.replace(/^=/, "").replace(/×/g, "*").replace(/÷/g, "/").toLowerCase()
        // Only numbers, operators and the names above are ever run as code.
        if (!/^[\w\s.+\-*\/%^(),]+$/.test(sum) || !/\d|pi/.test(sum) || !/[+\-*\/%^(]/.test(sum.trim().slice(1)))
            return []
        const names = sum.match(/\b[a-z_]\w*/g) ?? []
        if (names.some(n => known[n] === undefined)) return []
        let value
        try {
            value = eval(sum.replace(/\b[a-z_]\w*/g, n => known[n]).replace(/\^/g, "**"))
        } catch (e) {
            return []
        }
        if (typeof value !== "number" || !isFinite(value)) return []
        const answer = String(Number(value.toPrecision(12)))
        return [{
            key: "sum", title: answer, detail: text, kind: "Copy", glyph: "\u{F00EC}",
            run: () => Quickshell.clipboardText = answer
        }]
    }

    function _lock(words) {
        if (_match("Lock screen", words) < 0) return []
        return [{ key: "lock", title: "Lock screen", kind: "Action", glyph: "\u{F033E}", run: () => Lock.lock() }]
    }

    function _command(text) {
        const command = text.startsWith(">") ? text.slice(1).trim() : ""
        if (!options.commands || command === "") return []
        return [{
            key: "command", title: command, detail: "Run in a terminal", kind: "Command", glyph: "\u{F018D}",
            run: () => _inTerminal(["sh", "-c", command + '\nexec "${SHELL:-sh}"'], home)
        }]
    }

    function _inTerminal(command, folder) {
        Quickshell.execDetached({
            command: [...options.terminal.split(" "), "-e", ...command], workingDirectory: folder || home
        })
    }

    function _openPath(path) {
        const app = path.endsWith("/") && options.files.folderApp || "xdg-open"
        Quickshell.execDetached([...app.split(" "), path])
    }

    // What gets opened, so that it can come up first. Kept out of the settings.

    function _remember(key) {
        if (!/^(app|file):/.test(key)) return
        const uses = Object.assign({}, history.uses)
        uses[key] = { count: Math.min((uses[key]?.count ?? 0) + 1, 20), last: Date.now() }
        // Forget the ones that matter least.
        for (const old of Object.keys(uses).sort((a, b) => uses[b].last - uses[a].last).slice(200)) delete uses[old]
        history.uses = uses
    }

    // From 0 to 300. Halves every two weeks without use.
    function _boost(key) {
        const use = history.uses[key]
        if (!use) return 0
        return Math.min(use.count * 40 + 60, 300) * Math.pow(0.5, (Date.now() - use.last) / 1.2e9)
    }

    function forget() {
        history.uses = {}
    }

    FileView {
        path: Quickshell.statePath("launcher.json")
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: history
            // "app:id" or "file:path" -> { count, last }
            property var uses: ({})
        }
    }
}

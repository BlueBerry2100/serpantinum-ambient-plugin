import QtQuick
import Quickshell.Io
import Qt.labs.folderlistmodel
import qs.sdk
import "Scenes.js" as Scenes

PluginMain {
    id: app
    readonly property alias catalog: downloads
    CatalogManager { id: downloads; app: app }
    readonly property alias shortcut: shortcutManager
    ShortcutManager { id: shortcutManager; app: app }
    readonly property url library: plugin ? "file://" + plugin.dataDir + "/" : ""
    property bool playing: false
    property int master: 45
    property var mix: ({})
    property var presets: []
    property string presetName: ""
    readonly property int presetIndex: presets.findIndex(p => p.name === presetName)
    readonly property bool modified: {
        if (presetIndex < 0) return false
        const p = presets[presetIndex]
        if (p.master !== master) return true
        for (let i = 0; i < sounds.count; ++i) {
            const k = sounds.get(i).key
            if (!!mix[k]?.on !== !!p.mix[k]?.on) return true
            if (mix[k]?.on && mix[k].level !== p.mix[k].level) return true
        }
        return false
    }
    function stepPreset(direction) {
        const n = presets.length
        if (!n) return
        const i = presetIndex < 0 ? (direction > 0 ? 0 : n - 1) : (presetIndex + direction + n) % n
        recall(presets[i])
    }
    property var errors: ({})
    property bool ready: false
    readonly property var tracks: sounds
    readonly property int selected: {
        let n = 0
        for (let i=0; i<sounds.count; ++i)
            if (mix[sounds.get(i).key]?.on) ++n
        return n
    }

    onLoaded: {
        const saved = plugin.setting("session", {})
        master = saved.master ?? 45
        mix = saved.mix || {}
        presets = plugin.setting("presets", [])
        presetName = saved.presetName || ""
        if (!sounds.count) for (const noise of builtinRows()) sounds.append(noise)
        ready = true
        refresh()
    }
    onUnloading: {
        if (saveTimer.running) persist()
        ready = false
        bridge.running = false
    }
    function persist() {
        saveTimer.stop()
        if (ready) plugin.setSetting("session", {master, mix, presetName})
    }
    Timer { id: saveTimer; interval: 400; onTriggered: app.persist() }
    function volume(n) {
        master = Math.max(0, Math.min(100, Math.round(n)))
        saveTimer.restart()
    }
    function change(key, on, level) {
        let next = Object.assign({}, mix)
        next[key] = {on, level: Math.round(level)}
        mix = next
        if (!selected) playing = false
        saveTimer.restart()
    }
    property var duplicates: ({})
    readonly property var packLabels: ({
        "user:Water/Soft rain.opus":"softRain", "user:Water/Slow surf.opus":"slowSurf",
        "user:Wind/Wind in reeds.opus":"reeds", "user:Wind/Valley breeze.opus":"breeze"
    })
    function groupLabel(name) {
        return name === "Water" ? plugin.t("water") : name === "Wind" ? plugin.t("wind") : name
    }
    function trackName(key, title, qualify = true) {
        if (!key.startsWith("user:")) return plugin.t(key, title)
        const index = Scenes.named(title)
        const label = packLabels[key] ? plugin.t(packLabels[key], title)
            : index < 0 ? title : plugin.t(Scenes.ids[index], title)
        const slash = key.indexOf("/")
        return qualify && slash > 0 && duplicates[key] ? label + " · " + groupLabel(key.slice(5, slash)) : label
    }
    function channelLevel(key) {
        return mix[key]?.level ?? 55
    }
    Connections {
        target: app.plugin
        function onTranslationsChanged() { if (app.connected) sync.restart() }
    }
    function toggleChannel(key) {
        const wasOn = !!mix[key]?.on
        change(key, !wasOn, channelLevel(key))
        if (!wasOn) { errors = {}; playing = true }
    }
    function toggle() {
        if (!selected && sounds.count) toggleChannel("white")
        else playing = !playing
    }
    function store(name) {
        name = name.trim()
        if (!name || !selected) return
        presetName = name
        saveTimer.restart()
        presets = [{name, master, mix}].concat(presets.filter(p => p.name !== name))
        plugin.setSetting("presets", presets)
    }
    function remove(name) {
        if (presetName === name) { presetName = ""; saveTimer.restart() }
        presets = presets.filter(p => p.name !== name)
        plugin.setSetting("presets", presets)
    }
    function recall(p) {
        presetName = p.name
        master = p.master
        mix = p.mix
        playing = selected > 0
        saveTimer.restart()
    }

    ListModel { id: sounds }
    property var folders: []
    readonly property var filters: ["*.mp3","*.wav","*.flac","*.ogg","*.opus","*.aac","*.m4a"]
    component Directory: FolderListModel {
        showDirs: false
        showDotAndDotDot: false
        caseSensitive: false
        nameFilters: app.filters
        onCountChanged: scan.restart()
        onStatusChanged: scan.restart()
        onDataChanged: scan.restart()
    }
    Directory {
        id: files
        folder: app.library
        showDirs: true
    }
    Instantiator {
        id: watchers
        model: app.folders
        delegate: Directory {
            required property var modelData
            folder: modelData.url
        }
        onObjectAdded: scan.restart()
    }
    Timer { id: scan; interval: 250; onTriggered: app.refresh() }

    function appendFiles(rows, source, group) {
        for (let i = 0; i < source.count; ++i) {
            if (source.get(i, "fileIsDir")) continue
            const file = source.get(i, "fileName")
            const path = group ? group + "/" + file : file
            rows.push({key:"user:" + path, group, title:file.replace(/\.[^.]+$/, ""),
                       url:String(source.get(i, "fileUrl"))})
        }
    }

    // Follow an unambiguous move from the old flat library into a folder.
    // Never merge two tracks just because they share a filename.
    function migrateFlatKeys(rows) {
        const paths = new Map()
        for (const row of rows) {
            const flat = "user:" + row.key.slice(5).split("/").pop()
            paths.set(flat, paths.has(flat) ? "" : row.key)
        }
        function migrate(source) {
            let result = source
            for (const key of Object.keys(source)) {
                const dest = paths.get(key)
                if (!dest || dest === key || source[dest]) continue
                if (result === source) result = Object.assign({}, source)
                result[dest] = source[key]
                delete result[key]
            }
            return result
        }
        const updated = migrate(mix)
        if (mix !== updated) { mix = updated; saveTimer.restart() }
        const next = presets.map(p => {
            const changed = migrate(p.mix)
            return changed === p.mix ? p : Object.assign({}, p, {mix:changed})
        })
        if (next.some((p,i) => p !== presets[i])) {
            presets = next
            plugin.setSetting("presets", presets)
        }
    }
    function builtinRows() {
        return [
            {key:"white", group:"/noise", title:"Белый шум", url:plugin.dir+"noise/white.opus"},
            {key:"pink", group:"/noise", title:"Розовый шум", url:plugin.dir+"noise/pink.opus"},
            {key:"brown", group:"/noise", title:"Коричневый шум", url:plugin.dir+"noise/brown.opus"}
        ]
    }
    function refresh() {
        if (!ready || files.status !== FolderListModel.Ready) return
        const dirs = []
        for (let i = 0; i < files.count; ++i) {
            if (files.get(i, "fileIsDir"))
                dirs.push({name:files.get(i,"fileName"), url:String(files.get(i,"fileUrl"))})
        }
        if (JSON.stringify(dirs) !== JSON.stringify(folders)) {
            folders = dirs
            scan.restart()
            return
        }
        const rows = []
        appendFiles(rows, files, "")
        for (let i = 0; i < folders.length; ++i) {
            const child = watchers.objectAt(i)
            if (!child || child.status !== FolderListModel.Ready) return
            appendFiles(rows, child, folders[i].name)
        }
        const titles = new Map()
        const repeated = {}
        for (const row of rows) {
            const id = row.title.toLowerCase()
            if (titles.has(id)) {
                repeated[titles.get(id)] = true
                repeated[row.key] = true
            }
            titles.set(id, row.key)
        }
        duplicates = repeated
        migrateFlatKeys(rows)
        rows.push(...builtinRows())
        const keys = new Set(rows.map(r => r.key))
        for (let i=sounds.count-1; i>=0; --i)
            if (!keys.has(sounds.get(i).key)) sounds.remove(i)
        rows.forEach((r,i) => {
            if (i < sounds.count && sounds.get(i).key === r.key) return
            for (let j=i+1; j<sounds.count; ++j) {
                if (sounds.get(j).key === r.key) {
                    sounds.move(j, i, 1)
                    return
                }
            }
            sounds.insert(i,r)
        })
        if (!selected) playing = false
        sync.restart()
    }
    property string route: ""
    property string issue: ""
    property string dependency: ""
    readonly property bool canRun: !!plugin && plugin.permissions.has("exec")
    onCanRunChanged: {
        if (canRun || !ready || !startedOnce) return
        startedOnce = false
        playing = false
        issue = "permission"
        dependency = ""
        bridge.running = false
    }
    property bool connected: false
    property bool startedOnce: false
    property bool stopped: false
    onPlayingChanged: {
        if (playing) {
            stopped = false
            startedOnce = true
            dependency = ""
            issue = ""
            errors = {}
        }
        sync.restart()
    }
    onMasterChanged: sync.restart()
    onMixChanged: sync.restart()
    function snapshot() {
        const tracks = []
        for (let i=0; i<sounds.count; ++i) {
            const row = sounds.get(i)
            if (mix[row.key]?.on)
                tracks.push({key:row.key, title:trackName(row.key, row.title), url:row.url, level:mix[row.key].level})
        }
        return {tracks, playing, master, stopped, album:plugin.t("description")}
    }
    function send() {
        if (!ready || !startedOnce) return
        if (!canRun) {
            playing = false
            startedOnce = false
            issue = "permission"
            return
        }
        if (!bridge.running) {
            bridge.running = true
            startup.restart()
        }
        if (connected) bridge.write(JSON.stringify(snapshot()) + "\n")
    }
    Timer { id: sync; interval: 25; onTriggered: app.send() }
    Timer {
        id: startup
        interval: 8000
        onTriggered: {
            if (app.connected || !app.startedOnce) return
            app.startedOnce = false
            app.playing = false
            app.dependency = "python3"
            app.issue = "error"
            bridge.running = false
        }
    }
    Process {
        id: bridge
        command: ["python3", "-B", "-u", app.plugin.path + "/player.py"]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let m
                try { m = JSON.parse(line) } catch (_) { return }
                if (m.ready) { startup.stop(); app.connected = true; app.send() }
                if (m.missing) {
                    const packages = {numpy: "NumPy", gi: "PyGObject"}
                    app.dependency = packages[m.missing] || m.missing
                    app.issue = m.pythonPackage ? "missingPackage" : "error"
                }
                if (m.route) app.route = m.route
                if (m.error) {
                    const errors = Object.assign({},app.errors)
                    errors[m.error] = true
                    app.errors = errors
                }
                if (m.volume !== undefined) app.volume(m.volume)
                if (m.action === "PlayPause") app.toggle()
                if (m.action === "Play" && !app.playing) app.toggle()
                if (m.action === "Pause") app.playing = false
                if (m.action === "Stop") {
                    app.playing = false
                    app.stopped = true
                    sync.restart()
                }
                if (m.action === "Raise") app.plugin.windows.open("mixer")
            }
        }
        onExited: {
            startup.stop()
            app.connected = false
            app.startedOnce = false
            app.route = ""
            if (app.ready) {
                app.playing = false
                if (!app.issue) app.issue = "retry"
            }
        }
    }
    Ipc {
        function toggle() { app.toggle() }
        function volume(percent: string) {
            const value = Number(percent)
            if (Number.isFinite(value)) app.volume(value)
        }
        function status(): string {
            return JSON.stringify({playing:app.playing, selected:app.selected, master:app.master,
                route:app.route, connected:app.connected, error:app.issue, errors:app.errors,
                tracks:sounds.count, groups:folders.length, presets:app.presets.length})
        }
    }
}

import QtQuick
import Quickshell.Io

Item {
    id: manager
    required property var app
    readonly property string wm: app.plugin?.compositor?.name || ""
    readonly property bool available: app.ready && app.canRun && wm !== "" && app.plugin.permissions.has("compositor")
    readonly property string marker: "shortcutInitialized_" + wm
    readonly property bool busy: helper.running
    property string keys: ""
    property string status: ""
    property string initialError: ""
    property string action: ""
    signal refreshed()

    onAvailableChanged: {
        if (!available) {
            helper.running = false
            return
        }
        Qt.callLater(initialize)
    }
    function initialize() {
        if (available && !app.plugin.setting(marker, false)) run("auto")
    }
    function run(mode, value = "") {
        if (!available || busy) return
        action = mode
        status = ""
        helper.command = ["python3", "-B", app.plugin.path + "/shortcut.py", wm, mode, value, keys]
        helper.running = true
    }
    Process {
        id: helper
        stdout: StdioCollector {
            onStreamFinished: {
                if (!manager.available) return
                let result = {}
                try { result = JSON.parse(text) } catch (_) { result.error = "format" }
                const mode = manager.action
                if (result.error) {
                    manager.status = result.error === "conflict" ? "keyTaken"
                        : result.error === "invalid" ? "keyInvalid" : "keyError"
                    if (mode === "auto") manager.initialError = manager.status
                } else {
                    manager.keys = result.keys
                    manager.status = mode === "set" ? "saved" : mode === "remove" ? "deleted" : ""
                    if (mode === "read" && !result.keys) manager.status = manager.initialError
                    else manager.initialError = ""
                    manager.refreshed()
                }
                if (mode === "auto" || (!result.error && mode !== "read"))
                    manager.app.plugin.setSetting(manager.marker, true)
            }
        }
    }
}

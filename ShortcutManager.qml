import QtQuick
import Quickshell.Io

Item {
    id: manager
    required property var app
    readonly property string wm: app.plugin?.compositor?.name || ""
    readonly property bool available: app.ready && app.canRun && wm !== "" && app.plugin.permissions.has("compositor")
    readonly property bool busy: helper.running
    property string keys: ""
    property string status: ""
    property string action: ""
    signal refreshed()

    onAvailableChanged: if (!available) helper.running = false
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
                } else {
                    manager.keys = result.keys
                    manager.status = mode === "set" ? "saved" : mode === "remove" ? "deleted" : ""
                    manager.refreshed()
                }
            }
        }
    }
}

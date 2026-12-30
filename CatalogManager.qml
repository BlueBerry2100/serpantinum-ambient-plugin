import QtQuick
import Quickshell.Io

Item {
    id: manager
    required property var app
    readonly property bool allowed: app.ready && app.canRun
    readonly property bool online: allowed && app.plugin.permissions.has("network")
    readonly property bool busy: process.running
    property string action: ""
    property var rows: []
    property string status: ""
    property string release: ""
    property real progress: 0
    property string current: ""
    property bool received: false
    onAllowedChanged: if (!allowed) process.running = false
    onOnlineChanged: if (!online && (action === "install" || action === "refresh")) process.running = false

    function start(mode, ids = []) {
        if (busy || !allowed || (!online && ["install","refresh"].includes(mode))) return
        action = mode
        status = ""
        current = ""
        progress = 0
        received = false
        process.command = ["python3","-B","-u",app.plugin.path + "/catalog.py",
                           app.plugin.dataDir, mode].concat(ids)
        process.running = true
    }
    function cancel() {
        process.running = false
    }
    Process {
        id: process
        stdout: SplitParser {
            onRead: line => {
                let msg
                try { msg = JSON.parse(line) } catch (_) { return }
                if (msg.error) manager.status = msg.error
                if (msg.total) {
                    manager.progress = msg.done / msg.total
                    manager.current = msg.current
                }
                if (msg.rows) {
                    manager.received = true
                    manager.rows = msg.rows
                    manager.release = msg.release
                    if (!manager.status && manager.action !== "list")
                        manager.status = manager.action === "remove" ? "deleted" : "done"
                }
            }
        }
        onExited: {
            if (!manager.received && !manager.status) manager.status = "catalogError"
            if (!manager.received && manager.allowed && manager.action !== "list")
                Qt.callLater(() => manager.start("list"))
        }
    }
}

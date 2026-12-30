import QtQuick
import qs.sdk

PluginWindow {
    id: win
    property bool browsing: false
    implicitWidth: Math.min(plugin.s(432), screen.width - plugin.s(16))
    implicitHeight: Math.min(plugin.s(648), screen.height - plugin.s(90))
    keyboardFocus: true
    visible: true
    layer: "overlay"
    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        onActivated: { if (win.browsing) win.browsing = false; else win.close() }
    }
    ControlsPanel {
        id: panel
        visible: !win.browsing
        onCatalogRequested: win.browsing = true
        anchors.fill: parent
        context: win.plugin
        focus: true
        onCloseRequested: win.close()
    }
    Catalog {
        anchors.fill: parent
        visible: win.browsing
        context: win.plugin
        onBack: win.browsing = false
    }
}

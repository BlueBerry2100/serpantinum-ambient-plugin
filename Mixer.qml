import QtQuick
import qs.sdk

PluginWindow {
    id: win
    implicitWidth: Math.min(plugin.s(566), screen.width - plugin.s(16))
    implicitHeight: Math.min(plugin.s(690), screen.height - plugin.s(90))
    keyboardFocus: true
    visible: true
    layer: "overlay"
    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        onActivated: win.close()
    }
    ControlsPanel {
        id: panel
        anchors.fill: parent
        context: win.plugin
        focus: true
        onCloseRequested: win.close()
    }
}

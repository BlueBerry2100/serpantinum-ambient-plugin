import QtQuick
import Quickshell.Wayland
import qs.sdk

PluginWindow {
    id: win
    implicitWidth: Math.min(plugin.s(566), screen.width - plugin.s(16))
    implicitHeight: Math.min(plugin.s(690), screen.height - plugin.s(90))
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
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
        Component.onCompleted: Qt.callLater(() => {
            if (typeof win.requestActivate === "function") win.requestActivate()
            panel.forceActiveFocus()
        })
    }
}

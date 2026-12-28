import QtQuick
import qs.sdk

BarFace {
    id: bar
    padding: 0
    tooltip: ""
    readonly property bool playing: !!plugin?.main?.playing
    readonly property color accent: themeAccent("p:blueberry.ambient/mix")

    onClicked: toggleWindow("mixer")
    onMiddleClicked: if (!isPreview) plugin.main?.toggle()
    onScrolled: delta => { if (!isPreview && plugin.main) plugin.main.volume(plugin.main.master + Math.sign(delta)*5) }

    Rectangle {
        width: bar.isVertical ? Math.min(bar.barHeight, bar.s(30)) : bar.s(bar.isCompact ? 34 : 38)
        height: bar.s(bar.isCompact ? 28 : 30)
        radius: Math.max(0, bar.plugin.theme.borderRadius - bar.s(2))
        color: bar.playing
            ? (bar.isCompact ? Qt.lighter(bar.accent, 1.08) : bar.accent)
            : (bar.isCompact ? Qt.lighter(bar.plugin.theme.surface0, 1.18) : bar.plugin.theme.surface0)
        Behavior on color { ColorAnimation { duration: 150 } }

        PluginIcon {
            anchors.centerIn: parent
            text: "󰞍"
            font.pixelSize: bar.s(bar.isCompact ? 15 : 16)
            color: bar.playing ? bar.plugin.theme.base : bar.plugin.theme.text
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }
}

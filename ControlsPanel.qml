import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.sdk
import "Scenes.js" as Scenes

PluginCard {
    id: panel
    signal closeRequested()
    required property var context
    readonly property string problem: !app.issue ? "" : app.issue === "missingPackage"
        ? tr("missingPackage").replace("{name}", app.dependency)
        : tr(app.issue) + (app.dependency ? " · " + app.dependency : "")
    property bool compact: false
    readonly property var app: context.main
    readonly property var t: context.theme
    function tr(key) { return context.t(key) }
    LayoutMirroring.enabled: tr("direction") === "rtl"
    LayoutMirroring.childrenInherit: true
    property bool editShortcut: false
    property bool picking: false
    readonly property bool hasPresets: app.presets.length > 0
    onHasPresetsChanged: if (!hasPresets) picking = false

    // Keep delegates alive during volume changes, even while a slider is grabbed.
    ListModel { id: selectedTracks }
    readonly property string selectedRows: {
        if (!compact) return "[]"
        const rows = []
        for (let i = 0; i < app.tracks.count; ++i) {
            const track = app.tracks.get(i)
            if (app.mix[track.key]?.on) rows.push({key:track.key, title:track.title, originalIndex:i})
        }
        return JSON.stringify(rows)
    }
    function refreshSelection() {
        const rows = JSON.parse(selectedRows)
        selectedTracks.clear()
        for (const row of rows) selectedTracks.append(row)
        if (compact) grid.positionViewAtBeginning()
    }
    onSelectedRowsChanged: Qt.callLater(refreshSelection)
    Component.onCompleted: if (compact) Qt.callLater(refreshSelection)

    function s(x) { return context.s(x) }
    baseColor: compact ? t.surface0 : t.base
    property string deleting: ""
    property string message: ""
    function hint(msg) { message = msg; clear.restart() }
    Timer { id: clear; interval: 2800; onTriggered: panel.message = "" }

    // PluginSlider consumes the wheel internally. Intercept only scrolling,
    // leaving press, drag, keyboard and double-click to the SDK.
    component Level: PluginSlider {
        required property int amount
        property bool channel: false
        from: 0
        to: 100
        stepSize: 1
        defaultValue: channel ? 55 : 45
        showValueBubble: false
        LayoutMirroring.enabled: false
        Layout.fillWidth: true
        Layout.minimumWidth: panel.s(36)
        Layout.preferredWidth: panel.s(100)
        // The SDK assigns value on movement, so sync external preset changes too.
        Component.onCompleted: value = amount
        onAmountChanged: value = amount
        MouseArea {
            anchors.fill: parent
            z: 100
            acceptedButtons: Qt.NoButton
            onWheel: wheel => {
                wheel.accepted = true
                if (!grid.visible || grid.contentHeight <= grid.height) return
                const dy = wheel.pixelDelta.y || wheel.angleDelta.y * panel.s(48) / 120
                grid.cancelFlick()
                grid.contentY = Math.max(grid.originY, Math.min(grid.originY + grid.contentHeight - grid.height, grid.contentY - dy))
            }
        }
    }
    component Percent: PluginText {
        Layout.preferredWidth: panel.s(36)
        horizontalAlignment: Text.AlignRight
        font.pixelSize: panel.s(12)
        color: panel.t.subtext1
    }
    function styleFor(title, index) {
        const named = Scenes.named(title)
        if (title === "Белый шум") return 0
        if (title === "Розовый шум") return 1
        if (title === "Коричневый шум") return 2
        if (named >= 0) return 4 + named
        if (/рек|ручей|мор[ея]|волн|вод|rain|дожд|river|ocean/i.test(title)) return 1
        if (/лес|ветер|птиц|wood|bird|forest/i.test(title)) return 2
        if (/огонь|кост[её]р|камин|fire/i.test(title)) return 3
        return index % 4
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: panel.s(panel.compact ? 10 : 16)
        spacing: panel.s(panel.compact ? 6 : 11)
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: panel.s(panel.compact ? 38 : 105)
            radius: panel.t.borderRadius
            color: panel.compact ? "transparent" : panel.t.mantle
            Landscape {
                anchors.fill: parent
                visible: !panel.compact
                ground: panel.t.mantle
                ink: panel.t.mauve
                kind: 2
                banner: true
                live: panel.app.playing
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: panel.s(panel.compact ? 0 : 16)
                anchors.rightMargin: panel.s(panel.compact ? 0 : 10)
                spacing: panel.s(panel.compact ? 4 : 12)
                PluginIconButton {
                    size: panel.s(panel.compact ? 32 : 50)
                    Layout.maximumWidth: size
                    cornerRadius: size/2
                    iconFontSize: panel.s(panel.compact ? 17 : 25)
                    icon: panel.app.playing ? "󰏤" : "󰐊"
                    accentColor: panel.t.mauve
                    textColor: panel.t.crust
                    onClicked: {
                        if (panel.compact && !panel.app.selected) panel.context.windows.open("mixer")
                        else panel.app.toggle()
                    }
                }
                PluginIconButton {
                    visible: panel.compact && panel.hasPresets
                    icon: "󰅁"
                    size: panel.s(26)
                    onClicked: { panel.picking = false; panel.app.stepPreset(-1) }
                }
                Item {
                    visible: panel.compact
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Column {
                        anchors.centerIn: parent
                        width: parent.width
                        PluginText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.bold: true
                            font.pixelSize: panel.s(13)
                            text: panel.app.presetIndex >= 0 ? panel.app.presetName + (panel.app.modified ? " *" : "") : "Ambient"
                        }
                        PluginText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: panel.s(10)
                            color: panel.t.mauve
                            elide: Text.ElideRight
                            text: !panel.hasPresets ? panel.tr("create") : panel.picking ? panel.tr("sounds")+" ↑" : panel.tr("presets")+" ↓"
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (panel.hasPresets) panel.picking = !panel.picking
                            else panel.context.windows.open("mixer")
                        }
                    }
                }
                PluginIconButton {
                    visible: panel.compact && panel.hasPresets
                    icon: "󰅂"
                    size: panel.s(26)
                    onClicked: { panel.picking = false; panel.app.stepPreset(1) }
                }
                ColumnLayout {
                    visible: !panel.compact
                    Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                    Layout.fillWidth: false
                    spacing: panel.s(3)
                    PluginText {
                        text: "Ambient"
                        font.bold: true
                        font.pixelSize: panel.s(panel.compact ? 16 : 24)
                    }
                    PluginText {
                        visible: !panel.compact
                        text: panel.app.issue ? panel.problem : (panel.tr(panel.app.playing ? "playing" : "paused") + "  ·  " + panel.tr("selected") + " " + panel.app.selected + (panel.app.playing && panel.app.route === "serpantinum_sink" ? "  ·  EQ" : ""))
                        font.pixelSize: panel.s(11)
                        color: panel.t.subtext1
                    }
                }
                Item { visible: !panel.compact; Layout.fillWidth: true }
                PluginIconButton {
                    visible: !panel.compact
                    icon: "󰅖"
                    onClicked: panel.closeRequested()
                }
                PluginIconButton {
                    visible: panel.compact
                    icon: "󰒓"
                    onClicked: panel.context.windows.toggle("mixer")
                }
            }
        }
        PluginText {
            visible: panel.compact && panel.problem !== ""
            Layout.fillWidth: true
            text: panel.problem
            wrapMode: Text.Wrap
            color: panel.t.text
            font.pixelSize: panel.s(11)
        }
        RowLayout {
            spacing: panel.s(9)
            PluginIcon { text: "󰕾"; color: panel.t.mauve; Layout.preferredWidth: panel.s(28) }
            Level { amount: panel.app.master; onMoved: val => panel.app.volume(val) }
            Percent { text: panel.app.master + "%" }
        }
        RowLayout {
            visible: !panel.compact
            PluginText { text: panel.tr("sounds")+" · " + grid.count; font.bold: true; Layout.fillWidth: true }
            PluginIconButton {
                icon: ""
                onClicked: {
                    panel.editShortcut = !panel.editShortcut
                    if (panel.editShortcut) panel.app.shortcut.run("read")
                }
            }
            PluginButton {
                text: panel.tr("folder")
                icon: "󰉋"
                onClicked: panel.context.openUrl(String(panel.app.library))
            }
        }
        ColumnLayout {
            visible: !panel.compact && panel.editShortcut
            Layout.fillWidth: true
            spacing: panel.s(4)
            readonly property var manager: panel.app.shortcut
            id: editor
            PluginText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.pixelSize: panel.s(12)
                color: panel.t.mauve
                text: panel.tr("shortcut") + "  ·  " + (editor.manager.keys || "—")
                    + (!editor.manager.available ? " · " + panel.tr("keyPermission")
                       : editor.manager.status ? " · " + panel.tr(editor.manager.status) : "")
            }
            RowLayout {
                enabled: editor.manager.available && !editor.manager.busy
                PluginInput {
                    id: keyField
                    Layout.fillWidth: true
                    maximumLength: 60
                    placeholderText: "Super + Shift + A"
                    Connections {
                        target: editor.manager
                        function onRefreshed() { keyField.text = editor.manager.keys || "Super + Shift + A" }
                    }
                }
                PluginButton {
                    text: panel.tr("save")
                    enabled: keyField.text.trim() !== ""
                    onClicked: editor.manager.run("set", keyField.text)
                }
                PluginIconButton {
                    icon: "󰆴"
                    enabled: editor.manager.keys !== ""
                    onClicked: editor.manager.run("remove")
                }
            }
        }
        ListView {
            visible: panel.compact && panel.picking
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: panel.s(4)
            model: visible ? panel.app.presets : []
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: PluginButton {
                required property var modelData
                required property int index
                width: ListView.view.width - panel.s(8)
                height: panel.s(32)
                text: modelData.name
                maxTextWidth: width - panel.s(36)
                accentColor: index === panel.app.presetIndex ? panel.t.mauve : panel.t.surface0
                textColor: index === panel.app.presetIndex ? panel.t.base : panel.t.text
                onClicked: { panel.app.recall(modelData); panel.picking = false }
            }
        }
        Item {
            visible: panel.compact && !panel.picking && selectedTracks.count === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            PluginButton {
                anchors.centerIn: parent
                text: panel.tr("choose")
                onClicked: panel.context.windows.open("mixer")
            }
        }
        GridView {
            id: grid
            visible: !panel.compact || (!panel.picking && selectedTracks.count > 0)
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: width / (panel.compact ? Math.max(1, Math.min(count, 3)) : 3)
            cellHeight: panel.compact || count <= 3 || height < panel.s(290) ? height : height / 2
            model: panel.compact ? selectedTracks : panel.app.tracks
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: Item {
                id: tile
                required property string key
                required property string title
                required property int index
                readonly property bool chosen: !!panel.app.mix[key]?.on
                readonly property int level: panel.app.channelLevel(key)
                readonly property int style: panel.styleFor(title, panel.compact ? selectedTracks.get(index)?.originalIndex ?? index : index)
                readonly property color baseTint: [panel.t.sapphire,panel.t.pink,panel.t.green,panel.t.peach,
                    panel.t.peach,panel.t.yellow,panel.t.mauve,panel.t.blue,panel.t.text,
                    panel.t.teal,panel.t.yellow,panel.t.sapphire,panel.t.green,panel.t.blue,
                    panel.t.peach,panel.t.mauve,panel.t.red,panel.t.peach,panel.t.pink][style]
                readonly property color tint: {
                    const lum = c => c.r*0.21 + c.g*0.72 + c.b*0.07
                    if (Math.abs(lum(baseTint) - lum(panel.t.mantle)) > 0.48) return baseTint
                    return Qt.tint(baseTint,Qt.alpha(panel.t.text,0.48))
                }
                width: grid.cellWidth
                height: grid.cellHeight
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: panel.s(panel.compact ? 2 : 4)
                    color: tile.chosen || tap.containsMouse
                        ? (panel.compact ? panel.t.surface2 : panel.t.surface1)
                        : (panel.compact ? panel.t.surface1 : panel.t.surface0)
                    radius: panel.t.borderRadius
                    Behavior on color { ColorAnimation { duration: 160 } }
                    Landscape {
                        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 1 }
                        height: Math.max(0,parent.height-panel.s(panel.compact ? 58 : 70))
                        kind: tile.style
                        ground: parent.color
                        ink: tile.chosen || tap.containsMouse ? tile.tint : Qt.alpha(tile.tint,0.72)
                        live: panel.enabled && tile.chosen && panel.app.playing && tile.y + tile.height > grid.contentY && tile.y < grid.contentY + grid.height
                    }
                    Rectangle {
                        anchors { top: parent.top; left: parent.left; margins: panel.s(7) }
                        visible: !panel.compact || tile.height >= panel.s(94)
                        width: panel.s(panel.compact ? 19 : 26)
                        height: width
                        radius: width/2
                        color: tile.chosen ? tile.tint : panel.t.surface0
                        PluginIcon {
                            anchors.centerIn: parent
                            text: tile.chosen ? "󰄬" : "󰐕"
                            color: tile.chosen ? panel.t.crust : panel.t.text
                            font.pixelSize: panel.s(panel.compact ? 12 : 15)
                        }
                    }
                    ColumnLayout {
                        anchors { bottom: parent.bottom; left: parent.left; right: parent.right; margins: panel.s(panel.compact ? 7 : 12) }
                        spacing: panel.s(panel.compact ? 5 : 10)
                        RowLayout {
                            PluginText {
                                Layout.fillWidth: true
                                font.pixelSize: panel.s(panel.compact ? 10 : 12)
                                font.bold: tile.chosen
                                text: panel.app.errors[tile.key] ? panel.tr("error") : panel.app.trackName(tile.key, tile.title)
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: tile.chosen ? panel.t.text : panel.t.subtext1
                            }
                        }
                        RowLayout {
                            spacing: panel.s(3)
                            Level {
                                channel: true
                                amount: tile.level
                                accentColor: tile.chosen ? tile.tint : panel.t.overlay0
                                onMoved: val => panel.app.change(tile.key, tile.chosen, val)
                            }
                            Percent { visible: !panel.compact; text: tile.level + "%" }
                        }
                    }
                    MouseArea {
                        id: tap
                        anchors.fill: parent
                        anchors.bottomMargin: panel.s(panel.compact ? 34 : 41)
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onClicked: panel.app.toggleChannel(tile.key)
                    }
                }
            }
        }
        RowLayout {
            visible: !panel.compact
            PluginText { text: panel.tr("presets"); font.bold: true; Layout.fillWidth: true }
            PluginText { Layout.maximumWidth: panel.width * 0.57; elide: Text.ElideRight; text: panel.message; color: panel.t.mauve; font.pixelSize: panel.s(11) }
        }
        ListView {
            visible: !panel.compact
            Layout.fillWidth: true
            Layout.preferredHeight: panel.s(38)
            orientation: ListView.Horizontal
            spacing: panel.s(6)
            clip: true
            model: panel.app.presets
            ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }
            PluginText {
                width: parent.width
                elide: Text.ElideRight
                visible: !parent.count
                anchors.verticalCenter: parent.verticalCenter
                text: panel.tr("empty")
                color: panel.t.subtext0
                font.pixelSize: panel.s(12)
            }
            delegate: Row {
                required property var modelData
                spacing: panel.s(2)
                PluginButton {
                    text: modelData.name
                    maxTextWidth: panel.s(175)
                    onClicked: {
                        panel.deleting = ""
                        panel.app.recall(modelData)
                        if (!panel.app.selected) panel.hint(panel.tr("missing"))
                    }
                }
                PluginIconButton {
                    icon: panel.deleting === modelData.name ? "󰄬" : "󰆴"
                    textColor: panel.deleting === modelData.name ? panel.t.red : panel.t.subtext0
                    onClicked: {
                        if (panel.deleting === modelData.name) {
                            panel.app.remove(modelData.name)
                            panel.deleting = ""
                            panel.hint(panel.tr("deleted"))
                        } else {
                            panel.deleting = modelData.name
                            panel.hint(panel.tr("confirm"))
                            undo.restart()
                        }
                    }
                    Timer { id: undo; interval: 2800; onTriggered: panel.deleting = "" }
                }
            }
        }
        RowLayout {
            visible: !panel.compact
            PluginInput {
                id: nameField
                Layout.fillWidth: true
                maximumLength: 40
                placeholderText: panel.tr("name")
                function saveMix() {
                    if (!panel.app.selected) return panel.hint(panel.tr("choose"))
                    if (!text.trim()) return panel.hint(panel.tr("enter"))
                    panel.app.store(text)
                    text = ""
                    panel.hint(panel.tr("saved"))
                }
                onAccepted: saveMix()
            }
            PluginButton {
                text: panel.app.presets.some(p => p.name === nameField.text.trim()) ? panel.tr("update") : panel.tr("save")
                onClicked: nameField.saveMix()
            }
        }
    }
}

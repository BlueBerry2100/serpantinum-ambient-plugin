import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk

PluginCard {
    id: page
    required property var context
    signal back()
    readonly property var manager: context.main.catalog
    readonly property var t: context.theme
    readonly property var pending: manager.rows.filter(r => r.status === "new" || r.status === "update")
    property string confirm: ""
    function tr(key) { return context.t(key) }
    function s(n) { return context.s(n) }
    function mb(rows) { return (rows.reduce((n,r) => n+r.size, 0)/1048576).toFixed(1) + " MiB" }
    function download(rows) { confirm = ""; manager.start("install", rows.map(r => r.id)) }
    function title(row) {
        const labels = {"soft-rain":"softRain","slow-surf":"slowSurf","wind-in-reeds":"reeds","valley-breeze":"breeze"}
        return labels[row.id] ? tr(labels[row.id]) : row.title
    }

    onVisibleChanged: if (visible && manager) { confirm = ""; manager.start("list") }
    Component.onCompleted: Qt.callLater(() => { if (visible) manager.start("list") })
    LayoutMirroring.enabled: tr("direction") === "rtl"
    LayoutMirroring.childrenInherit: true
    baseColor: t.base
    Timer { id: undo; interval: 3500; onTriggered: page.confirm = "" }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: page.s(14)
        spacing: page.s(10)
        RowLayout {
            PluginIconButton { icon: "󰁍"; onClicked: page.back() }
            PluginText {
                Layout.fillWidth: true
                font.bold: true
                font.pixelSize: page.s(17)
                elide: Text.ElideRight
                text: page.tr("catalog")
            }
            PluginIconButton {
                icon: "󰑐"
                enabled: page.manager.online && !page.manager.busy
                onClicked: { page.confirm = ""; page.manager.start("refresh") }
            }
        }
        PluginText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: page.t.subtext1
            font.pixelSize: page.s(12)
            text: "GitHub  " + page.manager.release + "  ·  " + page.tr("synthetic")
        }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: page.s(6)
            model: page.manager.rows
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            delegate: Column {
                id: card
                required property var modelData
                required property int index
                readonly property var row: modelData
                readonly property var pack: page.pending.filter(r => r.group === row.group)
                readonly property bool installed: row.status === "installed" || row.status === "update"
                width: list.width - page.s(6)
                spacing: page.s(7)
                RowLayout {
                    visible: card.index === 0 || page.manager.rows[card.index-1]?.group !== card.row.group
                    width: parent.width
                    height: page.s(40)
                    PluginText {
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        font.bold: true
                        elide: Text.ElideRight
                        text: page.context.main.groupLabel(card.row.group)
                    }
                    PluginButton {
                        visible: card.pack.length > 0
                        icon: "󰇚"
                        text: page.mb(card.pack)
                        enabled: page.manager.online && !page.manager.busy
                        onClicked: page.download(card.pack)
                    }
                }
                Rectangle {
                    width: parent.width
                    height: page.s(66)
                    radius: page.t.borderRadius
                    color: page.t.surface0
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: page.s(9)
                        ColumnLayout {
                            spacing: page.s(4)
                            Layout.fillWidth: true
                            PluginText {
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.bold: true
                                text: page.title(card.row)
                            }
                            PluginText {
                                Layout.fillWidth: true
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: page.t.subtext1
                                font.pixelSize: page.s(10)
                                text: page.mb([card.row]) + "  ·  " + card.row.license + "  ·  " + card.row.author
                            }
                        }
                        PluginIcon {
                            visible: card.row.status === "installed" || card.row.status === "conflict"
                            text: card.installed ? "󰄬" : "󰌾"
                            color: card.installed ? page.t.green : page.t.yellow
                        }
                        PluginButton {
                            visible: card.row.status === "new" || card.row.status === "update"
                            enabled: page.manager.online && !page.manager.busy
                            icon: "󰇚"
                            maxTextWidth: page.s(88)
                            text: page.tr(card.row.status === "update" ? "update" : "download")
                            onClicked: page.download([card.row])
                        }
                        PluginIconButton {
                            visible: card.installed
                            enabled: page.manager.allowed && !page.manager.busy
                            icon: page.confirm === card.row.id ? "󰄬" : "󰆴"
                            onClicked: {
                                if (page.confirm === card.row.id) {
                                    page.confirm = ""
                                    page.manager.start("remove",[card.row.id])
                                } else {
                                    page.confirm = card.row.id
                                    undo.restart()
                                }
                            }
                        }
                    }
                }
            }
        }
        PluginText {
            Layout.fillWidth: true
            font.pixelSize: page.s(11)
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            color: page.t.subtext1
            text: !page.manager.allowed ? page.tr("permission")
                : !page.manager.online ? page.tr("networkRequired")
                : page.manager.busy ? (page.manager.current || "GitHub") + "  " + Math.round(page.manager.progress*100) + "%"
                : page.confirm ? page.tr("confirm")
                : page.manager.status ? page.tr(page.manager.status)
                : page.manager.rows.some(r => r.status === "conflict") ? page.tr("collision") : page.tr("catalogHint")
        }
        Rectangle {
            visible: page.manager.busy
            Layout.fillWidth: true
            implicitHeight: page.s(4)
            radius: height/2
            color: page.t.surface1
            Rectangle { width: parent.width * page.manager.progress; height: parent.height; radius: parent.radius; color: page.t.mauve }
        }
        PluginButton {
            Layout.fillWidth: true
            enabled: page.manager.busy || (page.manager.online && page.pending.length > 0)
            icon: page.manager.busy ? "󰅖" : page.pending.length ? "󰇚" : "󰄬"
            text: page.manager.busy ? page.tr("cancel") : !page.manager.rows.length ? "—" : page.pending.length
                ? page.tr("downloadAll") + " · " + page.mb(page.pending) : page.tr("done")
            onClicked: page.manager.busy ? page.manager.cancel() : page.download(page.pending)
        }
    }
}

import QtQuick
import qs.sdk

Widget {
    id: desktop
    minWidth: 290
    minHeight: 170
    Loader {
        anchors.fill: parent
        active: !!desktop.plugin?.main
        sourceComponent: ControlsPanel { context: desktop.plugin; compact: true; enabled: !desktop.previewMode && !desktop.editing }
    }
}

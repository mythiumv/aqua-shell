import QtQuick
import Quickshell.Hyprland
import qs.config
import qs.widgets

// iOS page-indicator style workspace dots
Row {
    id: root
    spacing: 5

    Repeater {
        model: Hyprland.workspaces.values.filter(w => w.id > 0).sort((a, b) => a.id - b.id)

        Rectangle {
            id: dot
            required property var modelData
            readonly property bool active: Hyprland.focusedWorkspace?.id === modelData.id
            anchors.verticalCenter: parent.verticalCenter
            SpringValue { id: dotW; target: dot.active ? 20 : 7 }
            width: dotW.value
            height: 7
            radius: 3.5
            color: active ? Theme.text : Qt.rgba(1, 1, 1, ma.containsMouse ? 0.65 : 0.32)
            Behavior on color { RoleColor { ms: 160; speedScaled: false } }

            Wiggle { amp: 6 }

            MouseArea {
                id: ma
                anchors.fill: parent
                anchors.margins: -5
                hoverEnabled: true
                onClicked: dot.modelData.activate()
            }
        }
    }
}

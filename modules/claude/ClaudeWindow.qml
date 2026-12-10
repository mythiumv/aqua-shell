import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// Claude popped out into a real Hyprland window: tiles with your other windows, moves between
// workspaces. Closing it only collapses Claude; the chat keeps running.
FloatingWindow {
    title: "Aqua Claude"
    implicitWidth: 720
    implicitHeight: 900
    minimumSize: Qt.size(520, 420)
    color: "transparent"

    // closed by the user (not docked back into the panel): collapse
    onVisibleChanged: if (!visible && Ui.claudePopped) Ui.claudeOpen = false

    Glass {
        anchors.fill: parent
        radius: Theme.radiusPanel
        ClaudeView {
            anchors.fill: parent
            popped: true
        }
    }
}

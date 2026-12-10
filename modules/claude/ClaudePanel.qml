import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Floating Claude panel: unrolls from the menu bar down the right edge and rolls back up.
// Stays open on outside clicks (not part of Ui.closeAll); unmapped while collapsed.
PanelWindow {
    id: win
    readonly property bool open: Ui.claudeOpen && !Ui.claudePopped

    anchors { top: true; bottom: true; right: true }
    margins { top: 6; right: 8; bottom: 8 }
    implicitWidth: 720
    color: "transparent"
    visible: false
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.namespace: "aqua-panel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: Region { item: card }

    onOpenChanged: if (open) visible = true

    Glass {
        id: card
        width: parent.width
        height: win.open ? parent.height : 0
        clip: true
        Behavior on height {
            NumberAnimation {
                duration: win.open ? Theme.durSpring : Math.round(Theme.durExit * 1.6)
                easing.type: win.open ? Easing.OutBack : Easing.InCubic
                easing.overshoot: Theme.wild ? 1.6 : 0.5
            }
        }
        opacity: height > 1 ? 1 : 0
        onHeightChanged: if (height === 0 && !win.open) win.visible = false

        ClaudeView {
            // laid out at full height so the content doesn't reflow while unrolling
            width: parent.width
            height: win.height
        }
    }
}

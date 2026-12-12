import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.services
import "../../services/moves.js" as V

// Signature move "reveal": the screen behind the Control Center dims and blurs (and on iOS shrinks)
// as it opens. Hyprland blurs a layer all-or-nothing, so the blur is a captured frame blurred in the
// shell, faded with the CC's progress. Clicking it closes the CC.
PanelWindow {
    id: bd
    property var cc
    readonly property var st: V.backdropState(cc ? cc.moveOn("reveal") : null, cc ? cc.progress : 0, true, cc ? cc.visible : false, cc ? cc.open : false)

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "aqua-backdrop"
    WlrLayershell.layer: WlrLayer.Top          // the CC sits above it on Overlay while reveal is on
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: st.visible
    onVisibleChanged: if (visible) shot.captureFrame()

    ScreencopyView {
        id: shot
        anchors.fill: parent
        captureSource: bd.screen
        live: false
        visible: false
    }
    // unscaled copy under the shrinking one, so its edges never show the live desktop
    MultiEffect {
        anchors.fill: parent
        visible: bd.st.blur > 0 && bd.st.scale < 1
        source: shot
        blurEnabled: true; blur: 1; blurMax: 48
        autoPaddingEnabled: false
        opacity: bd.st.blur
    }
    MultiEffect {
        anchors.fill: parent
        visible: bd.st.blur > 0
        source: shot
        blurEnabled: true; blur: 1; blurMax: 48
        autoPaddingEnabled: false
        opacity: bd.st.blur
        scale: bd.st.scale
    }
    Rectangle { anchors.fill: parent; color: "black"; opacity: bd.st.dim }
    // click-through while the CC closes, so a click right after closing reaches what's under it
    mask: st.catches ? null : passThrough
    Region { id: passThrough }
    MouseArea { anchors.fill: parent; enabled: bd.st.catches; onClicked: Ui.ccOpen = false }
}

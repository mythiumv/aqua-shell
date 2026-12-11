import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config

// Fun → CRT: scanlines, vignette and flicker over the whole screen. Takes no input.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: Config.o.funCrt
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "aqua-crt"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    ShaderEffect {
        anchors.fill: parent
        property vector2d res: Qt.vector2d(width, height)
        property real time: 0
        NumberAnimation on time { from: 0; to: 1000; duration: 1000000; loops: Animation.Infinite; running: win.visible }
        fragmentShader: Qt.resolvedUrl("../../shaders/crt.frag.qsb")
    }
}

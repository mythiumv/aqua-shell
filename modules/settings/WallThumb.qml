import QtQuick
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets
import qs.modules.wallpaper

Item {
    id: t
    property string path
    property string label
    readonly property bool sel: Wall.path === path
    implicitWidth: 152
    implicitHeight: 112
    ClippingRectangle {
        id: frame
        width: parent.width
        height: 86
        radius: 8
        color: "#1c1c1e"
        border.width: t.sel ? 3 : 0
        border.color: Theme.accent
        scale: tma.pressed ? 0.95 : 1
        Behavior on scale { Spring { role: "press"; ms: 260; speedScaled: false } }
        AquaGradient { anchors.fill: parent; visible: t.path === "" }
        Image {
            anchors.fill: parent
            visible: t.path !== ""
            source: t.path ? "file://" + t.path : ""
            sourceSize: Qt.size(304, 172)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
    Label {
        anchors.top: frame.bottom
        anchors.topMargin: 5
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: t.label
        font.pixelSize: 11
        font.weight: Font.Normal
        color: t.sel ? Theme.text : Theme.textDim
    }
    MouseArea { id: tma; anchors.fill: frame; onClicked: Wall.set(t.path) }
}

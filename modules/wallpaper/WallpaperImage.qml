import QtQuick
import qs.services

// The current wallpaper: a chosen image, or the built-in Aqua gradient
Item {
    id: root
    readonly property string path: Wall.path

    AquaGradient {
        anchors.fill: parent
        visible: img.status !== Image.Ready
    }
    Image {
        id: img
        anchors.fill: parent
        source: root.path ? "file://" + root.path : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
    }
}

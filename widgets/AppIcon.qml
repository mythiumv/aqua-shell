import QtQuick
import Quickshell.Widgets
import qs.config

// App icon with an iOS-style rounded-square fallback
Item {
    id: root
    property string source
    property int size: 32
    implicitWidth: size
    implicitHeight: size

    IconImage {
        id: img
        anchors.fill: parent
        source: root.source
        visible: root.source !== "" && status !== Image.Error
        asynchronous: true
    }
    Rectangle {
        anchors.fill: parent
        visible: !img.visible
        radius: root.size * 0.24
        gradient: Gradient {
            GradientStop { position: 0; color: "#5e5ce6" }
            GradientStop { position: 1; color: "#0a84ff" }
        }
        Icon {
            anchors.centerIn: parent
            icon: "notifications"
            fill: 1
            size: root.size * 0.6
            color: "white"
        }
    }
}

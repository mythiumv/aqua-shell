import QtQuick
import qs.config

// Frosted Apple-style material. Hyprland blurs behind it via layer rules.
Rectangle {
    radius: Theme.radiusPanel
    color: Theme.glass
    border.width: 1
    border.color: Theme.glassBorder

    // specular sheen along the top edge
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, parent.radius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
            GradientStop { position: 0.3; color: Qt.rgba(1, 1, 1, 0.0) }
        }
    }
}

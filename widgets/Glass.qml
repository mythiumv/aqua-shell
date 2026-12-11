import QtQuick
import qs.config

// Frosted Apple-style material. Hyprland blurs behind it via layer rules.
Rectangle {
    radius: Theme.radiusPanel
    color: Theme.glass
    border.width: 1
    border.color: Theme.glassBorder

    // Fun → Rim glow: a soft accent halo along the edge (inside it: panels clip what's outside)
    Rectangle {
        visible: Config.o.funRimGlow
        anchors.fill: parent
        radius: parent.radius
        color: "transparent"
        border.width: 1.5
        border.color: Qt.alpha(Theme.accent, 0.75)
    }
    Rectangle {
        visible: Config.o.funRimGlow
        anchors.fill: parent
        anchors.margins: 1.5
        radius: Math.max(0, parent.radius - 1.5)
        color: "transparent"
        border.width: 4
        border.color: Qt.alpha(Theme.accent, 0.16)
    }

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

import QtQuick

// Small static version of the Aqua gradient, for icons/avatars
Rectangle {
    gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.0; color: "#1d3fa8" }
        GradientStop { position: 0.55; color: "#5b21b6" }
        GradientStop { position: 1.0; color: "#be185d" }
    }
}

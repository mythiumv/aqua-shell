import QtQuick
import qs.config
import qs.widgets

Rectangle {
    radius: Theme.radiusModule
    color: Theme.module
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.05)
    Wiggle { amp: 1.2 }
}

import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

// Icon circle + title + status, like the macOS CC connectivity module
RowLayout {
    id: root
    property string icon
    property string title
    property string status
    property bool on: false
    property bool enabled_: true
    signal toggled()
    spacing: 9
    opacity: enabled_ ? 1 : 0.45

    CircleButton {
        icon: root.icon
        iconSize: 18
        on: root.on
        onClicked: if (root.enabled_) root.toggled()
    }
    ColumnLayout {
        spacing: 0
        Layout.fillWidth: true
        Label { text: root.title; font.pixelSize: 13; font.weight: Font.DemiBold; Layout.fillWidth: true }
        Label { text: root.status; font.pixelSize: 12; color: Theme.textDim; Layout.fillWidth: true }
    }
}

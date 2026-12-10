import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

RowLayout {
    id: root
    property string icon
    property string value
    property color tint: Theme.text
    spacing: 3

    Icon { icon: root.icon; size: 15; fill: 1; color: root.tint }
    Label {
        text: root.value
        font.pixelSize: 12
        font.features: ({ "tnum": 1 })
        color: Theme.textDim
    }
}

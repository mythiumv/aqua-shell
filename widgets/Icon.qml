import QtQuick
import qs.config

Text {
    property string icon
    property real fill: 0
    property int size: 18
    property int weight: 450

    text: icon
    color: Theme.text
    font.family: Theme.iconFont
    font.pixelSize: size
    font.variableAxes: ({ "FILL": fill, "wght": weight, "opsz": Math.min(48, Math.max(20, size)) })
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    Behavior on fill { RoleAnim { role: "tint"; ms: 180; speedScaled: false } }
}

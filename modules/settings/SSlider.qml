import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

// macOS slider with an optional value readout
RowLayout {
    id: root
    property real from: 0
    property real to: 1
    property real step: 0
    property real value: 0
    property string suffix: ""
    property int decimals: 0
    property bool showValue: true
    property real valueScale: 1
    property int trackWidth: 200
    signal moved(real v)
    spacing: 10

    readonly property real frac: (value - from) / (to - from)

    Item {
        id: track
        implicitWidth: root.trackWidth
        implicitHeight: 22

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 4
            radius: 2
            color: Qt.rgba(1, 1, 1, 0.16)
            Rectangle {
                height: parent.height
                radius: 2
                width: Math.max(0, Math.min(1, root.frac)) * parent.width
                color: Theme.accent
            }
        }
        Rectangle {
            width: 20
            height: 20
            radius: 10
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(1, root.frac)) * (parent.width - width)
            color: "white"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.15)
            scale: ma.pressed ? 1.12 : 1
            Behavior on scale { Spring { role: "press"; ms: 260; speedScaled: false } }
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            anchors.margins: -4
            function upd(x) {
                let f = Math.max(0, Math.min(1, (x - 10) / (track.width - 20)));
                let v = root.from + f * (root.to - root.from);
                if (root.step > 0) v = Math.round(v / root.step) * root.step;
                root.moved(v);
            }
            onPressed: m => upd(m.x)
            onPositionChanged: m => { if (pressed) upd(m.x) }
            onWheel: w => {
                const st = root.step > 0 ? root.step : (root.to - root.from) / 20;
                root.moved(Math.max(root.from, Math.min(root.to, root.value + (w.angleDelta.y > 0 ? st : -st))));
            }
        }
    }
    Label {
        visible: root.showValue
        Layout.preferredWidth: 52
        horizontalAlignment: Text.AlignRight
        text: (root.value * root.valueScale).toFixed(root.decimals) + root.suffix
        color: Theme.textDim
        font.pixelSize: 12
        font.features: ({ "tnum": 1 })
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.widgets

// 10-band graphic EQ: drag a band's knob (double-click resets it, wheel nudges ±0.5 dB);
// the response is drawn as a smooth filled curve through the knobs
Item {
    id: root
    property var gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property var labels: []
    property real maxDb: 12
    property bool active: true
    signal bandMoved(int index, real db)

    implicitHeight: 210
    readonly property real plotTop: 22                       // room for the dB readouts
    readonly property real plotH: height - plotTop - 24      // 24: frequency labels
    readonly property real scaleW: 38                    // the dB scale on the right
    readonly property real colW: (width - scaleW) / Math.max(1, gains.length)
    function yOf(db) { return plotTop + plotH * (1 - (db + maxDb) / (2 * maxDb)) }
    function dbAt(y) { return Math.round(Math.max(-maxDb, Math.min(maxDb, maxDb - (y - plotTop) / plotH * 2 * maxDb)) * 2) / 2 }

    opacity: active ? 1 : 0.5
    Behavior on opacity { RoleAnim { role: "fade" } }

    // grid: +max, 0, −max
    Repeater {
        model: [root.maxDb, 0, -root.maxDb]
        Item {
            required property real modelData
            y: root.yOf(modelData)
            width: root.width
            Rectangle { width: parent.width - root.scaleW; height: 1; color: Qt.rgba(1, 1, 1, parent.modelData === 0 ? 0.14 : 0.06) }
            Label {
                anchors.right: parent.right; anchors.verticalCenter: parent.top
                text: (parent.modelData > 0 ? "+" : "") + parent.modelData + " dB"
                font.pixelSize: 9; color: Theme.textFaint
            }
        }
    }

    // response curve (Catmull-Rom through the knob centres), filled toward 0 dB
    Canvas {
        id: curve
        anchors.fill: parent
        readonly property var g: root.gains
        onGChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const pts = root.gains.map((db, i) => ({ x: root.colW * (i + 0.5), y: root.yOf(db) }));
            if (pts.length < 2) return;
            const path = () => {
                c.moveTo(pts[0].x, pts[0].y);
                for (let i = 0; i < pts.length - 1; i++) {
                    const p0 = pts[Math.max(0, i - 1)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[Math.min(pts.length - 1, i + 2)];
                    c.bezierCurveTo(p1.x + (p2.x - p0.x) / 6, p1.y + (p2.y - p0.y) / 6,
                                    p2.x - (p3.x - p1.x) / 6, p2.y - (p3.y - p1.y) / 6, p2.x, p2.y);
                }
            };
            const zero = root.yOf(0);
            c.beginPath(); path();
            c.lineTo(pts[pts.length - 1].x, zero); c.lineTo(pts[0].x, zero); c.closePath();
            const grad = c.createLinearGradient(0, root.plotTop, 0, root.plotTop + root.plotH);
            grad.addColorStop(0, Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28));
            grad.addColorStop(0.5, Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.06));
            grad.addColorStop(1, Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28));
            c.fillStyle = grad; c.fill();
            c.beginPath(); path();
            c.lineWidth = 2; c.strokeStyle = Theme.accent; c.stroke();
        }
    }

    Repeater {
        model: root.gains.length
        Item {
            id: band
            required property int index
            readonly property real db: root.gains[index] ?? 0
            x: root.colW * index
            width: root.colW
            height: root.height

            // track
            Rectangle {
                x: (band.width - width) / 2; y: root.plotTop
                width: 4; height: root.plotH; radius: 2
                color: Qt.rgba(1, 1, 1, 0.08)
            }
            // readout
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 2
                text: (band.db > 0 ? "+" : "") + band.db.toFixed(band.db % 1 ? 1 : 0)
                font.pixelSize: 11; font.features: ({ "tnum": 1 })
                color: ma.pressed || ma.containsMouse ? Theme.text : Theme.textDim
            }
            // knob
            Rectangle {
                width: 16; height: 16; radius: 8
                x: (band.width - width) / 2
                y: root.yOf(band.db) - height / 2
                color: "white"
                border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.15)
                scale: ma.pressed ? 1.25 : ma.containsMouse ? 1.1 : 1
                Behavior on scale { Spring { role: "press"; ms: 300; speedScaled: false } }
                Behavior on y { enabled: !ma.pressed; RoleAnim { role: "move" } }
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                text: root.labels[band.index] ?? ""
                font.pixelSize: 11; color: Theme.textDim
            }
            MouseArea {
                id: ma
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                onPressed: m => root.bandMoved(band.index, root.dbAt(m.y))
                onPositionChanged: m => { if (pressed) root.bandMoved(band.index, root.dbAt(m.y)) }
                onDoubleClicked: root.bandMoved(band.index, 0)
                onWheel: w => root.bandMoved(band.index, Math.max(-root.maxDb, Math.min(root.maxDb, band.db + (w.angleDelta.y > 0 ? 0.5 : -0.5))))
            }
        }
    }
}

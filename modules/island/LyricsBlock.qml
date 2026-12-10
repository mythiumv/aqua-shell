pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services
import qs.widgets
import "../../services/lyricscore.js" as Core

// Synced lyrics for the expanded island: the current line fills word by word,
// the next line waits dimmed below. Fixed height, so the island stays still.
Item {
    id: root

    property bool active: false             // expanded + lyrics available
    readonly property int lineH: 22          // one line of the current lyric
    readonly property int blockH: lineH * 2 + 4 + 18

    readonly property string family: "Inter Variable"
    readonly property var lines: Lyrics.sheet?.lines ?? []
    property real t: 0
    readonly property var v: Core.view(lines, t)
    readonly property var cur: v.current >= 0 ? lines[v.current] : null
    readonly property var nxt: v.next >= 0 ? lines[v.next] : null

    implicitHeight: blockH
    clip: true

    function syncClock() { t = Lyrics.now() }
    onActiveChanged: if (active) syncClock()
    Connections { target: Lyrics; function onAnchorChanged() { root.syncClock() } }

    // the song clock ticks per frame only while it is visible and playing
    FrameAnimation {
        running: root.active && Lyrics.playing
        onTriggered: root.syncClock()
    }

    // ── line change: incoming slides up from the "next" slot, outgoing lifts and fades ──
    readonly property int shownKey: v.gap ? -2 : v.current
    property string ghostText: ""
    onShownKeyChanged: {
        if (!active) return;
        ghostText = _lastText;
        ghostAnim.restart();
        slide.target = lineH + 4;         // start where the next line was…
        slide.snap();
        slide.target = 0;                 // …and spring up into place
    }
    property string _lastText: cur ? cur.text : ""
    onCurChanged: Qt.callLater(() => _lastText = cur ? cur.text : "")

    SpringValue { id: slide; target: 0 }

    Text {
        id: ghost
        width: parent.width
        text: root.ghostText
        color: Theme.text
        font.family: root.family
        font.pixelSize: 17
        font.weight: Font.Bold
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        lineHeightMode: Text.FixedHeight
        lineHeight: root.lineH
        opacity: 0
        ParallelAnimation {
            id: ghostAnim
            NumberAnimation { target: ghost; property: "y"; from: 0; to: -20; duration: Theme.durSnap; easing.type: Easing.OutCubic }
            NumberAnimation { target: ghost; property: "opacity"; from: 1; to: 0; duration: Theme.durSnap; easing.type: Easing.OutCubic }
        }
    }

    Item {
        id: content
        width: parent.width
        height: root.blockH
        y: slide.value

        // ── current line (or gap dots) ──
        Item {
            id: currentSlot
            width: parent.width
            height: root.lineH * 2
            clip: true

            // word-timed: each word fills dim → white, left to right
            Flow {
                id: flow
                width: parent.width
                visible: (root.cur?.words.length ?? 0) > 0
                Repeater {
                    model: root.cur?.words ?? []
                    delegate: Item {
                        id: word
                        required property var modelData
                        required property int index
                        readonly property string txt: modelData.w.replace(/\s+$/, "")
                        readonly property bool spaced: /\s$/.test(modelData.w) || !root._wordsHaveSpaces
                        readonly property real p: Core.wordProgress(modelData, root.t)
                        implicitWidth: base.implicitWidth + (spaced ? space.advanceWidth : 0)
                        implicitHeight: root.lineH

                        Text {
                            id: base
                            text: word.txt
                            color: Theme.classic ? Theme.text : Theme.textFaint
                            font.family: root.family
                            font.pixelSize: 17
                            font.weight: Font.Bold
                            height: root.lineH
                            verticalAlignment: Text.AlignVCenter
                        }
                        Item {
                            visible: !Theme.classic
                            width: base.implicitWidth * word.p
                            height: root.lineH
                            clip: true
                            Text {
                                text: word.txt
                                color: Theme.text
                                font: base.font
                                height: root.lineH
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                        // Classic (1-bit) mode: dim text would dither, so progress is an underline
                        Rectangle {
                            visible: Theme.classic && word.p > 0 && word.p < 1
                            y: root.lineH - 3
                            width: base.implicitWidth * word.p
                            height: 2
                            color: Theme.text
                        }
                    }
                }
            }

            // line-timed: the whole line is lit once it starts
            Text {
                width: parent.width
                visible: root.cur !== null && root.cur.words.length === 0
                text: root.cur?.text ?? ""
                color: Theme.text
                font.family: root.family
                font.pixelSize: 17
                font.weight: Font.Bold
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                lineHeightMode: Text.FixedHeight
                lineHeight: root.lineH
            }

            // instrumental break
            Row {
                visible: root.v.gap
                height: root.lineH
                spacing: 6
                Repeater {
                    model: 3
                    Rectangle {
                        id: dot
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6; height: 6; radius: 3
                        color: Theme.text
                        opacity: 0.3
                        SequentialAnimation on opacity {
                            running: root.active && root.v.gap
                            loops: Animation.Infinite
                            PauseAnimation { duration: dot.index * 200 }
                            NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 0.3; duration: 600; easing.type: Easing.InOutSine }
                            PauseAnimation { duration: (2 - dot.index) * 200 }
                        }
                    }
                }
            }
        }

        // ── next line ──
        Text {
            anchors.top: currentSlot.bottom
            anchors.topMargin: 4
            width: parent.width
            text: root.nxt?.text ?? ""
            color: Theme.textDim
            font.family: root.family
            font.pixelSize: 15
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            maximumLineCount: 1
        }
    }

    // providers without trailing spaces: put a space between every word
    readonly property bool _wordsHaveSpaces: (cur?.words ?? []).some(w => /\s$/.test(w.w) || /^\s/.test(w.w))
    FontMetrics { id: spaceMetrics; font.family: root.family; font.pixelSize: 17; font.weight: Font.Bold }
    QtObject { id: space; readonly property real advanceWidth: spaceMetrics.advanceWidth(" ") }
}

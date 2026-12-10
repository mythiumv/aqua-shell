import QtQuick
import QtTest
import "../services/lyricscore.js" as Core

// Run: QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_lyricscore.qml
TestCase {
    name: "LyricsCore"

    readonly property var lines: [
        { t: 10, end: 12, text: "a", words: [] },
        { t: 13, end: 20, text: "b", words: [] },
        { t: 30, end: null, text: "c", words: [] },
        { t: 32, end: null, text: "d", words: [] }
    ]

    function test_clockPlaying() { compare(Core.clockNow({ pos: 10, rate: 1, playing: true, receivedAt: 1000 }, 1500), 10.5) }
    function test_clockPaused() { compare(Core.clockNow({ pos: 10, rate: 1, playing: false, receivedAt: 1000 }, 9000), 10) }
    function test_clockRate() { compare(Core.clockNow({ pos: 10, rate: 1.25, playing: true, receivedAt: 0 }, 1000), 11.25) }
    function test_clockNull() { compare(Core.clockNow(null, 5), 0) }

    function test_lineIndexBeforeFirst() { compare(Core.lineIndexAt(lines, 5), -1) }
    function test_lineIndexMiddle() { compare(Core.lineIndexAt(lines, 13), 1); compare(Core.lineIndexAt(lines, 29.9), 1) }
    function test_lineIndexAfterLast() { compare(Core.lineIndexAt(lines, 99), 3) }
    function test_lineIndexEmpty() { compare(Core.lineIndexAt([], 5), -1) }

    function test_lineEnd() {
        compare(Core.lineEnd(lines, 0), 12);
        compare(Core.lineEnd(lines, 2), 32);   // no end → next start
        compare(Core.lineEnd(lines, 3), 37);   // last, no end → +5
    }

    function test_wordProgressClamps() {
        const w = { t: 10, d: 2 };
        compare(Core.wordProgress(w, 9), 0);
        compare(Core.wordProgress(w, 11), 0.5);
        compare(Core.wordProgress(w, 13), 1);
    }

    function test_viewGapBetweenLines() {
        const v = Core.view(lines, 25);        // b ends 20, c at 30
        compare(v.gap, true); compare(v.current, -1); compare(v.next, 2);
    }
    function test_viewShortPauseNoGap() {
        const v = Core.view(lines, 12.5);      // a ends 12, b at 13: 1 s pause
        compare(v.gap, false); compare(v.current, 0); compare(v.next, 1);
    }
    function test_viewInsideLineNoGap() {
        const v = Core.view(lines, 15);
        compare(v.gap, false); compare(v.current, 1); compare(v.next, 2);
    }
    function test_viewIntroGap() {
        const v = Core.view(lines, 2);
        compare(v.gap, true); compare(v.current, -1); compare(v.next, 0);
        const v2 = Core.view(lines, 9);        // the whole intro counts
        compare(v2.gap, true);
    }
    function test_viewShortIntroNoGap() {
        const v = Core.view([{ t: 2, end: null, text: "x", words: [] }], 1);
        compare(v.gap, false); compare(v.current, -1); compare(v.next, 0);
    }
    function test_viewLastLine() {
        const v = Core.view(lines, 40);
        compare(v.current, 3); compare(v.next, -1); compare(v.gap, false);
    }
}

import QtQuick
import qs.config
import "../services/moves.js" as V

// iOS rubber band (docs/research/2026-12-13-moves-lists.md): a list stretches past its ends and
// springs back. Sits on top of the Flickable and takes a wheel event only at an end (or while
// stretched); everything else, clicks and hover included, goes to the list as usual.
//   RubberBand { flick: list }
MouseArea {
    id: rb
    required property Flickable flick
    readonly property var band: Theme.move("rubberBand")
    readonly property bool on: !!band && flick.interactive
    readonly property real span: Math.max(1, flick.height)

    property var st: ({ s: 0, v: 0, raw: 0, held: false })
    readonly property real stretch: st.s

    parent: flick
    anchors.fill: parent
    z: 1e6
    acceptedButtons: Qt.NoButton
    enabled: on

    Translate { id: shift; y: rb.st.s }

    // the Flickable's own drag overshoot would fight ours; put it back when the move is off
    property int _bounds: Flickable.DragAndOvershootBounds
    Component.onCompleted: {
        _bounds = flick.boundsBehavior;
        flick.contentItem.transform = [shift];
        _apply();
    }
    onOnChanged: _apply()
    function _apply() {
        if (on) flick.boundsBehavior = Flickable.StopAtBounds;
        else { flick.boundsBehavior = _bounds; st = { s: 0, v: 0, raw: 0, held: false }; }
    }

    // phase tells the two apart (Qt Wayland gives a wheel click a pixel delta too):
    // NoScrollPhase = a wheel click; Begin/Update/End = a touchpad gesture; Momentum = Qt's own coast
    onWheel: w => {
        const ph = w.phase;
        if (ph === Qt.ScrollMomentum) {
            w.accepted = false;   // the list sees it too
            if (rb.st.held) release.triggered();
            return;
        }
        const pixel = ph !== Qt.NoScrollPhase;
        const dy = !pixel ? w.angleDelta.y : ph === Qt.ScrollEnd ? 0 : (w.pixelDelta.y || w.angleDelta.y / 8);
        if (pixel && ph !== Qt.ScrollEnd && dy === 0) { w.accepted = rb.st.held; return; }   // sideways or begin
        const r = V.bandWheel(rb.st, { dy: dy, pixel: pixel, atTop: rb.flick.atYBeginning,
                                       atEnd: rb.flick.atYEnd, span: rb.span }, rb.band);
        w.accepted = r.accepted;
        if (!r.accepted && !pixel) rb._note(dy);
        if (r.st === rb.st) return;
        rb.st = r.st;
        if (r.st.held) release.restart();
        clock.running = true;
    }

    // a touchpad gesture that just stops (no end event) lets go after a moment
    Timer {
        id: release
        interval: 120
        onTriggered: if (rb.st.held) { rb.st = { s: rb.st.s, v: 0, raw: 0, held: false }; clock.running = true; }
    }

    FrameAnimation {
        id: clock
        onTriggered: {
            if (!rb.band) { stop(); return; }
            rb.st = V.bandStep(rb.st, Math.min(frameTime, 1 / 30), rb.band);
            if (!rb.st.held && rb.st.s === 0 && rb.st.v === 0) stop();
        }
    }

    // momentum that runs into an end keeps going into the stretch (UIScrollView absorbs it).
    // Qt stops a scroll dead at the end, so the speed comes from elsewhere: a fling's start speed
    // minus what it lost on the way (touchpad), or how fast the wheel was spinning (wheel clicks).
    property var _spin: []        // recent declined wheel clicks: { t, dy } (dy > 0 = towards the top)
    property real _v0: 0
    property real _y0: 0
    function _note(dy) {
        const now = Date.now();
        _spin = _spin.filter(c => now - c.t < 300).concat([{ t: now, dy: dy }]);
    }
    Connections {
        target: rb.flick
        enabled: rb.on
        function onFlickStarted() { rb._v0 = rb.flick.verticalVelocity; rb._y0 = rb.flick.contentY; }
        function onAtYBeginningChanged() { if (rb.flick.atYBeginning) rb._hit(1); }
        function onAtYEndChanged() { if (rb.flick.atYEnd) rb._hit(-1); }
    }
    function _hit(dir) {
        if (!flick.moving || st.held) return;
        let next = st;
        // a real fling (touchpad end); if a Qt update ever flicks wheel scrolls too, this branch takes them
        if (flick.flicking && Math.sign(-_v0) === dir) {
            const vr = V.flingRemainder(_v0, flick.flickDeceleration, flick.contentY - _y0);
            if (vr !== 0) next = V.bandAbsorb(st, vr, span, band);
        } else {
            next = V.bandHit(st, V.spinNotches(_spin, Date.now(), dir), dir, span, band);
        }
        _spin = [];
        if (next !== st) { st = next; clock.running = true; }
    }
}

import QtQuick

// Measures how fast a value changes (units per second), event-driven: costs nothing while idle.
//   Velocity { id: v; value: someItem.x }   →   v.velocity
QtObject {
    id: v
    property real value: 0
    property real velocity: 0

    property real _last: NaN
    property double _t: 0
    onValueChanged: {
        const now = Date.now();
        if (isNaN(_last)) { _last = value; _t = now; return; }
        const dt = now - _t;
        if (dt < 4) return;                       // several updates in one frame: wait for the next
        const inst = (value - _last) / dt * 1000;
        velocity = velocity * 0.35 + inst * 0.65; // light smoothing against frame jitter
        _last = value;
        _t = now;
        _idle.restart();
    }
    // no change for a couple of frames → at rest
    property Timer _idle: Timer {
        interval: 45
        onTriggered: { v.velocity = 0; v._last = v.value; v._t = Date.now(); }
    }
}

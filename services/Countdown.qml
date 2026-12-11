pragma Singleton
import QtQuick
import Quickshell
import qs.config
import "island.js" as I

// One countdown timer (Spotlight: "timer 10m"). The end time is saved, so it survives restarts;
// one that ran out while Aqua was down fires once on start.
Singleton {
    id: root
    readonly property var o: Config.o
    readonly property bool running: o.timerEnd > 0 || o.timerPausedLeft > 0
    readonly property bool paused: o.timerPausedLeft > 0
    readonly property real total: o.timerTotal
    property real left: 0
    readonly property real progress: total > 0 ? Math.max(0, Math.min(1, left / total)) : 0
    readonly property string label: I.fmtTimer(left)

    function start(sec) {
        o.timerTotal = sec;
        o.timerPausedLeft = 0;
        o.timerEnd = Date.now() + sec * 1000;
        _tick();
    }
    function togglePause() {
        if (!running) return;
        if (paused) { o.timerEnd = Date.now() + o.timerPausedLeft * 1000; o.timerPausedLeft = 0; }
        else { o.timerPausedLeft = Math.max(1, left); o.timerEnd = 0; }
        _tick();
    }
    function cancel() { o.timerEnd = 0; o.timerPausedLeft = 0; o.timerTotal = 0; left = 0; }

    function _tick() {
        if (paused) { left = o.timerPausedLeft; return; }
        if (o.timerEnd <= 0) { left = 0; return; }
        left = (o.timerEnd - Date.now()) / 1000;
        if (left <= 0) {
            const mins = Math.round(o.timerTotal / 60);
            cancel();
            Sfx.play("timer");
            Quickshell.execDetached(["notify-send", "-a", "Timer", "Timer done", mins >= 1 ? mins + " min timer finished" : "Your timer finished"]);
        }
    }

    Timer {
        interval: 250
        repeat: true
        running: Config.loaded && root.running && !root.paused
        triggeredOnStart: true
        onTriggered: root._tick()
    }
    Connections { target: Config; function onLoadedChanged() { root._tick() } }
    onPausedChanged: _tick()
    Component.onCompleted: _tick()
}

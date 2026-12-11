pragma Singleton
import QtQuick
import Quickshell
import qs.config

Singleton {
    id: root
    function sleep() {
        if (Config.o.lockBeforeSleep) Ui.lock();
        Quickshell.execDetached(["sh", "-c", "sleep 0.6; systemctl suspend"]);
    }
    function restart() { Quickshell.execDetached(["systemctl", "reboot"]) }
    function shutdown() { Quickshell.execDetached(["systemctl", "poweroff"]) }
    function logout() { Quickshell.execDetached(["sh", "-c", "loginctl terminate-session \"$XDG_SESSION_ID\""]) }
    // a running screen recording is stopped and saved first (killed by the session it would be unplayable)
    property string _pending: ""
    function run(action) {
        if (Recorder.recording) {
            _pending = action;
            Recorder.stop();
            saveWait.restart();
            return;
        }
        _run(action);
    }
    Connections {
        target: Recorder
        function onRecordingChanged() { if (!Recorder.recording && root._pending) saveWait.triggered() }
    }
    Timer {
        id: saveWait
        interval: 5000   // gsr finishes in well under a second; don't let a hung recorder block shutdown
        onTriggered: { const a = root._pending; root._pending = ""; stop(); if (a) root._run(a); }
    }
    function _run(action) {
        if (action === "restart") restart();
        else if (action === "shutdown") shutdown();
        else if (action === "logout") logout();
    }
}

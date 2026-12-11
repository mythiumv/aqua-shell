pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "cc.js" as CC

// Screen recording with gpu-screen-recorder (Settings → Screen Recording). Stop = SIGINT, which
// makes it finish the file; anything else could leave an unplayable recording.
Singleton {
    id: root
    property bool available: false
    readonly property bool recording: proc.running
    property string file: ""
    property bool _stopping: false
    property string _lastErr: ""

    function toggle() { recording ? stop() : start() }

    function start() {
        if (!available) { check.running = true; return; }
        const stamp = Qt.formatDateTime(new Date(), "yyyy-MM-dd HH.mm.ss");
        const dir = Quickshell.env("HOME") + "/Videos";
        file = dir + "/Recording " + stamp + ".mp4";
        _stopping = false;
        _lastErr = "";
        proc.command = ["sh", "-c", 'mkdir -p "$1" && shift && exec gpu-screen-recorder "$@"', "sh", dir].concat(CC.recArgs(Config.o, file));
        proc.running = true;
    }

    function stop() {
        if (!recording) return;
        _stopping = true;
        proc.signal(2);
    }

    function _notify(title, body) { Quickshell.execDetached(["notify-send", "-a", "Screen Recording", title, body]) }

    Component.onCompleted: check.running = true
    Process {
        id: check
        command: ["sh", "-c", "command -v gpu-screen-recorder"]
        onExited: code => root.available = code === 0
    }

    Process {
        id: proc
        stderr: SplitParser { onRead: line => { if (line.trim()) root._lastErr = line.trim() } }
        onExited: code => {
            if (root._stopping && code === 0) root._notify("Recording saved", root.file);
            else root._notify("Recording failed", root._lastErr || ("gpu-screen-recorder exited with code " + code));
            root._stopping = false;
        }
    }
}

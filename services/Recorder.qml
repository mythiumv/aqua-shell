pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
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

    function toggle() { recording || launch.running ? stop() : start() }

    // not found at startup (installed since?): check again and start if it's there now
    property bool _startAfterCheck: false
    function start() {
        if (recording || launch.running) return;
        if (!available) { _startAfterCheck = true; check.running = true; return; }
        Ui.ccOpen = false;   // let the Control Center finish closing so it isn't in the first frames
        launch.restart();
    }
    Timer { id: launch; interval: Theme.durExit + 80; onTriggered: root._launch() }

    function _launch() {
        const stamp = Qt.formatDateTime(new Date(), "yyyy-MM-dd HH.mm.ss");
        const dir = Quickshell.env("HOME") + "/Videos";
        file = dir + "/Recording " + stamp + ".mp4";
        _stopping = false;
        _lastErr = "";
        proc.command = ["sh", "-c", 'mkdir -p "$1" && shift && exec gpu-screen-recorder "$@"', "sh", dir].concat(CC.recArgs(Config.o, file, Hyprland.focusedMonitor?.name));
        proc.running = true;
    }

    function stop() {
        if (launch.running) { launch.stop(); return; }
        if (!recording || _stopping) return;
        _stopping = true;
        proc.signal(2);
    }

    function _notify(title, body) { Quickshell.execDetached(["notify-send", "-a", "Screen Recording", title, body]) }

    Component.onCompleted: check.running = true
    Process {
        id: check
        command: ["sh", "-c", "command -v gpu-screen-recorder"]
        onExited: code => {
            root.available = code === 0;
            if (!root._startAfterCheck) return;
            root._startAfterCheck = false;
            if (root.available) root.start();
            else root._notify("Screen recording unavailable", "Install gpu-screen-recorder: sudo pacman -S gpu-screen-recorder");
        }
    }

    Process {
        id: proc
        // gsr also logs info lines; keep the last error-looking line, else the last line
        stderr: SplitParser {
            onRead: line => {
                const l = line.trim();
                if (l && (/error|fail|unable|cannot|denied/i.test(l) || !/error|fail|unable|cannot|denied/i.test(root._lastErr))) root._lastErr = l;
            }
        }
        onExited: code => {
            if (code === 0) root._notify("Recording saved", root.file);
            else root._notify("Recording failed", root._lastErr || ("gpu-screen-recorder exited with code " + code));
            root._stopping = false;
        }
    }
}

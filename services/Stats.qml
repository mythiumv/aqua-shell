pragma Singleton
import QtQuick
import Quickshell
import qs.config
import Quickshell.Io

// PC telemetry for the menu bar. Only polls what's switched on, only while the bar shows stats.
Singleton {
    id: root
    readonly property var o: Config.o
    readonly property bool active: o.statsEnabled

    property real cpu: 0          // 0..1
    property real ramUsed: 0      // GiB
    property real ramTotal: 0
    property real temp: 0         // °C (CPU Tctl)
    property real gpu: -1         // 0..1, -1 = unavailable
    property real gpuTemp: 0
    property real rx: 0           // bytes/s
    property real tx: 0

    property var _cpuPrev: null
    property var _netPrev: null
    property string _tempPath: ""

    function human(b) {
        if (b < 1024) return Math.round(b) + "B";
        if (b < 1048576) return (b / 1024).toFixed(b < 10240 ? 1 : 0) + "K";
        return (b / 1048576).toFixed(b < 10485760 ? 1 : 0) + "M";
    }

    Timer {
        running: root.active
        interval: Math.max(1, root.o.statsInterval) * 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (root.o.statCpu) stat.reload();
            if (root.o.statRam) mem.reload();
            if (root.o.statNet) net.reload();
            if (root.o.statTemp && root._tempPath) tempFile.reload();
            if (root.o.statGpu && !gpuProc.running && !gpuBackoff.running) gpuProc.running = true;
        }
    }

    FileView {
        id: stat
        path: "/proc/stat"
        blockLoading: true
        onLoaded: {
            const f = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + f[4], total = f.reduce((a, b) => a + b, 0);
            if (root._cpuPrev) {
                const dt = total - root._cpuPrev.total;
                if (dt > 0) root.cpu = 1 - (idle - root._cpuPrev.idle) / dt;
            }
            root._cpuPrev = { idle, total };
        }
    }
    FileView {
        id: mem
        path: "/proc/meminfo"
        blockLoading: true
        onLoaded: {
            const t = text();
            const total = Number(/MemTotal:\s+(\d+)/.exec(t)?.[1] ?? 0);
            const avail = Number(/MemAvailable:\s+(\d+)/.exec(t)?.[1] ?? 0);
            root.ramTotal = total / 1048576;
            root.ramUsed = (total - avail) / 1048576;
        }
    }
    FileView {
        id: net
        path: "/proc/net/dev"
        blockLoading: true
        onLoaded: {
            let rx = 0, tx = 0;
            for (const l of text().split("\n").slice(2)) {
                const m = l.trim().split(/[:\s]+/);
                if (m.length < 10 || m[0] === "lo") continue;
                rx += Number(m[1]); tx += Number(m[9]);
            }
            const now = Date.now();
            if (root._netPrev) {
                const dt = (now - root._netPrev.t) / 1000;
                root.rx = Math.max(0, (rx - root._netPrev.rx) / dt);
                root.tx = Math.max(0, (tx - root._netPrev.tx) / dt);
            }
            root._netPrev = { rx, tx, t: now };
        }
    }

    // CPU temperature: find the k10temp / coretemp hwmon once
    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/hwmon/hwmon*; do case $(cat $d/name) in k10temp|coretemp|zenpower) echo $d/temp1_input; exit;; esac; done"]
        stdout: StdioCollector { onStreamFinished: root._tempPath = text.trim() }
    }
    FileView {
        id: tempFile
        path: root._tempPath
        blockLoading: true
        onLoaded: root.temp = Number(text()) / 1000
    }

    // NVIDIA via nvidia-smi (AMD support: reads gpu_busy_percent if present)
    Process {
        id: gpuProc
        command: ["sh", "-c", "if command -v nvidia-smi >/dev/null; then nvidia-smi --query-gpu=utilization.gpu,temperature.gpu --format=csv,noheader,nounits; else for c in /sys/class/drm/card*/device/gpu_busy_percent; do [ -r $c ] && echo \"$(cat $c), 0\" && exit; done; exit 1; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = /^\s*(\d+)\s*,\s*(\d+)/.exec(text);
                if (m) { root.gpu = Number(m[1]) / 100; root.gpuTemp = Number(m[2]); }
                else { root.gpu = -1; gpuBackoff.restart(); }
            }
        }
    }
    // if the GPU query fails (e.g. driver mismatch until reboot), retry once a minute
    Timer { id: gpuBackoff; interval: 60000 }
}

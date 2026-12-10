import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: page
    readonly property var o: Config.o
    spacing: 22

    SGroup {
        title: "Menu Bar"
        SRow { title: "Show focused app name"; SToggle { checked: page.o.barAppName; onToggled: v => page.o.barAppName = v } }
        SRow { title: "Show workspace dots"; SToggle { checked: page.o.barWorkspaces; onToggled: v => page.o.barWorkspaces = v } }
    }
    SGroup {
        title: "Clock"
        SRow { title: "24-hour time"; SToggle { checked: page.o.clock24h; onToggled: v => page.o.clock24h = v } }
        SRow { title: "Show seconds"; SToggle { checked: page.o.clockSeconds; onToggled: v => page.o.clockSeconds = v } }
        SRow { title: "Show date"; SToggle { checked: page.o.clockDate; onToggled: v => page.o.clockDate = v } }
    }
    SGroup {
        title: "PC Telemetry"
        footer: "Click the stats in the menu bar to open btop. Stats are read from /proc, the CPU sensor and nvidia-smi; nothing leaves your PC."
        SRow { title: "Show stats in the menu bar"; icon: "monitoring"; iconColor: Theme.green; SToggle { checked: page.o.statsEnabled; onToggled: v => page.o.statsEnabled = v } }
        SRow { title: "CPU usage"; SToggle { checked: page.o.statCpu; onToggled: v => page.o.statCpu = v } }
        SRow { title: "Memory used"; SToggle { checked: page.o.statRam; onToggled: v => page.o.statRam = v } }
        SRow {
            title: "GPU usage"
            subtitle: Stats.gpu < 0 ? "GPU not readable right now (NVIDIA driver mismatch: reboot fixes it)" : Math.round(Stats.gpu * 100) + "% · " + Stats.gpuTemp + "°C"
            SToggle { checked: page.o.statGpu; onToggled: v => page.o.statGpu = v }
        }
        SRow { title: "CPU temperature"; SToggle { checked: page.o.statTemp; onToggled: v => page.o.statTemp = v } }
        SRow { title: "Network speed"; SToggle { checked: page.o.statNet; onToggled: v => page.o.statNet = v } }
        SRow {
            title: "Update every"
            SSlider { from: 1; to: 10; step: 1; value: page.o.statsInterval; suffix: " s"; onMoved: v => page.o.statsInterval = v }
        }
    }
}

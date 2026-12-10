import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services
import qs.widgets

// PC stats in the menu bar; click opens btop
BarButton {
    id: root
    readonly property var o: Config.o
    visible: o.statsEnabled
    padding: 8

    function heat(v) { return v > 0.85 ? Theme.red : v > 0.6 ? Theme.orange : Theme.text }

    StatItem {
        visible: root.o.statCpu
        icon: "memory"
        value: Math.round(Stats.cpu * 100) + "%"
        tint: root.heat(Stats.cpu)
    }
    StatItem {
        visible: root.o.statRam
        icon: "memory_alt"
        value: Stats.ramUsed.toFixed(1) + "G"
        tint: root.heat(Stats.ramTotal ? Stats.ramUsed / Stats.ramTotal : 0)
    }
    StatItem {
        visible: root.o.statGpu && Stats.gpu >= 0
        icon: "developer_board"
        value: Math.round(Stats.gpu * 100) + "%"
        tint: root.heat(Stats.gpu)
    }
    StatItem {
        visible: root.o.statTemp && Stats.temp > 0
        icon: "device_thermostat"
        value: Math.round(Stats.temp) + "°"
        tint: Stats.temp > 85 ? Theme.red : Stats.temp > 72 ? Theme.orange : Theme.text
    }
    StatItem {
        visible: root.o.statNet
        icon: "swap_vert"
        value: "↓" + Stats.human(Stats.rx) + " ↑" + Stats.human(Stats.tx)
    }

    onClicked: Quickshell.execDetached([Config.terminal, "-e", "btop"])
}

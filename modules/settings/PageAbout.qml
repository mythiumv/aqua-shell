pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: page
    spacing: 22
    property var info: ({})

    Process {
        running: true
        command: ["sh", "-c", `
            . /etc/os-release; echo "os=$NAME"
            echo "kernel=$(uname -r)"
            echo "cpu=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2 | sed 's/^ *//')"
            echo "gpu=$(lspci 2>/dev/null | grep -iE 'vga|3d' | head -1 | sed 's/.*: //')"
            echo "mem=$(awk '/MemTotal/ {printf "%.1f GB", $2/1024/1024}' /proc/meminfo)"
            echo "disk=$(df -h / | awk 'NR==2 {print $3 " of " $2 " used"}')"
            echo "up=$(uptime -p | sed 's/^up //')"
            echo "wm=$(hyprctl version -j 2>/dev/null | grep -m1 '"tag"' | cut -d'"' -f4)"
            echo "qs=$(qs --version 2>/dev/null | head -1)"
        `]
        stdout: StdioCollector {
            onStreamFinished: {
                const o = {};
                for (const l of text.trim().split("\n")) { const i = l.indexOf("="); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1); }
                page.info = o;
            }
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: 16
        ClippingRectangle {
            implicitWidth: 72
            implicitHeight: 72
            radius: 18
            AquaMini { anchors.fill: parent }
            Icon { anchors.centerIn: parent; icon: "blur_on"; size: 42; fill: 1; color: "white" }
        }
        ColumnLayout {
            spacing: 2
            Label { text: page.info.os ?? "Linux"; font.pixelSize: 22; font.weight: Font.Bold }
            Label { text: "Aqua shell · Hyprland " + (page.info.wm ?? ""); color: Theme.textDim; font.pixelSize: 12 }
        }
    }

    SGroup {
        title: "This PC"
        Repeater {
            model: [["Chip", page.info.cpu], ["Graphics", page.info.gpu], ["Memory", page.info.mem], ["Startup disk", page.info.disk], ["Kernel", page.info.kernel], ["Uptime", page.info.up], ["Quickshell", page.info.qs]]
            SRow {
                id: r
                required property var modelData
                title: modelData[0]
                Label { text: r.modelData[1] ?? "…"; color: Theme.textDim; font.pixelSize: 12; Layout.maximumWidth: 380 }
            }
        }
    }
    SGroup {
        title: "Files"
        SRow {
            title: "Settings file"
            subtitle: Quickshell.shellPath("settings.json")
            SButton { text: "Open folder"; onClicked: Qt.openUrlExternally("file://" + Quickshell.shellDir) }
        }
    }
}

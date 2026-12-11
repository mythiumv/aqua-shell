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
        title: "Screen Recording"
        footer: Recorder.available
            ? "Start and stop from the Control Center, or the red dot in the menu bar. Recordings go to ~/Videos. A resolution above your screen's records at your screen's size."
            : "Install gpu-screen-recorder to record: sudo pacman -S gpu-screen-recorder"
        SRow {
            title: "Resolution"
            SSegmented {
                options: [{ label: "480p", value: "480" }, { label: "720p", value: "720" }, { label: "1080p", value: "1080" }, { label: "1440p", value: "1440" }]
                current: page.o.recRes
                onPicked: v => page.o.recRes = v
            }
        }
        SRow {
            title: "Frame rate"
            SSegmented {
                options: [{ label: "24", value: 24 }, { label: "30", value: 30 }, { label: "60", value: 60 }, { label: "120", value: 120 }]
                current: page.o.recFps
                onPicked: v => page.o.recFps = v
            }
        }
        SRow {
            title: "Codec"
            subtitle: "AV1 is smallest, H.264 plays everywhere"
            SSegmented {
                options: [{ label: "H.264", value: "h264" }, { label: "H.265", value: "hevc" }, { label: "AV1", value: "av1" }]
                current: page.o.recCodec
                onPicked: v => page.o.recCodec = v
            }
        }
    }
    SGroup {
        title: "Bitrate"
        footer: page.o.recAutoBitrate
            ? "Automatic keeps a constant very high quality at a steady frame rate: busy scenes get more bitrate, still ones less."
            : "Manual records at exactly this bitrate. Around 40 Mbps suits 1080p60; raise it for 1440p or 120 fps."
        SRow { title: "Automatic bitrate"; SToggle { checked: page.o.recAutoBitrate; onToggled: v => page.o.recAutoBitrate = v } }
        SRow {
            visible: !page.o.recAutoBitrate
            title: "Bitrate"
            SSlider { from: 5; to: 150; step: 1; value: page.o.recMbps; suffix: " Mbps"; onMoved: v => page.o.recMbps = v }
        }
    }
}

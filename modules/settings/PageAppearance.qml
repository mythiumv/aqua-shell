pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets
import "../../services/motion.js" as M

ColumnLayout {
    id: page
    readonly property var o: Config.o
    // Animation style picker: OS row, then that OS's versions
    readonly property var styles: M.catalog()
    readonly property string styleOs: M.PRESETS[Theme.motionStyle].os
    readonly property var styleVersions: (styles.find(s => s.os === styleOs) ?? { versions: [] }).versions
    spacing: 22

    SGroup {
        title: "Accent"
        SRow {
            title: "Accent colour"
            subtitle: page.o.funRainbow ? "Rainbow accent is on (Fun)" : ""
            Repeater {
                model: ["#0a84ff", "#bf5af2", "#ff375f", "#ff453a", "#ff9f0a", "#ffd60a", "#30d158", "#8e8e93"]
                Rectangle {
                    id: sw
                    required property string modelData
                    readonly property bool sel: page.o.accent.toLowerCase() === modelData
                    implicitWidth: 20
                    implicitHeight: 20
                    radius: 10
                    color: modelData
                    border.width: sel ? 2 : 0
                    border.color: "white"
                    scale: sel ? 1.12 : (sma.containsMouse ? 1.06 : 1)
                    Behavior on scale { Spring { role: "press"; ms: 300; speedScaled: false } }
                    MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true; onClicked: page.o.accent = sw.modelData }
                }
            }
        }
        SRow {
            title: "Custom colour"
            subtitle: "Any hex value, e.g. #ff6b00"
            STextField {
                implicitWidth: 110
                text: page.o.accent
                onAccepted: t => { if (/^#[0-9a-fA-F]{6}$/.test(t.trim())) page.o.accent = t.trim().toLowerCase() }
            }
        }
    }

    SGroup {
        title: "Materials"
        SRow {
            title: "Panel glass"
            subtitle: "Lower = more see-through"
            SSlider { from: 0.31; to: 0.95; value: page.o.glassOpacity; valueScale: 100; suffix: "%"; onMoved: v => page.o.glassOpacity = v }
        }
        SRow {
            title: "Menu bar glass"
            SSlider { from: 0.21; to: 0.95; value: page.o.barOpacity; valueScale: 100; suffix: "%"; onMoved: v => page.o.barOpacity = v }
        }
        SRow {
            title: "Corner roundness"
            SSlider { from: 6; to: 32; step: 1; value: page.o.radius; suffix: " px"; onMoved: v => page.o.radius = v }
        }
    }

    SGroup {
        title: "Blur"
        footer: "Applied to Hyprland live: affects the shell's glass and any transparent windows."
        SRow {
            title: "Blur size"
            SSlider { from: 1; to: 20; step: 1; value: page.o.blurSize; onMoved: v => page.o.blurSize = v }
        }
        SRow {
            title: "Blur passes"
            subtitle: "More passes = smoother frost, slightly more GPU"
            SSlider { from: 1; to: 5; step: 1; value: page.o.blurPasses; onMoved: v => page.o.blurPasses = v }
        }
        SRow {
            title: "Vibrancy"
            SSlider { from: 0; to: 1; step: 0.01; value: page.o.blurVibrancy; valueScale: 100; suffix: "%"; onMoved: v => page.o.blurVibrancy = v }
        }
    }

    SGroup {
        title: "Text & Motion"
        SRow {
            title: "Font"
            SSegmented {
                options: [{ label: "Adwaita Sans", value: "Adwaita Sans" }, { label: "Cantarell", value: "Cantarell" }, { label: "DejaVu Sans", value: "DejaVu Sans" }, { label: "Liberation", value: "Liberation Sans" }]
                current: page.o.font
                onPicked: v => page.o.font = v
            }
        }
        SRow {
            title: "Custom font"
            subtitle: "Any installed font family"
            STextField { implicitWidth: 160; text: page.o.font; onAccepted: t => { if (t.trim()) page.o.font = t.trim() } }
        }
        SRow {
            title: "Animation style"
            subtitle: "Move like another phone OS"
            SSegmented {
                options: page.styles.map(s => ({ label: s.label, value: s.os }))
                current: page.styleOs
                onPicked: v => {
                    const s = page.styles.find(x => x.os === v);
                    if (s && v !== page.styleOs) page.o.motionStyle = s.versions[s.versions.length - 1].id;
                }
            }
        }
        SRow {
            title: "Version"
            visible: page.styleVersions.length > 0
            SSegmented {
                options: page.styleVersions.map(v => ({ label: v.label, value: v.id }))
                current: Theme.motionStyle
                onPicked: v => page.o.motionStyle = v
            }
        }
        SRow {
            title: "Animation speed"
            subtitle: "Like HyperOS's animation speed setting"
            SSegmented {
                options: [{ label: "Relaxed", value: "relaxed" }, { label: "Balanced", value: "balanced" }, { label: "Fast", value: "fast" }]
                current: page.o.motion
                onPicked: v => page.o.motion = v
            }
        }
        SRow {
            title: "Extra smooth"
            subtitle: "Slower, softer animations everywhere, windows included"
            SToggle { checked: page.o.motionSmooth; onToggled: v => page.o.motionSmooth = v }
        }
        SRow {
            title: "Signature moves"
            subtitle: "Choreography like the real phone, not just its timing"
            SToggle { checked: page.o.motionMoves; onToggled: v => page.o.motionMoves = v }
        }
    }
}

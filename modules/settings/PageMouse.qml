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
        title: "Mouse"
        footer: "Games that read the mouse directly (like CS2 with raw input) ignore pointer speed and acceleration."
        SRow {
            title: "Pointer speed"
            SSlider { from: -1; to: 1; step: 0.05; value: page.o.mouseSpeed; decimals: 2; onMoved: v => page.o.mouseSpeed = v }
        }
        SRow {
            title: "Acceleration"
            subtitle: "Flat: the pointer moves exactly as far as the mouse"
            SSegmented {
                options: [{ label: "Adaptive", value: "adaptive" }, { label: "Flat", value: "flat" }]
                current: page.o.mouseAccel
                onPicked: v => page.o.mouseAccel = v
            }
        }
        SRow {
            title: "Scroll speed"
            SSlider { from: 0.25; to: 3; step: 0.05; value: page.o.scrollFactor; decimals: 2; suffix: "×"; onMoved: v => page.o.scrollFactor = v }
        }
        SRow { title: "Natural scrolling"; subtitle: "Content follows your fingers"; SToggle { checked: page.o.naturalScroll; onToggled: v => page.o.naturalScroll = v } }
        SRow { title: "Left-handed buttons"; SToggle { checked: page.o.leftHanded; onToggled: v => page.o.leftHanded = v } }
        SRow { title: "Focus follows mouse"; subtitle: "Windows get focus when the pointer moves over them"; SToggle { checked: page.o.focusFollowsMouse; onToggled: v => page.o.focusFollowsMouse = v } }
    }
    SGroup {
        title: "Cursor"
        footer: "Cursor themes you install (to /usr/share/icons or ~/.local/share/icons) show up here."
        SRow {
            title: "Theme"
            SSegmented {
                options: HyprSync.cursorThemes.map(t => ({ label: t, value: t }))
                current: page.o.cursorTheme
                onPicked: v => page.o.cursorTheme = v
            }
        }
        SRow {
            title: "Size"
            SSlider { from: 16; to: 64; step: 4; value: page.o.cursorSize; suffix: " px"; onMoved: v => page.o.cursorSize = v }
        }
    }
}

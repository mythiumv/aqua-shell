import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

ColumnLayout {
    id: page
    readonly property var o: Config.o
    spacing: 22

    SGroup {
        title: "Motion"
        SRow {
            title: "Motion blur"
            subtitle: "Real velocity-based blur: panels, banners, the dock and the island streak in the direction they move"
            icon: "blur_linear"; iconColor: "#5e5ce6"
            SToggle { checked: page.o.funMotionBlur; onToggled: v => page.o.funMotionBlur = v }
        }
        SRow {
            title: "Over-exaggerated animations"
            subtitle: "Huge overshoot and jelly springs for the shell and Hyprland itself (windows, workspaces). HyperOS on a sugar rush"
            icon: "animation"; iconColor: "#ff9f0a"
            SToggle { checked: page.o.funExaggerated; onToggled: v => page.o.funExaggerated = v }
        }
        SRow {
            title: "Jiggle mode"
            subtitle: "Everything wobbles like rearranging the iPhone home screen. Dock icons get − badges to unpin them"
            icon: "vibration"; iconColor: "#ff375f"
            SToggle { checked: page.o.funJiggle; onToggled: v => page.o.funJiggle = v }
        }
        SRow {
            title: "Squash & stretch"
            subtitle: "Panels land like jelly: they flatten wide, spring tall, then settle"
            icon: "compress"; iconColor: "#30d158"
            SToggle { checked: page.o.funSquash; onToggled: v => page.o.funSquash = v }
        }
    }
    SGroup {
        title: "Dynamic Island"
        SRow {
            title: "Liquid island"
            subtitle: "Drag the island down: it drips like goo, and pulled hard a droplet tears off. Let go and the island swallows it back"
            icon: "water_drop"; iconColor: "#0a84ff"
            SToggle { checked: page.o.funLiquidIsland; onToggled: v => page.o.funLiquidIsland = v }
        }
        SRow {
            title: "Party island"
            subtitle: "Rainbow glow around the island; it pulses to a beat while music plays"
            icon: "celebration"; iconColor: "#bf5af2"
            SToggle { checked: page.o.funPartyIsland; onToggled: v => page.o.funPartyIsland = v }
        }
    }
    SGroup {
        title: "Looks"
        SRow {
            title: "Classic Macintosh"
            subtitle: "1-bit dithered black & white, chunky pixels, sharp corners, a smiling computer in the menu bar"
            icon: "computer"; iconColor: "#636366"
            SToggle { checked: page.o.funClassicMac; onToggled: v => page.o.funClassicMac = v }
        }
        SRow {
            title: "Rainbow accent"
            subtitle: "The accent colour slowly cycles through the spectrum"
            icon: "palette"; iconColor: "#ff453a"
            SToggle { checked: page.o.funRainbow; onToggled: v => page.o.funRainbow = v }
        }
        SRow {
            title: "Wallpaper parallax"
            subtitle: "The wallpaper glides sideways as you switch workspaces"
            icon: "panorama"; iconColor: "#30d158"
            SToggle { checked: page.o.funParallax; onToggled: v => page.o.funParallax = v }
        }
        SRow {
            title: "Hyprland blur style"
            subtitle: "Experimental: Hyprland's built-in blur variants (glass, acrylic, aurora…). 0 = normal frost"
            icon: "lens_blur"; iconColor: "#64d2ff"
            SSlider { trackWidth: 160; from: 0; to: 8; step: 1; value: page.o.funBlurVariant; onMoved: v => page.o.funBlurVariant = v }
        }
    }
    SGroup {
        title: "Sound"
        SRow {
            title: "Keyboard clicks"
            subtitle: "Soft click sounds when typing in Spotlight, the lock screen and Settings"
            icon: "keyboard"; iconColor: "#8e8e93"
            SToggle { checked: page.o.funKeySounds; onToggled: v => page.o.funKeySounds = v }
        }
    }
    SGroup {
        title: "Looks"
        SRow {
            title: "Rim glow"
            subtitle: "A soft halo in your accent colour around glass panels"
            icon: "flare"; iconColor: "#64d2ff"
            SToggle { checked: page.o.funRimGlow; onToggled: v => page.o.funRimGlow = v }
        }
        SRow {
            title: "CRT"
            subtitle: "Scanlines, a vignette and a faint flicker over the whole screen, like an old tube monitor"
            icon: "tv"; iconColor: "#bf5af2"
            SToggle { checked: page.o.funCrt; onToggled: v => page.o.funCrt = v }
        }
    }
}

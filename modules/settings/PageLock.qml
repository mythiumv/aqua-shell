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
        title: "Lock Screen"
        footer: "Keep Awake (Control Center) and apps playing video stop the automatic lock."
        SRow {
            title: "Lock automatically after"
            subtitle: page.o.idleLockMinutes === 0 ? "Never" : ""
            SSlider { from: 0; to: 60; step: 1; value: page.o.idleLockMinutes; suffix: " min"; onMoved: v => page.o.idleLockMinutes = v }
        }
        SRow { title: "Lock before sleep"; SToggle { checked: page.o.lockBeforeSleep; onToggled: v => page.o.lockBeforeSleep = v } }
        SRow { title: "Show media"; subtitle: "What's playing, with controls and synced lyrics"; SToggle { checked: page.o.lockMedia; onToggled: v => page.o.lockMedia = v } }
    }
    SGroup {
        title: "Test"
        footer: "The preview is a lookalike window, not a real lock. Type your password: if it closes, the real lock (Super+L) will accept it too. Esc on an empty field closes it."
        SRow {
            title: "Preview the lock screen"
            SButton { text: "Preview"; onClicked: { Ui.settingsOpen = false; Ui.lockPreview = true } }
        }
        SRow {
            title: "Lock now"
            SButton { text: "Lock"; icon: "lock"; onClicked: { Ui.settingsOpen = false; Ui.lock() } }
        }
    }
}

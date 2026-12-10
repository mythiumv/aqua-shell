pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: page
    readonly property var o: Config.o
    readonly property var apps: [...new Set([...Notifs.seenApps, ...o.mutedApps])].sort()
    spacing: 22

    SGroup {
        title: "Notifications"
        SRow {
            title: "Focus (Do Not Disturb)"
            subtitle: "Silences banners; urgent notifications still show"
            icon: "dark_mode"
            iconColor: Theme.indigo
            SToggle { checked: page.o.dnd; onToggled: v => page.o.dnd = v }
        }
        SRow {
            title: "Banner duration"
            SSlider { from: 2; to: 15; step: 1; value: page.o.bannerSeconds; suffix: " s"; onMoved: v => page.o.bannerSeconds = v }
        }
    }
    SGroup {
        title: "Apps"
        footer: page.apps.length ? "Turn an app off to mute its banners. Apps appear here once they've sent a notification." : "Apps appear here once they've sent a notification."
        Repeater {
            model: page.apps
            SRow {
                id: r
                required property string modelData
                title: modelData
                subtitle: page.o.mutedApps.includes(modelData) ? "Muted" : "Allowed"
                SToggle {
                    checked: !page.o.mutedApps.includes(r.modelData)
                    onToggled: v => page.o.mutedApps = v ? page.o.mutedApps.filter(a => a !== r.modelData) : [...page.o.mutedApps, r.modelData]
                }
            }
        }
    }
}

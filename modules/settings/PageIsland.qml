import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

ColumnLayout {
    id: page
    readonly property var o: Config.o
    spacing: 22

    SGroup {
        title: "Dynamic Island"
        footer: "Super+M expands the player. Liquid and Party island live in Fun."
        SRow { title: "Show the Dynamic Island"; SToggle { checked: page.o.islandEnabled; onToggled: v => page.o.islandEnabled = v } }
        SRow { title: "Now playing"; subtitle: "Album art and bars while music plays"; SToggle { checked: page.o.islandMedia; onToggled: v => page.o.islandMedia = v } }
        SRow { title: "Lyrics"; subtitle: "Synced lyrics from Riff in the expanded player"; SToggle { checked: page.o.islandLyrics; onToggled: v => page.o.islandLyrics = v } }
        SRow { title: "Volume indicator"; subtitle: "Island becomes a slider when you change volume"; SToggle { checked: page.o.islandOsd; onToggled: v => page.o.islandOsd = v } }
        SRow { title: "Cut-out in the menu bar"; subtitle: "A rounded gap in the bar's glass around the island"; SToggle { checked: page.o.islandCutout; onToggled: v => page.o.islandCutout = v } }
        SRow { title: "Privacy indicator"; subtitle: "Green dot for the microphone, orange for screen sharing or recording"; SToggle { checked: page.o.islandPrivacy; onToggled: v => page.o.islandPrivacy = v } }
        SRow { title: "Notification peek"; subtitle: "Briefly shows the app and title"; SToggle { checked: page.o.islandNotifs; onToggled: v => page.o.islandNotifs = v } }
    }
}

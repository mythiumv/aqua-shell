pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets

ColumnLayout {
    id: page
    readonly property var o: Config.o
    spacing: 22
    property string query: ""

    function move(i, d) {
        const p = [...o.pinned];
        const j = i + d;
        if (j < 0 || j >= p.length) return;
        [p[i], p[j]] = [p[j], p[i]];
        o.pinned = p;
    }

    SGroup {
        title: "Dock"
        SRow { title: "Show the dock"; SToggle { checked: page.o.dockEnabled; onToggled: v => page.o.dockEnabled = v } }
        SRow {
            title: "Automatically hide"
            subtitle: "Shows on empty workspaces or when you touch the bottom edge. Never over fullscreen."
            SToggle { checked: page.o.dockAutohide; onToggled: v => page.o.dockAutohide = v }
        }
        SRow {
            title: "Icon size"
            SSlider { from: 32; to: 80; step: 1; value: page.o.dockSize; suffix: " px"; onMoved: v => page.o.dockSize = v }
        }
        SRow {
            title: "Magnification"
            SSlider { from: 1; to: 2.2; step: 0.05; value: page.o.dockMagnify; decimals: 2; suffix: "×"; onMoved: v => page.o.dockMagnify = v }
        }
        SRow { title: "Downloads stack"; subtitle: "Your newest downloads, at the right end of the dock"; SToggle { checked: page.o.dockStack; onToggled: v => page.o.dockStack = v } }
    }

    SGroup {
        title: "Pinned apps"
        footer: "Tip: turn on Jiggle mode in Fun to remove apps straight from the dock."
        Repeater {
            model: page.o.pinned
            SRow {
                id: pr
                required property string modelData
                required property int index
                readonly property var entry: DesktopEntries.byId(modelData)
                title: entry?.name ?? modelData
                subtitle: entry ? "" : "Not installed"
                IconImage {
                    source: Quickshell.iconPath(pr.entry?.icon ?? "", "application-x-executable")
                    implicitSize: 24
                    Layout.preferredWidth: 24
                }
                SButton { icon: "arrow_upward"; onClicked: page.move(pr.index, -1) }
                SButton { icon: "arrow_downward"; onClicked: page.move(pr.index, 1) }
                SButton { icon: "close"; onClicked: page.o.pinned = page.o.pinned.filter((_, i) => i !== pr.index) }
            }
        }
        SRow {
            title: "Add an app"
            STextField { implicitWidth: 220; icon: "search"; placeholder: "Search apps"; onEdited: t => page.query = t }
        }
        Repeater {
            model: Apps.search(page.query).filter(e => !page.o.pinned.includes(e.id)).slice(0, 5)
            SRow {
                id: ar
                required property var modelData
                title: modelData.name
                subtitle: modelData.genericName || ""
                IconImage { source: Quickshell.iconPath(ar.modelData.icon, "application-x-executable"); implicitSize: 24; Layout.preferredWidth: 24 }
                SButton { text: "Add"; icon: "add"; primary: true; onClicked: page.o.pinned = [...page.o.pinned, ar.modelData.id] }
            }
        }
    }
}

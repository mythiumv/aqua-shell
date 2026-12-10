pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.widgets

ColumnLayout {
    id: page
    spacing: 22
    readonly property var groups: [
        { title: "Aqua", rows: [["Spotlight", "Super Space  /  Super X"], ["Control Center", "Super A"], ["Notification Center", "Super N"], ["Expand the Dynamic Island", "Super M"], ["Lock screen", "Super L"], ["System Settings", "Super ,"]] },
        { title: "Media", rows: [["Play / pause", "Media key"], ["Next / previous", "Media keys"], ["Volume", "Volume keys, or scroll the bar speaker"], ["Mute", "Middle-click the bar speaker"]] },
        { title: "Windows", rows: [["Terminal", "Super 2"], ["Firefox", "Super 1"], ["Files", "Super E"], ["Toggle floating", "Super Z"], ["Next workspace", "Super → / Super Tab"], ["Previous workspace", "Super ←"], ["Go to workspace N", "Super Shift N"], ["Move window to workspace N", "Super Ctrl N"], ["Close window", "Super Middle-click"], ["Power off", "Ctrl Shift Alt Q"]] }
    ]

    Repeater {
        model: page.groups
        SGroup {
            id: g
            required property var modelData
            title: modelData.title
            Repeater {
                model: g.modelData.rows
                SRow {
                    id: r
                    required property var modelData
                    title: modelData[0]
                    Rectangle {
                        implicitWidth: k.implicitWidth + 14
                        implicitHeight: 22
                        radius: 5
                        color: Qt.rgba(1, 1, 1, 0.1)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.12)
                        Label { id: k; anchors.centerIn: parent; text: r.modelData[1]; font.pixelSize: 12 }
                    }
                }
            }
        }
    }
    Label {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: "Shortcuts are defined in ~/.config/hypr/hyprland.lua."
        font.pixelSize: 11
        color: Theme.textFaint
    }
}

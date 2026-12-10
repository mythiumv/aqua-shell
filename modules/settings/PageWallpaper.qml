pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets
import qs.modules.wallpaper

ColumnLayout {
    id: page
    spacing: 22
    readonly property var folders: [Quickshell.env("HOME") + "/Pictures", Quickshell.env("HOME") + "/Pictures/Wallpapers", "/usr/share/wallpapers/cachyos-wallpapers"]

    SGroup {
        title: "Wallpaper"
        Flow {
            Layout.fillWidth: true
            Layout.margins: 12
            spacing: 12
            WallThumb { path: ""; label: "Aqua (built-in)" }
            Repeater {
                model: page.folders
                Repeater {
                    id: folderRep
                    required property string modelData
                    model: FolderListModel {
                        folder: "file://" + folderRep.modelData
                        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp"]
                        showDirs: false
                    }
                    WallThumb {
                        required property string filePath
                        required property string fileBaseName
                        path: filePath
                        label: fileBaseName
                    }
                }
            }
        }
    }
    SGroup {
        footer: "Put images in ~/Pictures or ~/Pictures/Wallpapers and they show up here."
        SRow {
            title: "Image path"
            STextField {
                implicitWidth: 300
                placeholder: "/path/to/image.png"
                text: Wall.path
                onAccepted: t => Wall.set(t.trim())
            }
        }
    }
}

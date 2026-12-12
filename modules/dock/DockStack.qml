pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.widgets
import qs.modules.menu
import "../../services/mission.js" as M

// Downloads stack: the newest files in a glass grid above the dock icon
AnimatedPanel {
    id: win
    anchors { bottom: true; left: true }
    margins { bottom: Config.o.dockSize + 30; left: Math.min((screen?.width ?? 1920) - contentWidth - 6, Math.max(6, Ui.stackX - contentWidth / 2)) }
    contentWidth: 4 * 92 + 28
    contentHeight: card.height
    open: Ui.stackOpen && Ui.onScreen(screenName)
    origin: Item.Bottom
    onDismissed: Ui.stackOpen = false

    property var files: []
    property string dir: ""
    onOpenChanged: if (open) query.running = true

    Process {
        id: query
        command: ["sh", "-c", 'd=$(xdg-user-dir DOWNLOAD 2>/dev/null); { [ -d "$d" ] && [ "$d" != "$HOME" ]; } || d="$HOME/Downloads"; printf "%s\\0" "$d"; find "$d" -maxdepth 1 -type f -printf "%T@ %p\\0" 2>/dev/null; true']
        stdout: StdioCollector {
            onStreamFinished: {
                const i = text.indexOf("\0");
                win.dir = i > 0 ? text.slice(0, i) : "";
                win.files = M.parseRecent(i > 0 ? text.slice(i + 1) : "");
            }
        }
    }
    function openPath(p) { Quickshell.execDetached(["xdg-open", p]); Ui.stackOpen = false }

    Glass {
        id: card
        width: parent.width
        height: col.implicitHeight + 28
        radius: 18

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            Label { text: "Downloads"; font.pixelSize: 15; font.weight: Font.Bold; Layout.leftMargin: 4 }
            Label {
                visible: win.files.length === 0
                text: "No files"
                color: Theme.textDim
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 16; Layout.bottomMargin: 16
            }
            Grid {
                columns: 4
                spacing: 0
                Repeater {
                    model: win.files
                    Rectangle {
                        id: f
                        required property var modelData
                        readonly property string kind: M.fileKind(modelData.name)
                        width: 92; height: 100
                        radius: 10
                        color: fma.containsMouse ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
                        Image {
                            id: icon
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 8
                            width: 52; height: 52
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            sourceSize: Qt.size(104, 104)
                            source: f.kind === "image" ? "file://" + f.modelData.path.split("/").map(encodeURIComponent).join("/")
                                                        : Quickshell.iconPath(M.kindIcon(f.kind), "text-x-generic")
                        }
                        // undecodable images (heic without plugins, corrupt files): the file icon instead
                        Image {
                            anchors.fill: icon
                            visible: icon.status === Image.Error
                            source: visible ? Quickshell.iconPath(M.kindIcon(f.kind), "text-x-generic") : ""
                            sourceSize: Qt.size(104, 104)
                        }
                        Label {
                            anchors.top: icon.bottom
                            anchors.topMargin: 6
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 10
                            text: f.modelData.name.replace(/\n/g, " ")
                            font.pixelSize: 11
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WrapAnywhere
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                        MouseArea { id: fma; anchors.fill: parent; hoverEnabled: true; onClicked: win.openPath(f.modelData.path) }
                    }
                }
            }
            MenuItem { text: "Open in Files"; onTriggered: if (win.dir) win.openPath(win.dir) }
        }
    }
}

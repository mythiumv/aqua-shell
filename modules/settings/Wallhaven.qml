pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets
import "../../services/visuals.js" as V

// Settings → Wallpaper → Wallhaven: search wallhaven.cc, click to download into
// ~/Pictures/Wallpapers and set. Requests only happen while this page is open.
ColumnLayout {
    id: wh
    spacing: 22
    readonly property var o: Config.o
    property string query: ""
    property string sorting: "toplist"
    property int page: 1
    property var results: []
    property bool loading: false
    property bool more: false
    property string status: ""
    property string downloading: ""   // id being downloaded
    readonly property string dir: Quickshell.env("HOME") + "/Pictures/Wallpapers"

    function search(reset) {
        if (reset) { page = 1; results = []; }
        loading = true;
        status = "";
        const url = V.searchUrl({ q: query, sorting: sorting, page: page, key: o.wallhavenKey, sketchy: o.wallhavenSketchy, nsfw: o.wallhavenNsfw });
        const x = new XMLHttpRequest();
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return;
            loading = false;
            if (x.status === 200) {
                let j = null;
                try { j = JSON.parse(x.responseText); } catch (e) {}
                const r = V.parseResults(j);
                results = results.concat(r);
                more = !!(j && j.meta && j.meta.current_page < j.meta.last_page);
                if (!results.length) status = "No wallpapers found";
            } else if (x.status === 401) status = "Wallhaven didn't accept the API key";
            else if (x.status === 429) status = "Too many requests: try again in a minute";
            else status = "Can't reach Wallhaven right now";
        };
        x.open("GET", url);
        x.send();
    }
    Component.onCompleted: search(true)

    function pick(item) {
        if (dl.running) return;
        downloading = item.id;
        dl.target = dir + "/" + V.fileName(item);
        dl.command = ["sh", "-c", 'mkdir -p "$1" && f="$1/$2" && { [ -s "$f" ] || { curl -fsSL --max-time 90 -o "$f.part" "$3" && mv "$f.part" "$f"; }; }', "sh", dir, V.fileName(item), item.full];
        dl.running = true;
    }
    Process {
        id: dl
        property string target: ""
        onExited: code => {
            wh.downloading = "";
            if (code === 0) Wall.set(target);
            else wh.status = "Download failed";
        }
    }

    SGroup {
        title: "Wallhaven"
        footer: "Wallpapers from wallhaven.cc, saved to ~/Pictures/Wallpapers when you pick one."
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: 12
            spacing: 10
            STextField {
                Layout.fillWidth: true
                icon: "search"
                placeholder: "Search, e.g. snow mountains"
                onAccepted: t => { wh.query = t.trim(); wh.search(true); }
            }
            SSegmented {
                options: [{ label: "Top", value: "toplist" }, { label: "Latest", value: "date_added" }, { label: "Random", value: "random" }]
                current: wh.sorting
                onPicked: v => { wh.sorting = v; wh.search(true); }
            }
        }
        Flow {
            Layout.fillWidth: true
            Layout.leftMargin: 12; Layout.rightMargin: 12; Layout.bottomMargin: 12
            spacing: 10
            Repeater {
                model: wh.results
                Item {
                    id: th
                    required property var modelData
                    width: 196; height: 132
                    readonly property bool busy: wh.downloading === modelData.id
                    ClippingRectangle {
                        id: frame
                        width: parent.width; height: 110
                        radius: 8
                        color: "#1c1c1e"
                        border.width: Wall.path.endsWith("/" + V.fileName(th.modelData)) ? 3 : 0
                        border.color: Theme.accent
                        scale: tma.pressed ? 0.95 : tma.containsMouse ? 1.03 : 1
                        Behavior on scale { Spring { duration: 260 } }
                        Image {
                            anchors.fill: parent
                            source: th.modelData.thumb
                            sourceSize: Qt.size(392, 220)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            opacity: th.busy ? 0.4 : 1
                        }
                        Icon {
                            anchors.centerIn: parent
                            visible: th.busy
                            icon: "progress_activity"
                            size: 28
                            RotationAnimation on rotation { running: th.busy; from: 0; to: 360; duration: 900; loops: Animation.Infinite }
                        }
                    }
                    Label {
                        anchors.top: frame.bottom
                        anchors.topMargin: 4
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: th.modelData.res
                        font.pixelSize: 11
                        color: Theme.textDim
                    }
                    MouseArea { id: tma; anchors.fill: frame; hoverEnabled: true; onClicked: wh.pick(th.modelData) }
                }
            }
        }
        Label {
            visible: wh.status !== "" || wh.loading
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 12
            text: wh.loading ? "Loading…" : wh.status
            color: Theme.textDim
        }
        SButton {
            visible: wh.more && !wh.loading
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: 12
            text: "Load more"
            onClicked: { wh.page += 1; wh.search(false); }
        }
    }
    SGroup {
        title: "Wallhaven account"
        footer: "Optional. With an API key (wallhaven.cc → Settings → Account) you can include Sketchy and NSFW wallpapers. The key stays in Aqua's settings file on this PC."
        SRow {
            title: "API key"
            STextField {
                implicitWidth: 260
                echoMode: TextInput.Password
                placeholder: "Paste your key"
                text: wh.o.wallhavenKey
                onAccepted: t => { wh.o.wallhavenKey = t.trim(); wh.search(true); }
            }
        }
        SRow { visible: wh.o.wallhavenKey !== ""; title: "Include Sketchy"; SToggle { checked: wh.o.wallhavenSketchy; onToggled: v => { wh.o.wallhavenSketchy = v; wh.search(true); } } }
        SRow { visible: wh.o.wallhavenKey !== ""; title: "Include NSFW"; SToggle { checked: wh.o.wallhavenNsfw; onToggled: v => { wh.o.wallhavenNsfw = v; wh.search(true); } } }
    }
}

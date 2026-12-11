pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Current wallpaper ("" = built-in Aqua gradient), stored in settings
Singleton {
    id: root
    readonly property string path: Config.o.wallpaper
    function set(p) { Config.o.wallpaper = p ? p : "" }

    // Wallhaven downloads live here, not in Settings, so closing Settings doesn't kill them.
    // Arguments are checked by visuals.js (id [a-z0-9], wallhaven.cc URL) and passed positionally.
    property string downloading: ""
    signal downloadFailed()
    function download(id, dir, name, url) {
        if (dl.running) return;
        downloading = id;
        dl.target = dir + "/" + name;
        dl.command = ["sh", "-c", 'mkdir -p "$1" && f="$1/$2" && { [ -s "$f" ] || { curl -fsSL --max-time 90 -o "$f.part" "$3" && mv "$f.part" "$f"; }; }', "sh", dir, name, url];
        dl.running = true;
    }
    Process {
        id: dl
        property string target: ""
        onExited: code => {
            root.downloading = "";
            if (code === 0) root.set(target);
            else root.downloadFailed();
        }
    }
}

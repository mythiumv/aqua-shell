pragma Singleton
import QtQuick
import Quickshell
import qs.config

// Current wallpaper ("" = built-in Aqua gradient), stored in settings
Singleton {
    readonly property string path: Config.o.wallpaper
    function set(p) { Config.o.wallpaper = p ? p : "" }
}

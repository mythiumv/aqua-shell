pragma Singleton
import QtQuick
import Quickshell
import qs.config

Singleton {
    function sleep() {
        if (Config.o.lockBeforeSleep) Ui.lock();
        Quickshell.execDetached(["sh", "-c", "sleep 0.6; systemctl suspend"]);
    }
    function restart() { Quickshell.execDetached(["systemctl", "reboot"]) }
    function shutdown() { Quickshell.execDetached(["systemctl", "poweroff"]) }
    function logout() { Quickshell.execDetached(["sh", "-c", "loginctl terminate-session \"$XDG_SESSION_ID\""]) }
    function run(action) {
        if (action === "restart") restart();
        else if (action === "shutdown") shutdown();
        else if (action === "logout") logout();
    }
}

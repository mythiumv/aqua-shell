pragma Singleton
import QtQuick
import Quickshell
import qs.config

// Original synthesized key clicks (Fun → Keyboard clicks), for typing in the shell's own fields.
// Played through pw-play: Qt's SoundEffect stays silent on PipeWire here.
Singleton {
    id: root
    readonly property bool on: Config.o.funKeySounds

    function play(name) {
        Quickshell.execDetached(["pw-play", "--volume", "0.6", "--media-role", "Notification", Quickshell.shellPath("assets/sounds/" + name + ".wav")]);
    }

    // call from Keys.onPressed (leave event.accepted alone)
    function type(e) {
        if (!on || e.isAutoRepeat && e.key !== Qt.Key_Backspace) return;
        if (e.key === Qt.Key_Backspace || e.key === Qt.Key_Delete) play("delete");
        else if (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) play("modifier");
        else if (e.text) play("key");
    }
}

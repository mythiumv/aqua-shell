import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services

Scope {
    // The real session lock (ext-session-lock: input can't escape it)
    WlSessionLock {
        id: lock
        locked: Ui.locked

        WlSessionLockSurface {
            color: "black"
            LockContent {
                anchors.fill: parent
                onUnlocked: Ui.locked = false
            }
        }
    }

    // Harmless look-alike for checking the design / your password: qs -c aqua ipc call aqua lockPreview
    LazyLoader {
        active: Ui.lockPreview
        PanelWindow {
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "black"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "aqua-lockpreview"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            LockContent {
                anchors.fill: parent
                onUnlocked: Ui.lockPreview = false
                Keys.onEscapePressed: Ui.lockPreview = false
            }
        }
    }

    // Auto-lock when idle (respects Keep Awake and apps that inhibit idle, e.g. video)
    IdleMonitor {
        enabled: Config.o.idleLockMinutes > 0 && !Ui.locked
        timeout: Config.o.idleLockMinutes * 60
        respectInhibitors: true
        onIsIdleChanged: if (isIdle) Ui.lock()
    }
}

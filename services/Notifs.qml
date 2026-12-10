pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs.config

Singleton {
    id: root
    property var popups: []
    property var times: ({})
    readonly property var history: server.trackedNotifications.values
    signal arrived(Notification n)
    // apps that have sent notifications this session (for the mute list in Settings)
    property var seenApps: []

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        imageSupported: true

        onNotification: n => {
            n.tracked = true;
            if (n.appName && !root.seenApps.includes(n.appName)) root.seenApps = [...root.seenApps, n.appName];
            root.times[n.id] = Date.now();
            if (Config.o.mutedApps.includes(n.appName)) return;
            if (Config.o.dnd && n.urgency !== NotificationUrgency.Critical) return;
            root.popups = [n, ...root.popups].slice(0, 5);
            root.arrived(n);
        }
    }

    function removePopup(n) { popups = popups.filter(p => p && p !== n) }
    function dismiss(n) { removePopup(n); n.dismiss() }
    function clearAll() {
        for (const n of [...history]) n.dismiss();
        popups = [];
    }
    function invokeDefault(n) {
        const a = n.actions.find(a => a.identifier === "default") ?? null;
        if (a) a.invoke(); else dismiss(n);
    }

    // notify-send -i puts the icon into image as image://icon/<name>
    function isIconImage(img) { return !img || img.startsWith("image://icon/") }
    function thumbFor(n) { return isIconImage(n?.image) ? "" : n.image }

    function iconFor(n) {
        let ic = n.appIcon;
        if (!ic && n.image && n.image.startsWith("image://icon/")) ic = n.image.substring(13);
        if (ic) return ic.startsWith("/") ? "file://" + ic : ic.includes("://") ? ic : Quickshell.iconPath(ic, true);
        const e = DesktopEntries.heuristicLookup(n.desktopEntry || n.appName);
        return e ? Quickshell.iconPath(e.icon, true) : "";
    }

    function ago(n, now) {
        const t = times[n.id];
        if (!t) return "";
        const m = Math.floor((now - t) / 60000);
        if (m < 1) return "now";
        if (m < 60) return m + "m ago";
        const h = Math.floor(m / 60);
        return h < 24 ? h + "h ago" : Math.floor(h / 24) + "d ago";
    }
}

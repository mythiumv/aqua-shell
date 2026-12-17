pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config
import "search.js" as Search

// App search + launching
Singleton {
    id: root
    readonly property var all: DesktopEntries.applications.values.filter(e => !e.noDisplay)

    function score(e, q) {
        const name = e.name.toLowerCase();
        if (name === q) return 100;
        if (name.startsWith(q)) return 80;
        if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q))) return 60;
        if (name.includes(q)) return 45;
        const extra = [e.genericName, e.comment, ...(e.keywords ?? []), e.id].join(" ").toLowerCase();
        if (extra.includes(q)) return 25;
        // fuzzy subsequence
        let i = 0;
        for (const c of name) if (c === q[i]) i++;
        return i === q.length ? 10 : 0;
    }

    function search(text) {
        const q = text.trim().toLowerCase();
        if (!q) return [];
        return all.map(e => ({ e, s: score(e, q) }))
            .filter(x => x.s > 0)
            .sort((a, b) => b.s - a.s || a.e.name.localeCompare(b.e.name))
            .slice(0, 7)
            .map(x => x.e);
    }

    // Spotlight "> " commands
    readonly property var commands: [
        { name: "Lock Screen", icon: "lock", run: () => Ui.lock() },
        { name: "Do Not Disturb", icon: "do_not_disturb_on", run: () => Config.o.dnd = !Config.o.dnd },
        { name: "System Settings", icon: "settings", run: () => Ui.openSettings("") },
        { name: "Wallpaper", icon: "wallpaper", run: () => Ui.openSettings("wallpaper") },
        { name: "Control Center", icon: "toggle_on", run: () => Ui.toggleCC() },
        { name: "Notifications", icon: "notifications", run: () => Ui.toggleNC() },
        { name: "Restart Aqua", icon: "refresh", run: () => Quickshell.reload(true) },
        { name: "Sleep", icon: "bedtime", run: () => Quickshell.execDetached(["systemctl", "suspend"]) },
        { name: "Restart", icon: "restart_alt", run: () => Ui.confirm = "restart" },
        { name: "Log Out", icon: "logout", run: () => Ui.confirm = "logout" },
        { name: "Shut Down", icon: "power_settings_new", run: () => Ui.confirm = "shutdown" }
    ]

    // open Hyprland windows whose title or app id contains the query
    function windows(text) {
        const q = text.trim().toLowerCase();
        if (!q) return [];
        return Hyprland.toplevels.values
            .map(t => ({ address: t.address, title: t.title, appId: t.wayland?.appId ?? t.lastIpcObject?.class ?? "" }))
            .filter(w => Search.windowMatches(w, q))
            .slice(0, 5);
    }

    function focusWindow(address) {
        const a = address.startsWith("0x") ? address : "0x" + address;
        Quickshell.execDetached(["hyprctl", "dispatch", `hl.dsp.focus({ window = "address:${a}" })`]);
    }

    // Minimize = park the window on a hidden special workspace (Hyprland has no real minimize).
    // The dock brings it back with restore().
    readonly property string minimizedWs: "special:minimized"
    function hyprFor(t) { return Hyprland.toplevels.values.find(h => h.wayland === t) ?? null }
    function isMinimized(t) { return hyprFor(t)?.workspace?.name === minimizedWs }
    function restore(t) {
        const h = hyprFor(t);
        const ws = Hyprland.focusedWorkspace?.id;
        if (!h || ws === undefined) return t.activate();
        const a = "address:0x" + h.address.replace(/^0x/, "");
        Quickshell.execDetached(["hyprctl", "--batch",
            `dispatch hl.dsp.window.move({ workspace = ${ws}, follow = false, window = "${a}" }) ; dispatch hl.dsp.focus({ window = "${a}" })`]);
    }

    function launch(e) {
        if (!e) return;
        if (e.runInTerminal) Quickshell.execDetached([Config.terminal, "-e", ...e.command]);
        else e.execute();
    }

    // Only digits/operators ever reach Function(), so this can't run arbitrary code
    function calc(text) {
        const t = text.trim().replace(/×/g, "*").replace(/÷/g, "/").replace(/,/g, ".");
        if (!/^[0-9+\-*/().%^\s]+$/.test(t) || !/[0-9]/.test(t) || !/[+\-*/%^]/.test(t)) return null;
        try {
            const v = Function('"use strict"; return (' + t.replace(/\^/g, "**") + ')')();
            return typeof v === "number" && isFinite(v) ? +v.toPrecision(12) : null;
        } catch (e) {
            return null;
        }
    }
}

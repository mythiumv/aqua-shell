pragma Singleton
import QtQuick
import Quickshell
import qs.config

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

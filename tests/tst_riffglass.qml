import QtQuick
import QtTest

// Run: QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 /usr/lib/qt6/bin/qmltestrunner -input tests/tst_riffglass.qml
TestCase {
    name: "RiffGlass"

    function readPlugin() {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", Qt.resolvedUrl("../extras/riff-aqua-glass.js"), false);
        xhr.send();
        return xhr.responseText;
    }

    // ── a tiny DOM: enough tree bookkeeping to check where nodes end up ──
    function makeNode(doc, tag, id, cls) {
        const n = { tagName: tag, id: id || "", parentNode: null, children: [], attrs: {}, innerHTML: "", style: {} };
        const set = new Set(cls ? cls.split(" ") : []);
        n.classList = {
            add: c => set.add(c), remove: c => set.delete(c), contains: c => set.has(c),
            toggle: (c, on) => { if (on === undefined) on = !set.has(c); if (on) set.add(c); else set.delete(c); return on; }
        };
        n.detach = () => { if (n.parentNode) { const p = n.parentNode.children; p.splice(p.indexOf(n), 1); n.parentNode = null; } };
        n.insertBefore = (c, ref) => {
            c.detach();
            const i = ref ? n.children.indexOf(ref) : -1;
            if (i < 0) n.children.push(c); else n.children.splice(i, 0, c);
            c.parentNode = n;
            return c;
        };
        n.appendChild = c => n.insertBefore(c, null);
        n.remove = () => n.detach();
        n.setAttribute = (k, v) => { n.attrs[k] = String(v); };
        n.getAttribute = k => (k in n.attrs ? n.attrs[k] : null);
        n.hasAttribute = k => k in n.attrs;
        n.removeAttribute = k => { delete n.attrs[k]; };
        n.querySelector = sel => {
            const walk = x => { for (const c of x.children) { if (c.tagName === sel) return c; const r = walk(c); if (r) return r; } return null; };
            return walk(n);
        };
        Object.defineProperty(n, "nextSibling", { get: () => {
            if (!n.parentNode) return null;
            const p = n.parentNode.children;
            return p[p.indexOf(n) + 1] || null;
        } });
        return n;
    }

    function load(opts) {
        opts = opts || {};
        const h = { observers: [] };
        const all = () => {
            const out = [];
            const walk = n => { out.push(n); n.children.forEach(walk); };
            walk(h.root);
            return out;
        };
        const doc = {
            getElementById: id => all().find(n => n.id === id) || null,
            querySelector: sel => sel === ".audio-btn-anchor" ? (all().find(n => n.classList.contains("audio-btn-anchor")) || null) : null,
            createElementNS: (ns, tag) => makeNode(doc, tag),
            createElement: tag => makeNode(doc, tag)
        };
        h.root = makeNode(doc, "html");
        h.body = makeNode(doc, "body", "", opts.mini ? "mini" : opts.rail ? "" : "sidebar-expanded");
        h.root.appendChild(h.body);
        doc.documentElement = h.root;
        doc.body = h.body;

        if (!opts.noBar) {
            h.bar = makeNode(doc, "div", "sb-bottom-icon-bar");
            h.sbSettings = makeNode(doc, "button", "btn-sb-settings");
            h.presets = makeNode(doc, "button", "btn-sb-presets");
            h.newPl = makeNode(doc, "button", "btn-sb-new-playlist");
            [h.sbSettings, h.presets, h.newPl].forEach(b => h.bar.appendChild(b));
            h.body.appendChild(h.bar);
        } else {
            h.presets = makeNode(doc, "button", "btn-sb-presets");
            h.body.appendChild(h.presets);
        }
        h.anchor = makeNode(doc, "div", "", "audio-btn-anchor");
        h.callout = makeNode(doc, "div", "audio-editor-callout");
        h.audio = makeNode(doc, "button", "btn-open-settings");
        h.anchor.appendChild(h.callout);
        h.anchor.appendChild(h.audio);
        h.lan = makeNode(doc, "button", "btn-lan-sync");
        h.shuffle = makeNode(doc, "button", "btn-shuffle");
        // like a browser: markup read back is re-serialized (<path …/> comes back as <path …></path>)
        const serializing = svg => {
            let html = "";
            Object.defineProperty(svg, "innerHTML", {
                get: () => html,
                set: v => { html = String(v).replace(/<(path|circle|rect)([^<>]*?)\s*\/>/g, "<$1$2></$1>"); svg.writes = (svg.writes || 0) + 1; }
            });
        };
        h.shuffleSvg = makeNode(doc, "svg");
        serializing(h.shuffleSvg);
        h.shuffleSvg.attrs = { viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": "2" };
        h.shuffleSvg.innerHTML = "<path d='riff-shuffle'/>";
        h.shuffle.appendChild(h.shuffleSvg);
        h.fav = makeNode(doc, "button", "btn-toggle-fav");
        h.favSvg = makeNode(doc, "svg");
        serializing(h.favSvg);
        h.favSvg.attrs = { viewBox: "0 0 24 24", fill: "currentColor" };
        h.favSvg.innerHTML = "<path d='riff-heart'/>";
        h.fav.appendChild(h.favSvg);
        h.body.appendChild(h.shuffle);
        h.body.appendChild(h.fav);
        h.group = makeNode(doc, "div", "", "playbar-group-audio");
        h.group.appendChild(h.anchor);
        h.group.appendChild(h.lan);
        h.body.appendChild(h.group);

        function FakeObserver(cb) { this.cb = cb; this.active = false; this.targets = []; h.observers.push(this); }
        FakeObserver.prototype.observe = function (t) { this.active = true; this.targets.push(t); };
        FakeObserver.prototype.disconnect = function () { this.active = false; };
        h.doc = doc;
        h.FakeObserver = FakeObserver;
        h.code = readPlugin();
        h.start = () => {
            const fn = new Function("Riff", "plugin", "window", "document", "MutationObserver", h.code);
            h.api = fn({}, { file: "aqua-glass.js" }, {}, doc, FakeObserver);
            return h.api;
        };
        // Riff redraws a button's icon: fire the observers watching that button
        h.redraw = (btn, svg, html) => {
            svg.innerHTML = html;
            svg.attrs = { viewBox: "0 0 24 24", fill: "none", stroke: "currentColor" };
            h.observers.filter(o => o.active && o.targets.indexOf(btn) >= 0).forEach(o => o.cb([{ type: "childList", target: svg }]));
        };
        h.notify = () => h.observers.filter(o => o.active).forEach(o => o.cb([{ type: "attributes", attributeName: "class" }]));
        h.lensCount = () => all().filter(n => n.id === "aqua-lens-defs").length;
        h.start();
        return h;
    }

    function test_swapsButtons() {
        const h = load();
        verify(h.audio.parentNode === h.bar, "audio in sidebar bar");
        verify(h.sbSettings.nextSibling === h.audio, "audio right after settings");
        verify(h.presets.parentNode === h.anchor, "presets in player anchor");
    }

    function test_addsClassAndLens() {
        const h = load();
        verify(h.root.classList.contains("aqua-glass"));
        verify(h.doc.getElementById("aqua-lens-defs") !== null);
        verify(h.doc.getElementById("aqua-lens-defs").innerHTML.indexOf('id="aqua-lens"') >= 0);
    }

    function test_stopRestores() {
        const h = load();
        h.api.stop();
        verify(h.audio.parentNode === h.anchor && h.callout.nextSibling === h.audio, "audio back in anchor after callout");
        verify(h.presets.parentNode === h.bar && h.sbSettings.nextSibling === h.presets && h.presets.nextSibling === h.newPl, "presets back in place");
        verify(!h.root.classList.contains("aqua-glass"));
        verify(!h.root.classList.contains("aqua-glass-audio-in-player"));
        compare(h.lensCount(), 0);
        verify(h.observers.every(o => !o.active), "observer disconnected");
    }

    function test_railSidebarKeepsAudioInPlayer() {
        const h = load({ rail: true });
        verify(h.audio.parentNode === h.anchor, "rail: audio stays in player");
        verify(h.presets.parentNode === h.anchor, "rail: presets still moves");
        verify(h.root.classList.contains("aqua-glass-audio-in-player"));
        h.body.classList.add("sidebar-expanded");
        h.notify();
        verify(h.audio.parentNode === h.bar && h.sbSettings.nextSibling === h.audio, "expanded: audio to sidebar");
        verify(!h.root.classList.contains("aqua-glass-audio-in-player"));
        h.body.classList.remove("sidebar-expanded");
        h.notify();
        verify(h.audio.parentNode === h.anchor, "rail again: back in player");
        verify(h.root.classList.contains("aqua-glass-audio-in-player"));
    }

    function test_miniPlayerKeepsAudioInPlayer() {
        const h = load({ mini: true });
        h.body.classList.add("sidebar-expanded");   // mini player wins even if Riff kept the class
        h.notify();
        verify(h.audio.parentNode === h.anchor, "mini player: audio in player");
        verify(h.root.classList.contains("aqua-glass-audio-in-player"));
        h.body.classList.remove("mini");
        h.notify();
        verify(h.audio.parentNode === h.bar, "back to full window: audio to sidebar");
    }

    function test_restartIsClean() {
        const h = load();
        h.api.stop();
        h.start();
        compare(h.lensCount(), 1);
        verify(h.audio.parentNode === h.bar && h.sbSettings.nextSibling === h.audio);
        verify(h.presets.parentNode === h.anchor);
        compare(h.bar.children.filter(n => n === h.audio).length, 1);
    }

    function test_missingTargetsSkipSwap() {
        const h = load({ noBar: true });
        verify(h.audio.parentNode === h.anchor, "audio unmoved");
        verify(h.presets.parentNode === h.body, "presets unmoved");
        verify(h.root.classList.contains("aqua-glass"));
        h.api.stop();
        verify(!h.root.classList.contains("aqua-glass"));
    }

    function test_iconsApplied() {
        const h = load();
        compare(h.shuffleSvg.getAttribute("viewBox"), "0 0 56 56");
        compare(h.shuffleSvg.getAttribute("fill"), "currentColor");
        compare(h.shuffleSvg.getAttribute("stroke"), "none");
        verify(!h.shuffleSvg.hasAttribute("stroke-width"));
        compare(h.shuffleSvg.getAttribute("data-aqua-icon"), "shuffle");
        verify(h.shuffleSvg.innerHTML.indexOf("<path") >= 0 && h.shuffleSvg.innerHTML.indexOf("riff-shuffle") < 0);
    }

    function test_activeStateHasFillGroup() {
        const h = load();
        verify(h.favSvg.innerHTML.indexOf('class="aq-o"') >= 0, "outline group");
        verify(h.favSvg.innerHTML.indexOf('class="aq-f"') >= 0, "filled group");
    }

    function test_iconsRestored() {
        const h = load();
        h.api.stop();
        compare(h.shuffleSvg.innerHTML, "<path d='riff-shuffle'></path>");
        compare(h.shuffleSvg.getAttribute("viewBox"), "0 0 24 24");
        compare(h.shuffleSvg.getAttribute("fill"), "none");
        compare(h.shuffleSvg.getAttribute("stroke-width"), "2");
        verify(!h.shuffleSvg.hasAttribute("data-aqua-icon"));
        compare(h.favSvg.innerHTML, "<path d='riff-heart'></path>");
        verify(!h.favSvg.hasAttribute("stroke"), "no attribute left behind that Riff never had");
    }

    function test_reappliesAfterRiffRedraw() {
        const h = load();
        const ours = h.shuffleSvg.innerHTML;
        h.redraw(h.shuffle, h.shuffleSvg, "<path d='riff-solar-again'/>");
        compare(h.shuffleSvg.innerHTML, ours);
        compare(h.shuffleSvg.getAttribute("viewBox"), "0 0 56 56");
        h.api.stop();
        compare(h.shuffleSvg.innerHTML, "<path d='riff-solar-again'></path>", "stop restores Riff's latest icon");
    }

    function test_ownRepaintIsNotARiffRedraw() {
        const h = load();
        const writes = h.shuffleSvg.writes;
        // the observer fires for our own paint too: it must not repaint, nor take our icon as Riff's
        h.observers.filter(o => o.active && o.targets.indexOf(h.shuffle) >= 0).forEach(o => o.cb([{ type: "childList" }]));
        compare(h.shuffleSvg.writes, writes, "no repaint");
        h.api.stop();
        compare(h.shuffleSvg.innerHTML, "<path d='riff-shuffle'></path>", "Riff's icon still the one restored");
    }

    function test_missingIconTargetSkipped() {
        const h = load();
        verify(h.doc.getElementById("btn-repeat") === null);
        h.api.stop();
        verify(true, "no throw with most icon targets absent");
    }
}

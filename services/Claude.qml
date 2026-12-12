pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "claudestream.js" as C

// Claude Code in Aqua: one headless `claude -p` process in stream-json mode (spec:
// docs/specs/2026-12-10-phase6a-claude-panel-design.md). The process keeps running while the panel
// is collapsed; permission requests wait for the user, however long that takes.
Singleton {
    // Markdown -> HTML with readable links. One hidden converter: Qt has no link colour for Markdown.
    // Input must already be C.safeMarkdown'd; the output is Qt's own HTML, so it's safe as RichText.
    TextEdit { id: mdConv; visible: false }
    function mdHtml(md) {
        mdConv.textFormat = TextEdit.MarkdownText;
        mdConv.text = md;
        mdConv.textFormat = TextEdit.RichText;   // re-exports the parsed document as HTML
        return C.linkColor(mdConv.text, String(Qt.lighter(Theme.accent, 1.35)));
    }
    id: root

    property var state: C.initial()
    property var sessions: []
    property string cwd: Quickshell.env("HOME")
    property string draft: ""
    readonly property bool running: proc.running
    property bool unseen: false   // a turn finished while the panel was collapsed
    readonly property bool attention: state.pending.length > 0 || unseen

    // the chat as ListModel rows {mid, json}, edited in place so the view keeps its scroll and cards
    readonly property alias rows: rowModel
    ListModel { id: rowModel }
    onStateChanged: {
        const cur = [];
        for (let k = 0; k < rowModel.count; k++) cur.push({ mid: rowModel.get(k).mid, json: rowModel.get(k).json });
        for (const o of C.listOps(cur, state.messages)) {
            if (o.op === "reset") {
                rowModel.clear();
                for (const m of state.messages) rowModel.append({ mid: m.id, json: JSON.stringify(m) });
                return;
            }
            if (o.op === "append") rowModel.append(o.row);
            else rowModel.set(o.index, o.row);
        }
    }

    property string _startMode: "default"
    property bool _quiet: false      // we ended the process on purpose: no error row
    property bool _started: false
    property bool _draining: false   // old process still shutting down: ignore its output
    property bool _launching: false  // start requested, onStarted not seen yet
    property var _queue: []

    function _uuid() {
        return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, c => {
            const r = Math.random() * 16 | 0;
            return (c === "x" ? r : (r & 3 | 8)).toString(16);
        });
    }

    function _put(line) {
        if (proc.running && _started) proc.write(line + "\n");
        else _queue = _queue.concat([line]);
    }

    function _ensure() {
        if (proc.running && !_draining) return;
        const cmd = ["claude", "-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                     "--include-partial-messages", "--permission-prompt-tool", "stdio", "--permission-mode", _startMode];
        if (state.sessionId) cmd.push("--resume", state.sessionId);
        if (Config.o.claudeModel) cmd.push("--model", Config.o.claudeModel);
        proc.command = cmd;
        proc.workingDirectory = cwd;
        _launching = true;
        // if the old process is still exiting, Quickshell starts this one once it's gone
        proc.running = true;
    }

    function _end() {
        _launching = false;
        if (!proc.running) return;
        _quiet = true;
        _draining = true;
        _started = false;
        proc.running = false;
    }

    function _fail(text) {
        const m = { id: "e" + Date.now(), role: "error", blocks: [{ kind: "text", text: text, name: "", toolId: "", input: null, result: "", isError: true, final: true }] };
        state = Object.assign({}, state, { messages: state.messages.concat([m]), busy: false, turns: 0, pending: [] });
        _queue = [];
    }

    function send(text) {
        if (!text.trim()) return;
        state = C.addUser(state, text);
        _ensure();
        _put(C.userLine(text));
    }

    function stop() { if (state.busy && proc.running) _put(C.controlLine(_uuid(), "interrupt", {})) }

    function newChat() {
        _end();
        state = C.initial();
        cwd = Quickshell.env("HOME");
        _startMode = "default";
        draft = "";
    }

    function resume(id, dir) {
        _end();
        state = Object.assign(C.initial(), { sessionId: id });
        cwd = dir || Quickshell.env("HOME");
        _startMode = "default";
        history.running = false;   // an earlier resume's load: Quickshell starts the new one once it's gone
        history.sid = id;
        history.command = ["python3", Quickshell.shellPath("services/claude-sessions.py"), "show", id];
        history.running = true;
    }

    function allow(requestId, input, suggestion) {
        _put(C.allowLine(requestId, input, suggestion || null));
        state = C.answered(state, requestId);
        // "Allow all edits this session" really switches the mode: show it on the picker
        if (suggestion?.type === "setMode") { _startMode = suggestion.mode; state = Object.assign({}, state, { mode: suggestion.mode }); }
    }

    function deny(requestId, message) {
        _put(C.denyLine(requestId, message || "The user denied this."));
        state = C.answered(state, requestId);
    }

    function answerQuestion(requestId, answers) {
        const p = state.pending.find(r => r.requestId === requestId);
        if (p) allow(requestId, Object.assign({}, p.input, { answers: answers }), null);
    }

    function setMode(mode) {
        _startMode = mode;
        state = Object.assign({}, state, { mode: mode });
        if (proc.running) _put(C.controlLine(_uuid(), "set_permission_mode", { mode: mode }));
    }

    function setModel(model) {
        Config.o.claudeModel = model;
        if (model) state = Object.assign({}, state, { model: model });
        if (proc.running) _put(C.controlLine(_uuid(), "set_model", { model: model || "default" }));
    }

    function refreshSessions() { lister.running = true }

    function debug() {
        return JSON.stringify({ running: running, busy: state.busy, sessionId: state.sessionId, mode: state.mode, model: state.model,
                                pending: state.pending.map(p => p.toolName), messages: state.messages.length, error: state.error, unseen: unseen });
    }

    // one waiting notify-send each, so an older notification stays clickable; capped so unread ones don't pile up
    property var _notifiers: []
    function _notify(body) {
        const n = notifierComp.createObject(root, { command: ["notify-send", "-a", "Claude", "-A", "default=Open", "--wait", "Claude", body] });
        _notifiers = _notifiers.concat([n]);
        while (_notifiers.length > 5) { _notifiers[0].running = false; _notifiers = _notifiers.slice(1); }
    }

    function _feed(line) {
        if (_draining) return;   // leftovers from the chat we just left
        const ev = C.parseLine(line);
        if (!ev) return;
        if (ev.type === "control_response" && ev.response?.subtype === "error") console.warn("claude: control request failed:", ev.response.error);
        const before = state;
        state = C.reduce(state, ev);
        if (before.busy && !state.busy) refreshSessions();   // new sessions get their title after a turn
        if (Ui.claudeOpen) return;
        if (state.pending.length > before.pending.length) _notify("Needs your answer: " + state.pending[state.pending.length - 1].toolName);
        else if (before.busy && !state.busy) { unseen = true; _notify("Finished"); }
    }

    Connections {
        target: Ui
        function onClaudeOpenChanged() {
            if (!Ui.claudeOpen) return;
            root.unseen = false;
            root.refreshSessions();
        }
    }

    Process {
        id: proc
        stdinEnabled: true
        stdout: SplitParser { onRead: data => root._feed(data) }
        stderr: SplitParser { onRead: data => console.warn("claude:", data) }
        onStarted: {
            root._started = true;
            root._draining = false;
            root._launching = false;
            root._quiet = false;
            const q = root._queue;
            root._queue = [];
            for (const l of q) proc.write(l + "\n");
        }
        onExited: (code, status) => {
            root._started = false;
            if (root._launching) return;   // a new chat's process starts right after this one
            if (root._quiet) { root._quiet = false; root._draining = false; return; }   // newChat/resume already reset state
            root._queue = [];
            if (root.state.busy || root.state.pending.length)
                root._fail("Claude stopped unexpectedly (exit " + code + ")"
                    + (root.state.sessionId ? "" : ". It hadn't saved this chat yet, so your next message starts a new one."));
        }
        // a start that fails (missing folder, missing binary) never emits exited
        onRunningChanged: Qt.callLater(() => {
            if (!proc.running && root._launching && !root._started) {
                root._launching = false;
                root._fail("Couldn't start claude in " + root.cwd);
            }
        })
    }

    // idle and collapsed for 10 minutes: free the process; the next send resumes the session
    Timer {
        interval: 10 * 60 * 1000
        running: proc.running && !Ui.claudeOpen && !root.state.busy && root.state.pending.length === 0
        onTriggered: root._end()
    }

    Process {
        id: lister
        command: ["python3", Quickshell.shellPath("services/claude-sessions.py"), "list"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.sessions = JSON.parse(text); } catch (e) {} }
        }
    }

    Process {
        id: history
        property string sid: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (history.sid !== root.state.sessionId) return;   // left that chat while it loaded
                // a message sent before the history arrived stays, after it
                try { root.state = Object.assign({}, root.state, { messages: JSON.parse(text).concat(root.state.messages) }); } catch (e) {}
            }
        }
    }

    Component {
        id: notifierComp
        Process {
            id: n
            running: true
            stdout: StdioCollector { onStreamFinished: if (text.trim() === "default") Ui.claudeOpen = true }
            onExited: { root._notifiers = root._notifiers.filter(x => x !== n); n.destroy(); }
        }
    }
}

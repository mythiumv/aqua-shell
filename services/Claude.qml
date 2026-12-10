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
    id: root

    property var state: C.initial()
    property var sessions: []
    property string cwd: Quickshell.env("HOME")
    property string draft: ""
    readonly property bool running: proc.running
    property bool unseen: false   // a turn finished while the panel was collapsed
    readonly property bool attention: state.pending.length > 0 || unseen

    property string _startMode: "default"
    property bool _quiet: false   // we ended the process on purpose: no error row
    property bool _started: false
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
        if (proc.running) return;
        const cmd = ["claude", "-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                     "--include-partial-messages", "--permission-prompt-tool", "stdio", "--permission-mode", _startMode];
        if (state.sessionId) cmd.push("--resume", state.sessionId);
        if (Config.o.claudeModel) cmd.push("--model", Config.o.claudeModel);
        proc.command = cmd;
        proc.workingDirectory = cwd;
        _quiet = false;
        proc.running = true;
    }

    function _end() {
        if (!proc.running) return;
        _quiet = true;
        proc.running = false;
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
        history.command = ["python3", Quickshell.shellPath("services/claude-sessions.py"), "show", id];
        history.running = true;
    }

    function allow(requestId, input, suggestion) {
        _put(C.allowLine(requestId, input, suggestion || null));
        state = C.answered(state, requestId);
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

    function _notify(body) {
        notifier.running = false;
        notifier.command = ["notify-send", "-a", "Claude", "-A", "default=Open", "--wait", "Claude", body];
        notifier.running = true;
    }

    function _feed(line) {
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
            const q = root._queue;
            root._queue = [];
            for (const l of q) proc.write(l + "\n");
        }
        onExited: (code, status) => {
            root._started = false;
            root._queue = [];
            if (!root._quiet && (root.state.busy || root.state.pending.length)) {
                const m = { id: "e" + Date.now(), role: "error", blocks: [{ kind: "text", text: "Claude stopped unexpectedly (exit " + code + ")", name: "", toolId: "", input: null, result: "", isError: true, final: true }] };
                root.state = Object.assign({}, root.state, { messages: root.state.messages.concat([m]), busy: false, pending: [] });
            } else if (root._quiet) {
                root.state = Object.assign({}, root.state, { busy: false, pending: [] });
            }
        }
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
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.state = Object.assign({}, root.state, { messages: JSON.parse(text) }); } catch (e) {}
            }
        }
    }

    Process {
        id: notifier
        stdout: StdioCollector { onStreamFinished: if (text.trim() === "default") Ui.claudeOpen = true }
    }
}

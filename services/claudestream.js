.pragma library

// Claude Code headless stream-json → chat state. Pure: every function returns new objects,
// because QML bindings only notice new references.
//
// Message = { id, role: "user"|"assistant"|"error", blocks: [Block] }
// Block   = { kind: "text"|"thinking"|"tool", text, name, toolId, input, result, isError, final }
// Pending = { requestId, toolName, input, description, suggestions, toolUseId }

function initial() {
    return { sessionId: "", model: "", mode: "default", busy: false, messages: [], pending: [], error: "" };
}

function parseLine(line) {
    try { return JSON.parse(line); } catch (e) { return null; }
}

function block(kind, extra) {
    return Object.assign({ kind: kind, text: "", name: "", toolId: "", input: null, result: "", isError: false, final: false }, extra);
}

function fromContent(c, final) {
    if (c.type === "text") return block("text", { text: c.text || "", final: final });
    if (c.type === "thinking") return block("thinking", { text: c.thinking || "", final: final });
    if (c.type === "tool_use") return block("tool", { name: c.name, toolId: c.id, input: c.input || {}, final: final });
    return null;
}

// replace message `id` (creating an assistant message if missing) with fn(copy)
function withMessage(state, id, fn) {
    const msgs = state.messages.slice();
    let i = msgs.findIndex(m => m.id === id);
    if (i < 0) { msgs.push({ id: id, role: "assistant", blocks: [] }); i = msgs.length - 1; }
    const m = { id: msgs[i].id, role: msgs[i].role, blocks: msgs[i].blocks.slice() };
    fn(m);
    msgs[i] = m;
    return Object.assign({}, state, { messages: msgs });
}

function resultText(content) {
    if (typeof content === "string") return content;
    if (Array.isArray(content)) return content.filter(c => c.type === "text").map(c => c.text).join("\n");
    return "";
}

function reduce(state, ev) {
    if (!ev || typeof ev !== "object") return state;

    if (ev.type === "system" && ev.subtype === "init")
        return Object.assign({}, state, { sessionId: ev.session_id || state.sessionId, model: ev.model || state.model, mode: ev.permissionMode || state.mode });

    if (ev.type === "stream_event") {
        const e = ev.event || {};
        if (e.type === "message_start")
            return withMessage(Object.assign({}, state, { _cur: e.message.id, _map: {} }), e.message.id, () => {});
        if (!state._cur) return state;
        if (e.type === "content_block_start") {
            const b = fromContent(e.content_block || {}, false);
            if (!b) return state;
            let pos = -1;
            const s = withMessage(state, state._cur, m => { m.blocks.push(b); pos = m.blocks.length - 1; });
            s._map = Object.assign({}, state._map); s._map[e.index] = pos;
            return s;
        }
        if (e.type === "content_block_delta") {
            const pos = state._map[e.index];
            const d = e.delta || {};
            const add = d.type === "text_delta" ? d.text : d.type === "thinking_delta" ? d.thinking : null;
            if (pos === undefined || !add) return state;
            return withMessage(state, state._cur, m => { m.blocks[pos] = Object.assign({}, m.blocks[pos], { text: m.blocks[pos].text + add }); });
        }
        return state;
    }

    if (ev.type === "assistant" && ev.message) {
        // one event per finished block, all under the same message id: finalize the live partial or append
        return withMessage(state, ev.message.id, m => {
            for (const c of ev.message.content || []) {
                const b = fromContent(c, true);
                if (!b) continue;
                const i = b.kind === "tool"
                    ? m.blocks.findIndex(x => x.kind === "tool" && x.toolId === b.toolId)
                    : m.blocks.findIndex(x => x.kind === b.kind && !x.final);
                if (i < 0) m.blocks.push(b);
                else m.blocks[i] = Object.assign({}, m.blocks[i], b, { result: m.blocks[i].result, isError: m.blocks[i].isError });
            }
        });
    }

    if (ev.type === "user" && ev.message && Array.isArray(ev.message.content)) {
        let s = state;
        for (const c of ev.message.content) {
            if (c.type !== "tool_result") continue;
            const owner = s.messages.slice().reverse().find(m => m.blocks.some(b => b.toolId === c.tool_use_id));
            if (!owner) continue;
            s = withMessage(s, owner.id, m => {
                const i = m.blocks.findIndex(b => b.toolId === c.tool_use_id);
                m.blocks[i] = Object.assign({}, m.blocks[i], { result: resultText(c.content), isError: !!c.is_error });
            });
        }
        return s;
    }

    if (ev.type === "control_request" && ev.request && ev.request.subtype === "can_use_tool") {
        const r = ev.request;
        return Object.assign({}, state, { pending: state.pending.concat([{
            requestId: ev.request_id, toolName: r.tool_name, input: r.input || {}, description: r.description || "",
            suggestions: r.permission_suggestions || [], toolUseId: r.tool_use_id || ""
        }]) });
    }

    if (ev.type === "result") {
        const failed = ev.subtype && ev.subtype !== "success" && ev.subtype !== "error_during_execution";
        return Object.assign({}, state, { busy: false, _cur: "", error: failed ? (ev.result || ev.subtype) : "" });
    }

    return state;
}

function addUser(state, text) {
    const msg = { id: "u" + state.messages.length + "-" + Date.now(), role: "user", blocks: [block("text", { text: text, final: true })] };
    return Object.assign({}, state, { messages: state.messages.concat([msg]), busy: true, error: "" });
}

function answered(state, requestId) {
    return Object.assign({}, state, { pending: state.pending.filter(p => p.requestId !== requestId) });
}

function userLine(text) {
    return JSON.stringify({ type: "user", message: { role: "user", content: text } });
}

function respond(requestId, response) {
    return JSON.stringify({ type: "control_response", response: { subtype: "success", request_id: requestId, response: response } });
}

function allowLine(requestId, input, suggestion) {
    const r = { behavior: "allow", updatedInput: input };
    if (suggestion) r.updatedPermissions = [suggestion];
    return respond(requestId, r);
}

function denyLine(requestId, message) {
    return respond(requestId, { behavior: "deny", message: message });
}

function controlLine(requestId, subtype, fields) {
    return JSON.stringify({ type: "control_request", request_id: requestId, request: Object.assign({ subtype: subtype }, fields) });
}

// Markdown only, nothing fetched (verified: Qt fetches Markdown images, not raw HTML <img> in Markdown).
// Outside code, every "<" gets an unescaped-backslash in front (so no HTML
// tag forms, even after an input backslash) and every "![" loses its image meaning. Code spans and fenced
// blocks stay verbatim: Markdown parses neither HTML nor images there, and escapes would show literally.
function safeProse(p) {
    let out = "", i = 0;
    while (i < p.length) {
        const ch = p[i];
        if (ch === "\\") {
            let n = 0;
            while (p[i + n] === "\\") n++;
            out += p.substr(i, n);
            i += n;
            if (p[i] === "<") { out += (n % 2 === 0 ? "\\<" : "<"); i++; }
            else if (p[i] === "`" && n % 2 === 1) { out += "`"; i++; }   // escaped backtick opens no code span
            continue;
        }
        if (ch === "`") {
            let m = 0;
            while (p[i + m] === "`") m++;
            const ticks = "`".repeat(m);
            let j = i + m;
            for (;;) {
                j = p.indexOf(ticks, j);
                if (j < 0 || (p[j - 1] !== "`" && p[j + m] !== "`")) break;
                while (p[j] === "`") j++;
            }
            if (j < 0) { out += ticks; i += m; }
            else { out += p.slice(i, j + m); i = j + m; }
            continue;
        }
        if (ch === "<") { out += "\\<"; i++; continue; }
        if (ch === "!" && p[i + 1] === "[") { out += "!\\["; i += 2; continue; }
        out += ch;
        i++;
    }
    return out;
}

function safeMarkdown(text) {
    const lines = String(text).split("\n");
    const out = [];
    let prose = [], fence = null;
    const flush = () => { if (prose.length) out.push(safeProse(prose.join("\n"))); prose = []; };
    for (const line of lines) {
        if (fence) {
            out.push(line);
            const c = line.match(/^ {0,3}(`{3,}|~{3,})\s*$/);
            if (c && c[1][0] === fence[0] && c[1].length >= fence.length) fence = null;
            continue;
        }
        const o = line.match(/^ {0,3}(`{3,}|~{3,})/);
        if (o) { flush(); fence = o[1]; out.push(line); continue; }   // an unclosed fence runs to the end, as in CommonMark
        prose.push(line);
    }
    flush();
    // Images are the only thing Qt fetches, and every Markdown image needs a literal "![". Escaping it
    // everywhere (code too) holds whatever our code/prose split gets wrong; cost: a rare "!\[" in code.
    return out.join("\n").replace(/!\[/g, "!\\[");
}

function toolSummary(name, input) {
    const i = input || {};
    if (name === "Bash") return i.command || name;
    // full path: a basename would hide where a write really goes
    if (["Read", "Write", "Edit", "NotebookEdit"].includes(name) && i.file_path) return i.file_path;
    if (["Grep", "Glob"].includes(name) && i.pattern) return i.pattern;
    if (name === "WebFetch" && i.url) return i.url;
    if (name === "WebSearch" && i.query) return i.query;
    return name;
}

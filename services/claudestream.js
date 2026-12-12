.pragma library

// Claude Code headless stream-json → chat state. Pure: every function returns new objects,
// because QML bindings only notice new references.
//
// Message = { id, role: "user"|"assistant"|"error", blocks: [Block] }
// Block   = { kind: "text"|"thinking"|"tool", text, name, toolId, input, result, isError, final }
// Pending = { requestId, toolName, input, description, suggestions, toolUseId }

function initial() {
    return { sessionId: "", model: "", mode: "default", busy: false, turns: 0, messages: [], pending: [], error: "" };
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
        // one result per user turn; a queued message keeps us busy. An interrupt drops the queue.
        const interrupted = ev.subtype === "error_during_execution";
        const turns = interrupted ? 0 : Math.max(0, (state.turns || 0) - 1);
        const failed = ev.is_error || (ev.subtype && ev.subtype !== "success" && !interrupted);
        return Object.assign({}, state, { busy: turns > 0, turns: turns, _cur: "", error: failed ? (ev.result || ev.subtype) : "" });
    }

    return state;
}

function addUser(state, text) {
    const msg = { id: "u" + state.messages.length + "-" + Date.now(), role: "user", blocks: [block("text", { text: text, final: true })] };
    return Object.assign({}, state, { messages: state.messages.concat([msg]), busy: true, turns: (state.turns || 0) + 1, error: "" });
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
            // a code span never crosses a blank line (paragraph end)
            const blank = p.slice(i).search(/\n[ \t]*\n/);
            const limit = blank < 0 ? p.length : i + blank;
            let j = i + m;
            for (;;) {
                j = p.indexOf(ticks, j);
                if (j < 0 || j >= limit) { j = -1; break; }
                if (p[j - 1] !== "`" && p[j + m] !== "`") break;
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

// Qt-generated HTML from Markdown: give links our colour (Qt hardcodes the app palette's dark blue) and
// drop the converter's body font so the view's own font applies. Colour must be "#rrggbb".
function linkColor(html, color) {
    if (!/^#[0-9a-fA-F]{6}$/.test(color)) return html;
    return html.replace(/<body style="[^"]*">/, "<body>")
        .replace(/(<a [^>]*><span style="[^"]*?color:)#[0-9a-fA-F]{6}/g, "$1" + color)
        // inline code: Qt doesn't resolve the generic 'monospace' in rich text
        .replace(/font-family:'monospace';/g, "font-family:'Adwaita Mono','Noto Sans Mono','monospace';");
}

// links Tide opens when clicked: web and mail only, never local files or app schemes
function openableLink(url) { return /^(https?:\/\/|mailto:)/i.test(String(url)) }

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

// What "Always allow" would really do, in words; "" when we can't say exactly (the card then hides
// the button, so the user can never approve something the label doesn't describe)
function suggestionLabel(sug) {
    if (!sug) return "";
    if (sug.type === "setMode" && sug.destination === "session")
        return { acceptEdits: "Allow all edits this session", plan: "Switch to plan mode", default: "Switch to ask mode" }[sug.mode] || "";
    const where = { projectSettings: " in this project", localSettings: " in this project (local)", userSettings: " everywhere", session: " this session" }[sug.destination];
    if (sug.type === "addRules" && sug.behavior === "allow" && where && Array.isArray(sug.rules) && sug.rules.length
            && sug.rules.every(r => r && typeof r.toolName === "string"))
        return "Always allow " + sug.rules.map(r => r.toolName + (r.ruleContent ? "(" + r.ruleContent + ")" : "")).join(", ") + where;
    return "";
}

// What a permission request will actually do, capped at 30 lines (plain text)
function inputPreview(name, input) {
    const i = input || {};
    let t;
    if (name === "Edit" && "old_string" in i)
        t = String(i.old_string).split("\n").map(l => "- " + l).concat(String(i.new_string).split("\n").map(l => "+ " + l)).join("\n");
    else if (name === "Write" && "content" in i) t = String(i.content);
    else if (name === "Bash" && i.command) t = i.command;
    else t = JSON.stringify(i, null, 2);
    const lines = t.split("\n");
    return lines.length > 30 ? lines.slice(0, 30).join("\n") + "\n… " + (lines.length - 30) + " more lines" : t;
}

// ListModel edits that turn rows [{mid, json}] into msgs, keeping unchanged rows (and their scroll
// position and expanded cards) intact. Anything but appends/in-place changes resets.
function listOps(rows, msgs) {
    if (msgs.length < rows.length || rows.some((r, k) => r.mid !== msgs[k].id)) return [{ op: "reset" }];
    const ops = [];
    for (let k = 0; k < msgs.length; k++) {
        const row = { mid: msgs[k].id, json: JSON.stringify(msgs[k]) };
        if (k >= rows.length) ops.push({ op: "append", index: k, row: row });
        else if (rows[k].json !== row.json) ops.push({ op: "set", index: k, row: row });
    }
    return ops;
}

// Splits Markdown at blank lines into paragraphs, so the view can space them out (Qt's Markdown
// view puts no gap between paragraphs). Never splits inside a fence, indented code or a loose list.
function paragraphs(md) {
    const out = [];
    let cur = [], blanks = [], fence = null;
    for (const line of String(md).split("\n")) {
        const f = /^ {0,3}(`{3,}|~{3,})/.exec(line);
        if (fence) {
            cur.push(line);
            if (f && f[1][0] === fence[0] && f[1].length >= fence.length && !line.slice(f[0].length).trim()) fence = null;
            continue;
        }
        if (!line.trim()) { if (cur.length) blanks.push(line); continue; }
        const continues = /^\s/.test(line) || /^([-*+]|\d+[.)])\s/.test(line);
        if (blanks.length && !continues) { out.push(cur.join("\n")); cur = []; }
        else cur = cur.concat(blanks);
        blanks = [];
        cur.push(line);
        if (f) fence = f[1];
    }
    if (cur.length) out.push(cur.join("\n"));
    return out;
}

// Smooth writing: how much of `text` to show next frame, given `shown` characters now. A few per
// frame, faster when far behind (catches up in ~10 frames), never splitting a surrogate pair.
function revealStep(text, shown) {
    const total = text.length;
    if (shown >= total) return total;
    let next = Math.min(total, shown + Math.max(2, Math.ceil((total - shown) / 10)));
    const c = text.charCodeAt(next - 1);
    if (c >= 0xD800 && c <= 0xDBFF && next < total) next++;
    return next;
}

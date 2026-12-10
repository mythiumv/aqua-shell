# Phase 6a: Claude Panel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A frosted, full-height Claude Code panel in Aqua (floating by default, pop-out to a real window) that drives the real `claude` binary, with a saved-sessions sidebar, streaming chat, permission/question/plan cards and background running.

**Architecture:** `services/Claude.qml` runs one `claude -p` process in stream-json mode and keeps chat state; all parsing/reduction is pure JS in `services/claudestream.js` (tested against a recorded stream). Session listing/history comes from `services/claude-sessions.py`. UI lives in `modules/claude/`; one `ClaudeView.qml` is hosted by either the floating `ClaudePanel.qml` (PanelWindow) or the popped-out `ClaudeWindow.qml` (FloatingWindow).

**Tech Stack:** Quickshell (QML, Qt 6.12), Claude Code 2.1.341 headless stream-json, Python 3 (stdlib only).

**Spec:** `docs/specs/2026-12-10-phase6a-claude-panel-design.md`

## Global Constraints

- Command: `claude -p --input-format stream-json --output-format stream-json --verbose --include-partial-messages --permission-prompt-tool stdio [--resume <id>] [--model <m>] [--permission-mode <mode>]`, working directory = session cwd (new chats: `$HOME`).
- Wire formats (all verified 2026-12-10, fixture `tests/fixtures/claude-stream.jsonl`):
  - user turn: `{"type":"user","message":{"role":"user","content":"…"}}`
  - permission request in: `{"type":"control_request","request_id","request":{"subtype":"can_use_tool","tool_name","input","description","permission_suggestions","tool_use_id"}}`
  - answer: `{"type":"control_response","response":{"subtype":"success","request_id","response":{"behavior":"allow","updatedInput":…[,"updatedPermissions":[suggestion]]}}}` or `{"behavior":"deny","message":"…"}`
  - AskUserQuestion answer: allow with `updatedInput = {...input, answers: {"<question text>": "<label or free text>"}}`
  - host control out: `{"type":"control_request","request_id":<uuid>,"request":{"subtype":"interrupt" | "set_permission_mode","mode" | "set_model","model"}}`; reply arrives as `control_response`.
  - interrupt ends the turn with `result` subtype `error_during_execution`; the process stays usable.
- Never auto-answer a `can_use_tool` request; it waits for the user however long it takes.
- Markdown only, never HTML: strip `<…>` tags and turn `![alt](url)` into `alt` before display (no remote loads).
- New chats always start with permission mode `default`; `Config.o.claudeModel` (default `""` = CLI default) is remembered.
- The panel window is unmapped (`visible: false`) when collapsed.
- Tests: `QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests` and `python3 -m unittest discover -s tests` stay green.
- Restart Aqua: SIGKILL every PID from `qs list --all`, then `setsid qs -c aqua`. Never `pkill -f` / `pgrep -f | kill`.
- UI input can be driven with `wtype` (keyboard only, no clicks); test windows: identify by title.

## Review Focus

1. `claude` exits mid-turn (crash, logged out, binary updated): an error row appears, `busy` clears, and the next send restarts the process with `--resume`.
2. Permission request arrives while collapsed: logo pulses + notification, request stays pending until answered (never auto-allowed or auto-denied).
3. Resuming a huge session: `show` returns only the last 200 messages, panel stays responsive.
4. Model output containing `<img src=…>` or `![x](http://…)`: shown as text, no network load.
5. Typing a message while Claude is busy: it is sent (Claude Code queues it) and shows immediately as a user bubble.

---

### Task 1: Stream reducer

**Files:**
- Create: `services/claudestream.js`
- Test: `tests/tst_claudestream.qml` (reads `tests/fixtures/claude-stream.jsonl` via XHR like `tst_riffplugin.qml`)

**Interfaces:**
- Produces (all pure, `.pragma library`):
  - `initial() -> State` = `{ sessionId: "", model: "", mode: "default", busy: false, messages: [], pending: [], error: "" }`
  - `parseLine(line: string) -> object | null` (null on bad JSON)
  - `reduce(state: State, ev: object) -> State` — returns a new object (QML bindings need new references). Handles `system/init` (sessionId, model, permissionMode), `stream_event` text/thinking deltas into a live assistant message, `assistant` (merge blocks by `message.id`, replacing the live partial), `user` with `tool_result` (attach to the tool block by `tool_use_id`), `control_request/can_use_tool` (push to `pending`), `result` (busy=false; subtype ≠ success and ≠ `error_during_execution` → `error` = result text). Unknown types return `state` unchanged.
  - `addUser(state, text) -> State` (appends user message, busy=true)
  - `answered(state, requestId) -> State` (drops from pending)
  - `Message` = `{ id: string, role: "user"|"assistant"|"error", blocks: [Block] }`; `Block` = `{ kind: "text"|"thinking"|"tool", text, name, toolId, input, result, isError }`
  - `PendingRequest` = `{ requestId, toolName, input, description, suggestions, toolUseId }`
  - `userLine(text) -> string`, `allowLine(requestId, input, suggestion|null) -> string`, `denyLine(requestId, message) -> string`, `controlLine(requestId, subtype, fields) -> string`
  - `safeMarkdown(text) -> string` (strip tags, images → alt)
  - `toolSummary(name, input) -> string` (Bash → command, Read/Write/Edit → file path basename, Grep/Glob → pattern, else name)

- [ ] **Step 1: Failing tests** (`replay(n)` = reduce the first n fixture lines from `initial()`):

```qml
function test_init() { const s = replay(1); compare(s.sessionId, "e74e5fc4-d716-444c-809e-d8f4f4cda009"); verify(s.model !== "") }
function test_pendingAsk() { const s = replayUntil("control_request"); compare(s.pending.length, 1); compare(s.pending[0].toolName, "AskUserQuestion") }
function test_finalText() { const s = replayAll(); const a = s.messages.filter(m => m.role === "assistant"); verify(a.some(m => m.blocks.some(b => b.kind === "text" && b.text.startsWith("You picked mango")))) }
function test_toolResult() { const s = replayAll(); const w = allBlocks(s).find(b => b.name === "Write"); verify(w.result.startsWith("File created successfully")) }
function test_partialStreams() { const s = replayUntilFirstDeltaCount(10); const last = s.messages[s.messages.length - 1]; compare(last.role, "assistant"); verify(last.blocks.length > 0) }
function test_noDuplicateAssistant() { const s = replayAll(); const ids = s.messages.map(m => m.id); compare(new Set(ids).size, ids.length) }
function test_resultClearsBusy() { compare(replayAll().busy, false) }
function test_interruptNotError() { const s = C.reduce(C.addUser(C.initial(), "x"), { type: "result", subtype: "error_during_execution" }); compare(s.busy, false); compare(s.error, "") }
function test_badLine() { compare(C.parseLine("{oops"), null) }
function test_unknownEvent() { const s0 = C.initial(); compare(C.reduce(s0, { type: "rate_limit_event" }), s0) }
function test_answered() { const s = C.answered(replayUntil("control_request"), replayUntil("control_request").pending[0].requestId); compare(s.pending.length, 0) }
function test_allowLine() { compare(JSON.parse(C.allowLine("r1", { a: 1 }, null)).response.response, { behavior: "allow", updatedInput: { a: 1 } }) }
function test_allowAlways() { compare(JSON.parse(C.allowLine("r1", {}, { type: "setMode" })).response.response.updatedPermissions, [{ type: "setMode" }]) }
function test_safeMarkdown() { compare(C.safeMarkdown("a <img src=\"http://x\"> ![pic](http://y/z.png) **b**"), "a  pic **b**") }
function test_summary() { compare(C.toolSummary("Bash", { command: "ls -la" }), "ls -la"); compare(C.toolSummary("Write", { file_path: "/a/b/fav.txt" }), "fav.txt") }
```

- [ ] **Step 2: Run** `QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_claudestream.qml` → FAIL (script missing).
- [ ] **Step 3: Implement** `services/claudestream.js` to the Interfaces above.
- [ ] **Step 4: Run** → PASS; full QML suite green.
- [ ] **Step 5: Commit** `feat(claude): stream reducer` (include the fixture).

### Task 2: Session index script

**Files:**
- Create: `services/claude-sessions.py`
- Test: `tests/test_claude_sessions.py`

**Interfaces:**
- Produces CLI: `python3 claude-sessions.py [--root DIR] list` → JSON array `[{ "id", "title", "cwd", "updated" (epoch ms, file mtime) }]` newest first; `… show <id>` → JSON array of `Message` (same shape as Task 1) for the last 200 user/assistant messages. `--root` defaults to `~/.claude/projects`.
- Title = last `ai-title` record's `aiTitle`, else the first user text message truncated to 60 chars, else `"Untitled"`. Only lines containing `"ai-title"` or `"cwd"` are JSON-parsed during `list` (files are tens of MB).
- `show` skips records with `isMeta` or `isSidechain`, attaches `tool_result` contents to their tool block, maps assistant `text`/`thinking`/`tool_use` blocks to Block kinds.

- [ ] **Step 1: Failing tests** with a temp root holding two synthetic `.jsonl` sessions (one with `ai-title`, one without; one with a Write tool_use + tool_result; one `isMeta` user record):
  `test_list_sorted_newest_first`, `test_title_from_ai_title`, `test_title_fallback_first_user_text`, `test_cwd`, `test_show_attaches_tool_result`, `test_show_skips_meta`, `test_show_caps_200` (write 250 messages, expect 200 and the last one present), `test_unknown_id_returns_empty_list`.
- [ ] **Step 2: Run** `python3 -m unittest tests/test_claude_sessions.py` → FAIL.
- [ ] **Step 3: Implement** with stdlib only.
- [ ] **Step 4: Run** → PASS; also `python3 services/claude-sessions.py list | head -c 400` on the real data returns titles like "Digital vibrance on CachyOS Hyprland" in under 1 s (`time`).
- [ ] **Step 5: Commit** `feat(claude): session index script`.

### Task 3: Claude service

**Files:**
- Create: `services/Claude.qml`
- Modify: `services/Ui.qml` (`claudeOpen`, `claudePopped`, `toggleClaude()`), `config/Config.qml` (`property string claudeModel: ""`), `shell.qml` (IPC `claude()`, GlobalShortcut `name: "claude"`), `~/.config/hypr/hyprland.lua` (no bind unless the user asks; the bar button is the entry point)

**Interfaces:**
- Consumes: Task 1 functions, Task 2 CLI.
- Produces `Claude` singleton:
  - properties: `state` (Task 1 State), `sessions` (Task 2 list), `cwd: string`, `draft: string`, `running: bool` (process alive), `attention: bool` (`state.pending.length > 0` or a turn finished while `!Ui.claudeOpen`; cleared when opened)
  - `send(text: string)` — starts the process if needed (with `--resume state.sessionId` when set), `addUser`, writes `userLine`
  - `stop()` — `controlLine(uuid, "interrupt", {})`
  - `newChat()`, `resume(id: string, cwd: string)` — kill current process, reset state; `resume` loads history from `show` into `state.messages`
  - `allow(requestId: string, input: var, suggestion: var)`, `deny(requestId: string, message: string)`, `answerQuestion(requestId: string, answers: var)` — write the line, then `answered`
  - `setMode(mode: string)`, `setModel(model: string)` — control request when running, otherwise used as start flags; `setModel` also writes `Config.o.claudeModel`
  - `refreshSessions()`
- Process exit while busy → append `{ role: "error", blocks: [{ kind: "text", text: "Claude stopped unexpectedly" }] }`, busy=false (Review Focus 1).
- Idle reaping: a 10-minute `Timer` runs while `!Ui.claudeOpen && !state.busy && state.pending.length === 0`; on fire, end the process (session id kept, next send resumes).
- Background: when `!Ui.claudeOpen` and a request arrives or a turn ends, run `notify-send -a Claude -A default=Open --wait "Claude" "<Needs your answer: tool | Finished>"`; stdout `default` → `Ui.claudeOpen = true`.

- [ ] **Step 1: Implement** the service and the Ui/Config/shell wiring.
- [ ] **Step 2: Verify headless:** restart Aqua; `qs -c aqua ipc call aqua claude` toggles `Ui.claudeOpen` (no UI yet: check with an `ipc` `claudeDebug(): string` returning `JSON.stringify({ running, busy: state.busy, sessionId: state.sessionId, pending: state.pending.length, messages: state.messages.length })`, kept for later debugging like `lyrics()`). Temporarily call `Claude.send("Say only: ok")` from the debug function's sibling `claudeSay(text)` IPC, check `messages` grows and `busy` returns to false. Remove `claudeSay` after the UI exists (Task 4) — `shortcut:` none needed.
- [ ] **Step 3: Commit** `feat(claude): service`.

### Task 4: Panel, sidebar, chat, composer, bar logo

**Files:**
- Create: `assets/claude.svg` (official mark, `fill="#ffffff"`, no class attr; source: `https://commons.wikimedia.org/wiki/Special:FilePath/Claude_AI_symbol.svg`, checked clean), `modules/claude/ClaudePanel.qml`, `modules/claude/ClaudeView.qml`, `modules/claude/Sidebar.qml`, `modules/claude/MessageList.qml`, `modules/claude/Composer.qml`
- Modify: `modules/bar/Bar.qml` (replace the Phase 5 `smart_toy` button: `Image { source: "../../assets/claude.svg"; sourceSize: 16×16 }`, `onClicked: Ui.toggleClaude()`), `shell.qml` (instantiate panel), `services/Ui.qml` (Escape handling via panel)

**Interfaces:**
- Consumes: `Claude` (Task 3), `Ui.claudeOpen`, `Ui.claudePopped`.
- Produces: `ClaudeView { property bool popped }` — the whole two-column UI, hosted by panel and window; it reads/writes only `Claude.*` and `Ui.*`, so either host can load it.

- [ ] **Step 1:** `ClaudePanel` = `PanelWindow` anchored top/bottom/right, top margin = bar height, width 720, `exclusionMode: Ignore`, layer Overlay, `keyboardFocus: OnDemand`, `visible` only while open or animating; unroll = card height springs from 0 to full (clip, `transformOrigin: Top`), collapse reverses then unmaps. Not in `Ui.closeAll()`. Escape and the collapse button (⌃, top-left) set `Ui.claudeOpen = false`.
- [ ] **Step 2:** `Sidebar` (220 px, collapsible): "New chat" button, search field filtering `Claude.sessions` by title, groups Today / Yesterday / Previous 7 days / Older from `updated`; click → `Claude.resume(id, cwd)` (asks "Stop the current task?" first when `Claude.state.busy`). Refresh on open.
- [ ] **Step 3:** `MessageList`: `ListView` over `Claude.state.messages`; user bubbles right, assistant text via `Text.MarkdownText` of `safeMarkdown(text)`, `textFormat` never RichText; thinking = collapsed "Thinking…" row; tool = card with `toolSummary`, click expands input/result (plain text, max 30 lines); error rows red. Auto-scroll to end unless the user scrolled up (`atYEnd` at last change).
- [ ] **Step 4:** `Composer`: multi-line `TextEdit` bound to `Claude.draft` (Enter sends, Shift+Enter newline; Enter still sends while busy — Claude Code queues it, Review Focus 5), send button, plus a Stop button while `Claude.state.busy`.
- [ ] **Step 5: Verify:** restart; click-free path: `qs -c aqua ipc call aqua claude` opens, `grim` shows the frosted panel under the bar with your real sessions in the sidebar; `wtype "Say only: hello"` + `wtype -k Return` → streamed reply appears; Escape collapses and the window unmaps (`hyprctl layers` no longer lists it). Remove `claudeSay` IPC.
- [ ] **Step 6: Commit** `feat(claude): panel, sidebar, chat`.

### Task 5: Cards and pickers

**Files:**
- Create: `modules/claude/PermissionCard.qml`, `modules/claude/QuestionCard.qml`, `modules/claude/PlanCard.qml`
- Modify: `modules/claude/MessageList.qml` (cards render as footer for `Claude.state.pending[0]`), `modules/claude/Composer.qml` (toolbar with model + mode pickers using `SSegmented`/menu style from Settings)

**Interfaces:**
- Consumes: `Claude.allow/deny/answerQuestion/setMode/setModel`, `PendingRequest`.
- Card choice: `toolName === "AskUserQuestion"` → QuestionCard (one option button per `options[].label`, plus free-text field; multiSelect joins labels with ", "); `"ExitPlanMode"` → PlanCard (plan rendered via `safeMarkdown(input.plan)`, buttons "Approve" (allow; then `setMode` to the picked mode: default / acceptEdits) and "Keep planning" (deny with "Keep planning")); else PermissionCard (tool, `description`, `toolSummary`, buttons Allow once / Always allow (only when `suggestions.length`, sends `suggestions[0]`) / Deny).
- Pickers: model list `["", "claude-fable-5-2", "claude-opus-5-5", "claude-sonnet-5-5", "claude-haiku-5-5"]` labelled Default / Fable / Opus / Sonnet / Haiku; mode list default / acceptEdits / plan / bypassPermissions labelled Ask / Auto-edit / Plan / Bypass.

- [ ] **Step 1: Implement** the three cards and the pickers.
- [ ] **Step 2: Verify:** ask "Create ~/aqua-claude-test.txt containing hi" → PermissionCard; Allow once (keyboard: Tab to it, Enter) → file exists; delete it. Ask "Use AskUserQuestion to ask mango or apple" → QuestionCard; pick → reply mentions it. Switch to Plan, ask for a trivial plan → PlanCard → Keep planning works. Switch model to Haiku → next `system/init`/control reply shows haiku.
- [ ] **Step 3: Commit** `feat(claude): permission, question and plan cards; pickers`.

### Task 6: Pop-out window and background running

**Files:**
- Create: `modules/claude/ClaudeWindow.qml` (`FloatingWindow`, title "Claude", app id `aqua-claude`, follows `modules/settings/SettingsWindow.qml`)
- Modify: `modules/claude/ClaudePanel.qml` (pop-out button, top-right), `modules/bar/Bar.qml` (logo: gentle rotation while `Claude.state.busy`, pulse while `Claude.attention`), `shell.qml` (instantiate window), `README.md` (Features + `notify-send` requirement)

**Interfaces:**
- Consumes: `ClaudeView`, `Ui.claudePopped`, `Claude.attention`.
- Pop-out: `Ui.claudePopped = true` hides the panel and maps the window (both host `ClaudeView`, state lives in `Claude`, so draft/messages carry over). The window's dock button sets `claudePopped = false; claudeOpen = true`. Closing the window = collapse (process keeps running). Bar logo while popped focuses the window via `Apps.focusWindow`-style dispatch on `class:aqua-claude`.

- [ ] **Step 1: Implement.**
- [ ] **Step 2: Verify:** pop out → `hyprctl clients` lists class `aqua-claude` tiled; type a long task, collapse → logo spins; when it finishes a notification appears and clicking it (user) reopens. Start a Write task, collapse before the prompt → logo pulses + "Needs your answer" notification, request still pending in `claudeDebug`. Switch session mid-turn → "Stop the current task?" appears.
- [ ] **Step 3: Commit** `feat(claude): pop-out window and background running`.

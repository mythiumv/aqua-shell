# Phase 6a: Claude panel — design

Approved approach 2026-12-10 (approach A). Phase 6b (customization items from the roadmap) follows separately.

## Why

The user wants instant access to Claude Code from the desktop without a terminal: a real chat UI in
Aqua's own design language, able to do everything the CLI does, with saved conversations one click
away instead of `/resume`. The Phase 5 bar button (opens `kitty claude`) was not what they meant.

## What it is

- A **full-height side panel** on the right edge: it unrolls from the menu bar down to the bottom of
  the screen and collapses back up into the bar (collapse button at its top, plus the bar button and
  Escape). Frosted `Glass`, Aqua springs, same type and colors as Control Center / Spotlight.
- **Two modes** (user's call): **floating panel** by default, overlaying the right edge, layer shell, no
  exclusive zone. It stays open on outside clicks and is not part of `Ui.closeAll()`; it closes with
  its collapse button, Escape or the bar logo. A **"pop out" button** turns it into a **real Hyprland
  window** (Quickshell `FloatingWindow`, app id `aqua-claude`) that tiles with other windows and can
  move between workspaces. A button in the window docks it back into the panel. The chat (process,
  messages, draft) carries over between modes.
- **Two columns:** a conversation sidebar (left, collapsible) and the chat (right).
- **Sidebar:** all saved Claude Code sessions (from `~/.claude/projects/*/*.jsonl`, so sessions started
  in a terminal appear too), newest first, grouped Today / Yesterday / Previous 7 days / Older, titled
  by the session's `ai-title` record (fallback: first user message, truncated). A "New chat" button.
  A search field filtering titles.
- **Chat:** messages rendered as Markdown (`Text.MarkdownText`), assistant text streaming in live,
  tool calls as compact cards (tool name + one-line summary, expandable to input/output), thinking
  shown as a collapsed "Thinking…" row. Auto-scroll that stops when the user scrolls up.
- **Composer:** multi-line text box at the bottom (Enter sends, Shift+Enter newline), a Stop button
  while Claude is working, a model picker and a permission-mode picker (default / acceptEdits / plan /
  bypassPermissions) in a small toolbar above it.
- **Permission prompts** appear inline as a card: tool, what it wants to do, and **Allow once**,
  **Always allow** (when Claude Code offers a suggestion) and **Deny**.
- **Bar button** shows the **Claude starburst logo in white** instead of the `smart_toy` icon, and
  toggles the panel.

## Lifecycle (user's call)

- **Collapsing never stops Claude.** The process keeps running in the background. The bar logo
  animates while a turn is running. When Claude needs an answer (permission, question, plan approval)
  or finishes a turn while the panel is collapsed, the logo pulses and an Aqua notification is posted.
  Clicking either one reopens the panel on that chat.
- **Switching session or New chat mid-turn** asks "Stop the current task?" first. Only one chat runs
  at a time.
- The process for a chat exits when the user leaves that chat (switch, or New chat). An idle chat
  (no turn running) is closed after 10 minutes collapsed, and `--resume` reopens it on demand.

## Goals

- Same engine as the CLI: skills, plugins, MCP servers, hooks, CLAUDE.md and memory all work because
  the panel runs the real `claude` binary.
- Resume any saved session in place, with its earlier messages shown.
- Never lose a conversation: every turn is persisted by Claude Code itself.

## Non-goals

- Re-creating the CLI's interactive menus (`/config`, `/plugin`, `/mcp`, model picker TUI). The panel
  has its own model and permission-mode pickers; everything else stays in the terminal.
- Image/file attachments, voice, multiple chats running at once, renaming/deleting sessions.

## Anti-goals

- Silently auto-approving tools: every prompt Claude Code raises must reach the user unless they
  picked a permissive mode themselves.
- A panel that costs memory while closed: unmap the window when collapsed (each mapped window costs
  ~80–100 MB on this NVIDIA driver).
- Rendering model or tool output as live HTML (remote image loads): Markdown only, no raw HTML.

## Constraints (verified 2026-12-10, Claude Code 2.1.341)

- Run: `claude -p --input-format stream-json --output-format stream-json --verbose
  --include-partial-messages --permission-prompt-tool stdio [--resume <id>] [--model <m>]
  [--permission-mode <mode>]`, one long-lived process per open chat; send user turns as
  `{"type":"user","message":{"role":"user","content":"…"}}` lines on stdin.
- Permission handshake (spiked, works): Claude Code writes
  `{"type":"control_request","request_id":…,"request":{"subtype":"can_use_tool","tool_name","input",
  "description","permission_suggestions":[…],"tool_use_id"}}`; the host answers
  `{"type":"control_response","response":{"subtype":"success","request_id":…,"response":
  {"behavior":"allow","updatedInput":<input>}}}` or `{"behavior":"deny","message":"…"}`. "Always
  allow" adds `"updatedPermissions": <the suggestion>` to the allow.
- Without `--permission-prompt-tool stdio`, prompts are silently denied (`permission_denied` event).
- A turn ends with a `{"type":"result",…,"session_id"}` line; `system/init` carries the session id.
- Session files are large (59 MB over 8 files today): the sidebar must not parse whole files to list
  them. Titles come from `ai-title` records; the session's working directory from its records' `cwd`.
- Resume must start `claude` in the session's original `cwd` (sessions are stored per project dir).
- No Node.js on this machine (a SessionStart hook already fails on it); don't depend on it.

## Approaches

- **A: Aqua drives `claude` directly over stream-json (chosen).** No new dependency, no extra layer.
  Risk: the permission control messages are the SDK's wire format, less documented than the SDK
  itself; a Claude Code update could need a small fix.
- B: Python helper using the official Agent SDK, Aqua talks to it over a socket. Sturdier API, costs a
  pip install and an extra process. Kept as the fallback if A's protocol proves unstable.
- C: the real TUI inside a frosted terminal panel. Everything works but it's still the terminal look,
  which the user rejected.

## Decided how

- `services/Claude.qml` singleton owns the `Process` (stdin writes, `SplitParser` on stdout), the
  message model, pending permission requests, and `send / stop / newChat / resume / answer` functions.
- Stream parsing and message-model reduction live in a pure `services/claudestream.js` with
  qmltestrunner tests (like `lyricscore.js`).
- Session listing and loading a past transcript go through a small Python script
  (`services/claude-sessions.py list` / `show <id>`), printing compact JSON, so large files are read
  line by line outside QML. Python is already a dependency (lyrics bridge).
- `modules/claude/` holds the panel (`ClaudePanel.qml`), sidebar, message delegates and composer.
- **New chats** start in `$HOME` (my call: all sessions so far live there; no directory picker in 6a).
- **AskUserQuestion and ExitPlanMode** get their own cards (my call, from "everything the CLI does"):
  option buttons plus free text answer AskUserQuestion; ExitPlanMode shows the plan with Approve (and
  pick the next mode) or Keep planning. Answers go back through the same `can_use_tool` response.
- **Pickers** (my call): model and permission mode apply live through control requests when Claude
  Code accepts them, otherwise by restarting with `--resume`. New chats always start in `default`
  mode; `bypassPermissions` is never remembered. The model choice is remembered in settings.json.
- **Logo** (my call): Anthropic's official starburst SVG, downloaded once into `assets/claude.svg`,
  filled white.
- Global shortcut `aqua:claude` and IPC `claude()` toggle the panel, like the other panels.

## Left to the builder

Panel width (suggest ~720 px, sidebar ~220 px), exact animation curves (use the existing spring
helpers), how tool results are summarised in one line, stop = `control_request` interrupt vs killing
the process, how often the sidebar refreshes.

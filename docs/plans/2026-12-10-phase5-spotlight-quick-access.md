# Phase 5: Spotlight & Quick Access Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add clipboard history (with auto-paste), window search, unit/base conversion and `>` commands to Spotlight, plus a Claude button in the menu bar.

**Architecture:** Everything extends the existing Spotlight (`modules/launcher/Launcher.qml` rows + `services/Apps.qml` helpers). Pure logic (conversion, cliphist line parsing) lives in `.js` files tested with qmltestrunner, like `services/lyricscore.js`. Clipboard storage is cliphist fed by `wl-paste --watch` started from `hyprland.lua`.

**Tech Stack:** Quickshell (QML, Qt 6.12), Hyprland 0.57 Lua config, cliphist 0.7, wl-clipboard 2.3, wtype 0.4.

**Spec:** `docs/specs/2026-12-10-phase5-spotlight-quick-access-design.md`

## Global Constraints

- No long-running process started by Aqua; the clipboard watcher lives in `hyprland.lua`'s `hl.on("hyprland.start", …)`.
- Clipboard entry text is passed to shell commands only as an argv argument (`sh -c '…"$1"…' _ <line>`), never spliced into a command string.
- Focus a window: `hyprctl dispatch 'hl.dsp.focus({ window = "address:0x…" })'` (verified on this machine).
- Hyprland binds: `hl.bind("SUPER + V", hl.dsp.global("aqua:clipboard"))`.
- Terminal: `Config.terminal` (`"kitty"`); `claude` is at `~/.local/bin/claude`.
- Tests: `QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests` must stay all-green.
- Restart Aqua by SIGKILLing every PID in `qs list --all`, then `qs -c aqua` (normal quit segfaults → double bar). Never `pkill -f`.

## Review Focus

1. A query containing "to"/"in" that is not a conversion (`todo`, `firefox in`) still shows app results; conversion returns null.
2. Clipboard entries with quotes, `$()`, newlines or tabs paste back byte-exact (argv, not string splicing).
3. Super+V while Spotlight is open in normal mode switches to clipboard mode instead of closing it.
4. Empty clipboard history shows a "Clipboard is empty" row, not a collapsed card.
5. Incompatible units (`5 m to kg`) return null instead of a wrong number.

---

### Task 1: Unit & base conversion

**Files:**
- Create: `services/convert.js`
- Test: `tests/tst_convert.qml`
- Modify: `modules/launcher/Launcher.qml` (rows + activate)

**Interfaces:**
- Produces: `Convert.convert(text: string) -> { value: string, label: string } | null` — `value` is what gets copied, `label` the subtitle (e.g. `"5 km → mi"`).

- [ ] **Step 1: Write failing tests** in `tests/tst_convert.qml` (`import "../services/convert.js" as Convert`):

```qml
function test_km_mi() { compare(Convert.convert("5 km to mi").value, "3.10686") }
function test_temp() { compare(Convert.convert("100 f in c").value, "37.7778") }
function test_data() { compare(Convert.convert("2 gb to mb").value, "2000") }
function test_hexIn() { compare(Convert.convert("0xff").value, "255") }
function test_toBin() { compare(Convert.convert("255 to bin").value, "0b11111111") }
function test_toHex() { compare(Convert.convert("255 to hex").value, "0xff") }
function test_incompatible() { compare(Convert.convert("5 m to kg"), null) }
function test_notConversion() { compare(Convert.convert("todo"), null); compare(Convert.convert("firefox in"), null) }
function test_plainNumber() { compare(Convert.convert("42"), null) }
```

- [ ] **Step 2: Run** `QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_convert.qml` → FAIL (file missing).

- [ ] **Step 3: Implement `convert(text)`** in `services/convert.js` (`.pragma library`). Grammar: `<number> <unit> (to|in) <unit>`, case-insensitive; plus `0x…`/`0b…`/`0o…` literals → decimal, and `<int> to (hex|bin|oct)`. Units by dimension with factor to base: length (mm, cm, m, km, in, ft, yd, mi), mass (g, kg, lb, oz), data decimal (b, kb, mb, gb, tb), speed (kmh/km/h, mph, m/s), temperature (c, f, k) via formulas. Round with `+v.toPrecision(6)` then `String()`. Different dimensions → null.

- [ ] **Step 4: Run tests** → all PASS.

- [ ] **Step 5: Wire into Spotlight.** In `Launcher.qml` import the js, add `readonly property var conv: Convert.convert(input.text)`, push `{ kind: "calc", title: conv.value, sub: conv.label }` right after the calc row (reuses calc icon, copy-on-Enter). Restart Aqua, type `5 km to mi` via `qs -c aqua ipc call aqua search "5 km to mi"` and grab a screenshot with `grim`.

- [ ] **Step 6: Commit** `feat(spotlight): unit and base conversion`.

### Task 2: Clipboard history with auto-paste

**Files:**
- Create: `services/cliphist.js`, `services/Clip.qml`
- Test: `tests/tst_cliphist.qml`
- Modify: `services/Ui.qml` (`openClipboard`), `modules/launcher/Launcher.qml`, `shell.qml` (GlobalShortcut + IPC), `~/.config/hypr/hyprland.lua` (outside repo: autostart + bind), `README.md` (wtype in Requirements)

**Interfaces:**
- Produces: `Cliphist.parse(line: string) -> { line: string, id: string, preview: string, image: bool, meta: string }` (meta = e.g. `"png 800x600"` for images, else `""`).
- Produces: `Clip` singleton: `property var entries` (array of parse results, newest first), `function refresh()`, `function paste(line: string)`, `function remove(line: string)`.
- Produces: IPC `clipboard()` and `GlobalShortcut { name: "clipboard" }`, both calling `Ui.openClipboard()`; `Ui.openClipboard()` = `closeAll(); launcherQuery = "clip "; launcherOpen = true` (and if already open, sets the input text to `"clip "` instead of closing — Review Focus 3).

- [ ] **Step 1: Install wtype** — user runs `! sudo pacman -S wtype` (needs password). Verify `command -v wtype`.

- [ ] **Step 2: Start the watcher.** In `hyprland.lua` inside `hl.on("hyprland.start", …)` add `hl.exec_cmd("wl-paste --type text --watch cliphist store")` and `hl.exec_cmd("wl-paste --type image --watch cliphist store")`; next to the Aqua binds add the Super+V bind from Global Constraints. Start both watchers now by hand (they'd only start at next login), copy something, check `cliphist list | head -1`.

- [ ] **Step 3: Failing tests** in `tests/tst_cliphist.qml`:

```qml
function test_text() { const e = Cliphist.parse("12\thello world"); compare(e.id, "12"); compare(e.preview, "hello world"); compare(e.image, false) }
function test_tabInPreview() { compare(Cliphist.parse("3\ta\tb").preview, "a\tb") }
function test_image() { const e = Cliphist.parse("7\t[[ binary data 12 KiB png 800x600 ]]"); compare(e.image, true); compare(e.meta, "png 800x600") }
function test_keepsLine() { compare(Cliphist.parse("3\ta\tb").line, "3\ta\tb") }
```

- [ ] **Step 4: Run** → FAIL. **Step 5: Implement** `parse` (split on first tab only). **Step 6: Run** → PASS.

- [ ] **Step 7: `Clip.qml`.** `refresh()` runs `cliphist list` with `Process` + `SplitParser`, caps at 50 entries. `paste(line)`: `Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | cliphist decode | wl-copy && sleep 0.15 && wtype -M ctrl v -m ctrl", "_", line])` — the sleep lets keyboard focus return to the previous window after Spotlight closes. `remove(line)`: same pattern with `cliphist delete`, then `refresh()`.

- [ ] **Step 8: Spotlight clip mode.** When `input.text` starts with `"clip"`: call `Clip.refresh()` on entry, rows = entries filtered by the rest of the query (case-insensitive on preview), kind `"clip"`, title = preview (single line, elided) or `"Image · " + meta`; if none, one row `{ kind: "info", title: "Clipboard is empty" }` that does nothing on Enter. Enter/click → close Spotlight, then `Clip.paste(line)`. Delete key on a clip row → `Clip.remove`. Hint text `↵ paste`. Icon `content_paste` (text) / `image` (images); thumbnails are skipped in this phase.

- [ ] **Step 9: Verify by hand:** copy `a "b" $(c)` and a two-line string in kitty, focus another kitty, Super+V, Enter → the exact text appears. Super+V while Spotlight is open → switches to clip mode.

- [ ] **Step 10: Commit** (repo only; hyprland.lua is not in the repo) `feat(spotlight): clipboard history with auto-paste`.

### Task 3: Window search

**Files:** Modify `services/Apps.qml`, `modules/launcher/Launcher.qml`

**Interfaces:**
- Produces: `Apps.windows(text: string) -> [{ address: string, title: string, appId: string }]`, max 5, title or appId containing the query (case-insensitive), from `Hyprland.toplevels.values`.
- Produces: `Apps.focusWindow(address: string)` using the dispatch in Global Constraints. Check whether `HyprlandToplevel.address` already carries `0x`; add it only if it is missing.

- [ ] **Step 1:** Implement both; window rows (kind `"window"`, title = window title, sub = app name, icon via `DesktopEntries.heuristicLookup(appId)?.icon`) go before app rows.
- [ ] **Step 2: Verify:** open two kitty windows on different workspaces, search `kitty`, pick the one on the other workspace → workspace switches and it's focused.
- [ ] **Step 3: Commit** `feat(spotlight): search open windows`.

### Task 4: `>` commands

**Files:** Modify `services/Apps.qml`, `modules/launcher/Launcher.qml`

**Interfaces:**
- Produces: `Apps.commands: [{ name: string, icon: string, run: function }]` with: Lock (`Ui.lock()`), Do Not Disturb (`Config.o.dnd = !Config.o.dnd`), Settings (`Ui.openSettings("")`), Wallpaper (`Ui.openSettings("wallpaper")`), Control Center (`Ui.toggleCC()`), Notifications (`Ui.toggleNC()`), Restart Aqua (`Quickshell.reload(true)`), Sleep (`systemctl suspend`), Restart (`Ui.confirm = "restart"`), Log Out (`Ui.confirm = "logout"`), Shut Down (`Ui.confirm = "shutdown"`).

- [ ] **Step 1:** When `input.text` starts with `">"`, rows = commands whose name contains the rest (all when empty), kind `"cmd"`. Activate closes Spotlight first, then `run()` (so panels it opens aren't closed by `closeAll`).
- [ ] **Step 2: Verify:** `> dnd` toggles DND (bar icon changes); `> shut` opens the confirm dialog, Cancel works.
- [ ] **Step 3: Commit** `feat(spotlight): > commands`.

### Task 5: Claude button

**Files:** Modify `modules/bar/Bar.qml` (right group, just before the Control Center toggle `BarButton`)

- [ ] **Step 1:** Add `BarButton { Icon { icon: "smart_toy"; size: 18 } onClicked: Quickshell.execDetached({ command: [Config.terminal, "claude"], workingDirectory: Quickshell.env("HOME") }) }`.
- [ ] **Step 2: Verify:** click → kitty opens with Claude Code in `~`.
- [ ] **Step 3: Commit** `feat(bar): Claude button`, then update README Features (Spotlight line + menu bar line) in the same commit.

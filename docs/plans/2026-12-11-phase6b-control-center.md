# Phase 6b-1 Control Center Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Editable Control Center (reorder/remove/add), Screen Record + Power tiles, rounder corners, and a Settings → Screen Recording page.

**Architecture:** Pure JS (`services/cc.js`) decides tile layout, reordering and recorder arguments, tested headless. A `Recorder` singleton owns the `gpu-screen-recorder` process. `ControlCenter.qml` positions tiles from `ccLayout` and adds edit mode.

**Tech Stack:** Quickshell (QML, Qt 6.12), Hyprland 0.57, gpu-screen-recorder.

**Spec:** `docs/specs/2026-12-11-phase6b-control-center-design.md`

## Global Constraints
- Tests: `cd ~/.config/quickshell/aqua && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests && python3 -m unittest discover -s tests`
- Default `ccTiles`: `["connectivity", "focus", "awake", "record", "power", "sound", "media"]`
- Sizes: connectivity tall (1 col × 158 px), focus/awake/record/power small (1 col × 74 px), sound/media wide (2 cols × 72 px); gap 10 px; content width 312 px (336 − 2×12).
- Recorder defaults: `recRes "1080"`, `recFps 60`, `recCodec "av1"`, `recAutoBitrate true`, `recMbps 40` (slider 5–150).
- Radii: CC panel `Theme.radiusPanel + 6`, tiles `Theme.radiusPanel`; classic theme keeps its own.
- Edit mode never triggers a tile. Stop recording only via SIGINT (`signal(2)`).
- Live checks with `python3 <scratchpad>/vclick.py X Y` (virtual pointer); move the cursor away first after a restart.

## Review Focus
- `ccTiles` saved by an older/newer version with unknown or duplicate ids → unknown dropped, duplicates once.
- Recording while Aqua restarts/crashes → gpu-screen-recorder dies with Aqua's SIGKILL; the file may be lost (accepted, documented in README).
- gpu-screen-recorder missing or encoder unsupported (e.g. AV1 on an old GPU) → error notification, tile back to idle.
- Dragging a tile outside the panel and releasing → it springs back to its slot; nothing triggers.
- Closing the CC mid-drag/edit → edit mode ends, order kept as last shown.

---

### Task 1: Layout, reorder and recorder arguments (pure)

**Files:** Create `services/cc.js`, `tests/tst_cc.qml`

**Interfaces — Produces:**
- `SIZES` = `{ connectivity: "tall", focus: "small", awake: "small", record: "small", power: "small", sound: "wide", media: "wide" }`
- `clean(ids) → string[]` (known ids, first occurrence only)
- `ccLayout(ids, width, gap) → [{ id, x, y, w, h }]`
- `ccMove(ids, id, toIndex) → string[]`
- `recArgs(s, file) → string[]` where `s = { recRes, recFps, recCodec, recAutoBitrate, recMbps }`

- [ ] **Step 1: Failing tests**
```js
test_clean: clean(["x","focus","focus","sound"]) == ["focus","sound"]
test_layoutDefault: ccLayout(["connectivity","focus","awake","sound"], 312, 10) ==
  [{id:"connectivity",x:0,y:0,w:151,h:158},{id:"focus",x:161,y:0,w:151,h:74},
   {id:"awake",x:161,y:84,w:151,h:74},{id:"sound",x:0,y:168,w:312,h:72}]
test_layoutShorterColumn: ccLayout(["focus","awake","record"],312,10) → focus (0,0), awake (161,0), record (0,84)
test_layoutWideBelowBoth: ccLayout(["focus","sound","awake"],312,10) → sound y 84, awake (0,166)
test_layoutEmpty: ccLayout([],312,10) == []
test_moveForward: ccMove(["a","b","c"],"a",2) == ["b","c","a"]
test_moveBack: ccMove(["a","b","c"],"c",0) == ["c","a","b"]
test_moveSame / test_moveUnknown: unchanged copy
test_recAuto: recArgs({recRes:"1080",recFps:60,recCodec:"av1",recAutoBitrate:true,recMbps:40},"/v/a.mp4") ==
  ["-w","screen","-s","1920x1080","-f","60","-k","av1","-fm","cfr","-a","default_output","-bm","qp","-q","very_high","-o","/v/a.mp4"]
test_recManual: same with recAutoBitrate:false, recCodec:"hevc", recRes:"720", recFps:30 → "-s","1280x720","-f","30","-k","hevc", ..., "-bm","cbr","-q","40000"
test_recRes: "480" → "854x480", "1440" → "2560x1440"; unknown → "1920x1080"
```
- [ ] **Step 2:** run tests → FAIL (cc.js missing)
- [ ] **Step 3:** implement. Layout: two column heights; small/tall go to the shorter column (left on tie), wide goes at `max(heights)` and sets both columns to its bottom + gap.
- [ ] **Step 4:** run tests → PASS
- [ ] **Step 5:** commit `feat(cc): layout, reorder and recorder args`

### Task 2: Recorder service, settings page, bar dot

**Files:** Create `services/Recorder.qml`, `modules/settings/PageRecording.qml`; modify `config/Config.qml` (recorder keys + `ccTiles`), `modules/settings/SettingsWindow.qml` (page `recording`, icon `videocam`, colour `#ff453a`, keys `screen record video capture codec bitrate fps resolution`), `modules/bar/Bar.qml` (red dot), README (requirement row + feature line).

**Interfaces — Produces:** `Recorder.available: bool`, `Recorder.recording: bool`, `Recorder.toggle()`, `Recorder.stop()`.
- Consumes `recArgs` from Task 1.
- `available` from `which gpu-screen-recorder` at startup (re-checked on each toggle when false).
- File: `~/Videos/Recording <yyyy-MM-dd HH.mm.ss>.mp4`; `mkdir -p ~/Videos` first.
- Exit 0 after stop → notify "Recording saved" with the path; otherwise "Recording failed" with the last stderr line.
- Page: segmented Resolution / Frame rate / Codec, toggle "Automatic bitrate", Mbps slider visible only when manual; footer explains Automatic.
- [ ] Verify: Aqua restarts clean; page shows and saves values; with the recorder installed, record 3 s from the bar-less IPC (`Recorder.toggle()` via a temporary IPC function, removed after) and `ffprobe` shows the chosen codec/size/fps.
- [ ] Commit `feat(recorder): screen recording service, settings page, bar indicator`

### Task 3: Control Center tiles, edit mode, corners

**Files:** Modify `modules/controlcenter/ControlCenter.qml`, `Module.qml`, `BigToggle.qml` (`enabled` blocks clicks), `widgets/Wiggle.qml` (`property bool force`).

- Tiles become one `Component` per id; an `Item` per visible id is placed at its `ccLayout` slot with `Behavior on x/y` springs. Panel height = layout bottom + footer.
- `record` tile: BigToggle, icon `radio_button_checked`, on colour `Theme.red`, status "Recording…"/"Off"/"Install gpu-screen-recorder".
- `power` tile: BigToggle, icon `power_settings_new`, status "Shut Down", click → `Ui.ccOpen = false; Ui.confirm = "shutdown"`.
- Footer row: Edit (pencil) / Done, settings gear.
- Edit mode (`property bool editing`, reset when `Ui.ccOpen` turns false or Esc): an overlay `MouseArea` per tile takes all input (drag via `drag.target`), − badge top-left removes from `Config.o.ccTiles`; on drag move, nearest tile centre → `ccMove`; on release the tile springs to its slot. "+" row lists `Object.keys(SIZES)` not in the list; tap adds to the end.
- [ ] Verify by mouse: Edit → jiggle; drag Focus after Sound; remove Keep Awake; add it back; Done; reopen keeps order; power tile → confirm → Cancel; tiles don't fire while editing.
- [ ] Commit `feat(cc): editable tiles, screen record and power tiles, rounder corners`

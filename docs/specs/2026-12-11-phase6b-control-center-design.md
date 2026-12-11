# Phase 6b-1 — Control Center: edit mode, record, power, rounder corners

## Why
The Control Center should feel like Apple's: rounder, with the things a control center is for
(screen recording, power off), and arranged the way myth wants, not a fixed layout.

## Goals
- **Edit mode (approach A, chosen):** an Edit button next to the settings gear. Tiles jiggle,
  drag to reorder (others spring out of the way), − badge removes, a "+" row at the bottom lists
  removed tiles to add back, Done (or Esc, or closing the CC) leaves edit mode. Order is saved.
- **Screen Record tile:** records the whole screen with desktop audio to `~/Videos/Recording
  <date>.mp4` via `gpu-screen-recorder`, using the Screen Recording settings. Tap to start, tap again
  (or the red dot that appears in the menu bar) to stop and save; a notification says where it went.
  Not installed → the tile says "Install gpu-screen-recorder" and does nothing.
- **Settings → Screen Recording page** (added by myth): Resolution 480p / 720p / 1080p / 1440p
  (default 1080p; a size above the screen's records at the screen's own size), Frame rate
  24 / 30 / 60 / 120 (default 60), Codec H.264 / H.265 / AV1 (default AV1), Bitrate Automatic /
  Manual (default Automatic). Automatic = constant-quality "very high" with constant frame rate:
  always smooth and high quality, size follows the content. Manual shows a Mbps slider (5–150,
  default 40) and records at that constant bitrate.
- **Power tile:** Shut Down, through the existing confirm dialog (countdown + Cancel). Restart,
  Log out and Sleep stay in the corner menu.
- **Rounder corners:** CC panel radius = Settings radius + 6 (22 → 28), tiles = Settings radius
  (16 → 22). Classic Mac theme unchanged.

## Non-goals
Region recording (Unisic does region GIFs), audio/microphone/container options, new tiles beyond these two,
resizing tiles, a Settings page for the layout (edit mode is the one way).

## Anti-goals
Edit mode must never trigger a tile (no accidental Shut Down / recording while rearranging).
A recording must never be lost: stopping always goes through SIGINT so the file is finalized.

## Design
- Tiles have a fixed size: connectivity = tall (1 column, 2 rows), Focus / Keep Awake / Record /
  Power = small (1 column, 74 px), Sound / Media = wide (2 columns). Settings gear + Edit stay
  fixed under the tiles.
- Layout is a pure function `ccLayout(ids, sizes) → [{id, x, y, w, h}]`: two-column packing in
  order; small/tall go to the shorter column, wide starts below both. Tiles are positioned
  absolutely and spring to their new spot, which gives the reorder animation for free.
  Media is left out while nothing plays, except in edit mode (shown as "Not Playing").
- Config: `ccTiles` (ordered visible ids), default
  `["connectivity", "focus", "awake", "record", "power", "sound", "media"]`. Unknown ids are
  dropped; known ids missing from the list are the "+" row.
- Drag: while dragging, the tile follows the pointer; the drop slot is the tile whose centre is
  nearest, and the order updates live. Pure `ccMove(ids, id, toIndex)`.
- Jiggle reuses `widgets/Wiggle.qml` (gets a `force` flag besides the Fun → Jiggle setting).
- Recorder service: `Process` running `gpu-screen-recorder -w screen -s <WxH> -f <fps> -k
  <h264|hevc|av1> -fm cfr -a default_output -o <file>` plus `-bm qp -q very_high` (automatic) or
  `-bm cbr -q <kbps>` (manual). Pure `recArgs(settings, file)`, tested. Stop = `signal(2)`;
  exit code ≠ 0 → error notification. Config keys `recRes`, `recFps`, `recCodec`, `recAutoBitrate`,
  `recMbps`.
- Bar: red dot while recording, click stops.

## Left to the builder
Badge/button styling, exact spring values (use Theme's), the "+" row look.

## Tests
`ccLayout` (packing, wide rows, empty), `ccMove` (forward, back, same spot, unknown id),
`recArgs` (each setting, auto vs manual).
Live: reorder/remove/add by mouse with the virtual-pointer helper, record 3 s and play the file,
power tile opens the confirm and Cancel works.

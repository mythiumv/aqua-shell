# Phase 9 — Wallpaper, visuals and menu bar items (design + plan)

> Approved by myth in chat 2026-12-11: all of the roadmap's Phase 9, the optional Wallhaven API key,
> plus on/off toggles for everything that can show in the menu bar (Tide included).
> Executed inline, one fresh review at the end.

## What
1. **Menu bar items** (Settings → Menu Bar → Items): Network, Sound, Tide, Control Center, Recording
   indicator, System tray; plus **Tray apps**: one toggle per app currently in the tray (Discord,
   Steam, …), remembered by its tray id (`barHiddenTray`). Existing toggles (app name, workspace
   dots, telemetry, date) stay where they are.
2. **Wallhaven** (Settings → Wallpaper → Wallhaven): search box, Top / Latest / Random, a grid of
   thumbnails, "Load more". Click a picture → downloaded with curl to `~/Pictures/Wallpapers/
   wallhaven-<id>.<ext>` and set. Without an API key: safe-for-work only. With a key (stored in
   settings.json, which is gitignored): "Sketchy" and "NSFW" toggles appear. Network requests only
   happen while that section is open.
3. **Time-of-day tint** (Settings → Wallpaper): warm at sunrise and sunset, dim blue at night,
   nothing at midday, on top of the wallpaper; updates every minute.
4. **Drift** (Settings → Wallpaper): a slow pan and zoom of the wallpaper (about 90 s per cycle).
5. **Fun → Squash & stretch**: panels squash as they pop open and settle, like a jelly.
6. **Fun → Rim glow**: glass panels get a soft accent-coloured glow around their edge.
7. **Fun → CRT**: scanlines, a soft vignette and a faint flicker over the whole screen;
   click-through.

**Out:** Wallhaven collections/favourites, tag browsing, per-tray-app ordering, sunrise from location.

## Global constraints
- Tests: `cd ~/.config/quickshell/aqua && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests && python3 -m unittest discover -s tests`
- New settings default to today's look: bar items on, tint/drift/squash/glow/CRT off.
- Wallhaven API: `https://wallhaven.cc/api/v1/search` (`q`, `sorting`, `page`, `purity`, `categories=111`,
  `apikey`); results `data[].{id, path, thumbs.large, resolution, file_type}`. Only `w.wallhaven.cc` /
  `th.wallhaven.cc` URLs are downloaded.

## Review focus
- Wallhaven offline, rate-limited (429), bad API key (401), empty results, image already downloaded.
- A `path` from the API that isn't a wallhaven URL, or an id with odd characters, must never reach the
  shell or the file name unchecked.
- Tray app that disappears and returns; two apps with the same id.
- CRT over fullscreen games must not take input.

---

### Task 1: helpers — `services/visuals.js`, `tests/tst_visuals.qml`
`tint(hour) → {r,g,b,a}`, `searchUrl(o) → string`, `parseResults(json) → [{id, thumb, full, res, ext}]`
(drops anything not on wallhaven.cc, ids not `[a-z0-9]+`), `fileName(item) → "wallhaven-<id>.<ext>"`.
### Task 2: menu bar items + tray apps
### Task 3: wallpaper tint + drift
### Task 4: Wallhaven section
### Task 5: squash & stretch, rim glow, CRT

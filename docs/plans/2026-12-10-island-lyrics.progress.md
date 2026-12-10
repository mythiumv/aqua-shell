# SDD ledger — plan: /home/myth/.config/quickshell/aqua/docs/plans/2026-12-10-island-lyrics.md
Setup: Ruling: no git repo, so no worktree, task-start/task-done scripts or commits; ledger kept by hand here — cost if wrong: none beyond weaker history (backup tarball covers rollback).
Setup: Ruling: final review is a self-review; user declined subagents — cost if wrong: author blind spots.
Pre-flight: T1 bridge ↔ T2 plugin (schema, 409, header): consistent. T1 ↔ T4 (stdout JSON lines): consistent. T3 ↔ T4/T5 (clockNow/view): consistent. T4 ↔ T5 (Lyrics.available/now/sheet): consistent.
Task 0: complete (backup ~/aqua-backup-2026-12-10.tar.gz)
Task 1: complete (tests: python3 -m unittest tests/test_lyrics_bridge.py → 9/9 OK; RED seen first: 8 errors)
Task 2: Ruling: plan's 'qmltestrunner' is the Qt5 binary (/usr/bin); use /usr/lib/qt6/bin/qmltestrunner with QT_QPA_PLATFORM=offscreen — cost if wrong: none.
Task 2: Ruling: added a stale-lyrics guard (ignore the old song's syncedLyrics array after trackchange until Riff assigns a new one) + test_staleLyricsIgnoredAfterTrackChange — spec anti-goal "never show the wrong song's sheet" — cost if wrong: if Riff reuses the same array object for the new song, lyrics wouldn't show until it's replaced.
Task 2: complete (tests: QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 /usr/lib/qt6/bin/qmltestrunner -input tests/tst_riffplugin.qml → 21/21; RED seen: 18 failed before impl, stale test failed without guard)
Task 3: complete (tests: QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_lyricscore.qml → 18/18; RED seen: module missing)
Task 4: complete (verify: curl sheet/sync → 204/204; ipc lyrics available:true now advancing; after 6 s available:false; no new warnings in qs log)
Task 5: Ruling: Inter v4.1 installs as family "Inter Variable" (fc-match "Inter" → Noto Sans); use that family name — cost if wrong: none.
Task 5: Ruling: bridge outlived a SIGKILLed shell and held the port; added PR_SET_PDEATHSIG + test_exits_when_parent_dies (RED→GREEN) — cost if wrong: none on Linux.
Task 5: Ruling: island window was fixed at 200 px; now 290 px when islandLyrics is on (static, no resize mid-animation; transparent + input-masked) — cost if wrong: slightly larger transparent surface.
Task 5: complete (verify: Inter installed; grim strip at 2.5/9/16.5/21.5 s + after clear: word fill, wrap, gap dots, line-synced, normal player restored; bridge tests 10/10)
Task 6: plugin installed + enabled in ~/.cache/devsize/plugins; e2e with real Riff pending a Riff restart by the user.
Final review: self-review (no subagent tool by user choice)
Final: fixed 409 resend loop (refused sheet → unbounded requests) — test_409LoopGuarded RED (5846 msgs/100 ms)→GREEN, suite 22+18+10 green
Final: minor (deferred): Riff's +0.25 s look-ahead for custom (user-edited) lyrics isn't applied, so those lines start 0.25 s later than in Riff.
Final: minor (deferred): bridge reads Content-Length as-is; a negative value from a local client would hang that one request.
Followup: Ruling: line-only lyrics now get estimated word timings (trimmed port of Riff's buildEstimatedWordParts, no punctuation pauses) — user wants Riff-like word sync; spec's 'whole line lights at once' call reversed — cost if wrong: estimated words can drift from the vocals within a line, same as in Riff.
Task 6: complete (user verified live in Riff, incl. estimated word sync)
Followup: fixed bridge DNS rebinding (Host must be 127.0.0.1/localhost:port) and negative Content-Length (400) — test_rebound_host_403, test_negative_length_400 RED→GREEN, bridge suite green; removes the deferred Content-Length minor.

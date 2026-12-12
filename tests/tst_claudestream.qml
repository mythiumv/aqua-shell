import QtQuick
import QtTest
import "../services/claudestream.js" as C

// Run: QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_claudestream.qml
TestCase {
    name: "ClaudeStream"

    // recorded with Claude Code 2.1.341: AskUserQuestion + Write permission, then a second turn
    function events() {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", Qt.resolvedUrl("fixtures/claude-stream.jsonl"), false);
        xhr.send();
        return xhr.responseText.split("\n").filter(l => l).map(l => JSON.parse(l));
    }
    function replay(n) { return events().slice(0, n).reduce(C.reduce, C.initial()) }
    function replayAll() { return events().reduce(C.reduce, C.initial()) }
    function replayUntil(type) { const ev = events(); return replay(ev.findIndex(e => e.type === type) + 1) }
    function replayUntilFirstDeltaCount(k) {
        const ev = events();
        let seen = 0;
        return replay(ev.findIndex(e => e.type === "stream_event" && e.event.type === "content_block_delta" && ++seen === k) + 1);
    }
    function allBlocks(s) { return s.messages.reduce((a, m) => a.concat(m.blocks), []) }

    function test_init() { const s = replay(1); compare(s.sessionId, "e74e5fc4-d716-444c-809e-d8f4f4cda009"); verify(s.model !== "") }
    function test_pendingAsk() { const s = replayUntil("control_request"); compare(s.pending.length, 1); compare(s.pending[0].toolName, "AskUserQuestion") }
    function test_finalText() { const s = replayAll(); const a = s.messages.filter(m => m.role === "assistant"); verify(a.some(m => m.blocks.some(b => b.kind === "text" && b.text.startsWith("You picked mango")))) }
    function test_toolResult() { const s = replayAll(); const w = allBlocks(s).find(b => b.name === "Write"); verify(w.result.startsWith("File created successfully")) }
    function test_partialStreams() { const s = replayUntilFirstDeltaCount(10); const last = s.messages[s.messages.length - 1]; compare(last.role, "assistant"); verify(last.blocks.length > 0) }
    function test_noDuplicateAssistant() { const s = replayAll(); const ids = s.messages.map(m => m.id); compare(new Set(ids).size, ids.length) }
    function test_noDuplicateBlocks() { const w = allBlocks(replayAll()).filter(b => b.name === "Write"); compare(w.length, 1) }
    function test_resultClearsBusy() { compare(replayAll().busy, false) }
    function test_interruptNotError() { const s = C.reduce(C.addUser(C.initial(), "x"), { type: "result", subtype: "error_during_execution" }); compare(s.busy, false); compare(s.error, "") }
    function test_realErrorShown() { const s = C.reduce(C.addUser(C.initial(), "x"), { type: "result", subtype: "error_max_turns" }); compare(s.busy, false); verify(s.error !== "") }
    function test_badLine() { compare(C.parseLine("{oops"), null) }
    function test_unknownEvent() { const s0 = C.initial(); compare(C.reduce(s0, { type: "rate_limit_event" }), s0) }
    function test_answered() { const s0 = replayUntil("control_request"); compare(C.answered(s0, s0.pending[0].requestId).pending.length, 0) }
    function test_addUser() { const s = C.addUser(C.initial(), "hi"); compare(s.busy, true); compare(s.messages[0].role, "user"); compare(s.messages[0].blocks[0].text, "hi") }
    function test_userLine() { compare(JSON.parse(C.userLine("hi")), { type: "user", message: { role: "user", content: "hi" } }) }
    function test_allowLine() { compare(JSON.parse(C.allowLine("r1", { a: 1 }, null)).response.response, { behavior: "allow", updatedInput: { a: 1 } }) }
    function test_allowAlways() { compare(JSON.parse(C.allowLine("r1", {}, { type: "setMode" })).response.response.updatedPermissions, [{ type: "setMode" }]) }
    function test_denyLine() { const r = JSON.parse(C.denyLine("r1", "no")).response; compare(r.request_id, "r1"); compare(r.response, { behavior: "deny", message: "no" }) }
    function test_controlLine() { compare(JSON.parse(C.controlLine("q1", "set_model", { model: "haiku" })), { type: "control_request", request_id: "q1", request: { subtype: "set_model", model: "haiku" } }) }
    // escape instead of strip: no form of image or HTML can survive, whatever the brackets look like
    function test_safeMarkdown() { compare(C.safeMarkdown("a <img src=\"http://x\"> ![pic](http://y/z.png) **b**"), "a \\<img src=\"http://x\"> !\\[pic](http://y/z.png) **b**") }
    function test_safeMarkdownRefImage() { compare(C.safeMarkdown("![x][r]\n\n[r]: http://y"), "!\\[x][r]\n\n[r]: http://y") }
    function test_safeMarkdownEscapedBackslash() { compare(C.safeMarkdown("\\\\![a](u)"), "\\\\!\\[a](u)") }
    // what Qt actually renders: no tag or image may survive, whatever escapes the input already has
    TextEdit { id: md; textFormat: TextEdit.MarkdownText }
    function rendered(t) { md.text = C.safeMarkdown(t); return md.getText(0, md.length) }
    function test_renderBackslashTag() { compare(rendered("\\<img src=x>"), "<img src=x>") }
    function test_renderDoubleBackslashTag() { compare(rendered("\\\\<img src=x>"), "\\<img src=x>") }
    function test_renderTag() { compare(rendered("a <b>bold</b>"), "a <b>bold</b>") }
    function test_renderImage() { verify(rendered("![pic](http://127.0.0.1:9/x.png)").includes("![pic]")) }
    function test_renderInlineCode() { compare(rendered("use `Vec<T>` here"), "use Vec<T> here") }
    function test_renderFence() { compare(rendered("```\n<div>\\n</div>\n```"), "<div>\\n</div>") }
    function test_renderEscapedBacktick() { verify(rendered("\\`<img src=x>`").includes("<img src=x>")) }
    function test_renderUnclosedFence() { compare(rendered("```\n<b>x</b>"), "<b>x</b>") }
    function test_renderPlainEscapes() { compare(rendered("a \\* b"), "a * b") }
    // Qt fetches Markdown images (verified with a local listener; raw HTML <img> in Markdown is not
    // fetched). An image renders as U+FFFC, so none of these may contain it.
    function hasImage(t) { return rendered(t).includes("\uFFFC") }
    function test_imageDetectorWorks() { md.text = "![a](u.png)"; verify(md.getText(0, md.length).includes("\uFFFC")) }
    function test_noImageListFence() { verify(!hasImage("- x\n  ```\nfoo\n![a](http://127.0.0.1:9/i.png)")) }
    function test_noImageTableCell() { verify(!hasImage("| a | b |\n|---|---|\n| `x | ![a](http://127.0.0.1:9/i.png) y` |")) }
    function test_noImageFakeFence() { verify(!hasImage("``` a`b\n![a](http://127.0.0.1:9/i.png)")) }
    function test_noImageAcrossParagraphs() { verify(!hasImage("`a\n\n![a](http://127.0.0.1:9/i.png)\n\nb`")) }
    function test_noImageReference() { verify(!hasImage("![a][r]\n\n[r]: http://127.0.0.1:9/i.png")) }
    // Tide links: Qt paints them #0000ff, unreadable on dark glass
    function test_linkColor() {
        compare(C.linkColor('<body style=" font-size:9pt;"><a href="u"><span style=" text-decoration: underline; color:#0000ff;">x</span></a></body>', "#64d2ff"),
            '<body><a href="u"><span style=" text-decoration: underline; color:#64d2ff;">x</span></a></body>')
    }
    function test_linkColorLeavesOtherSpans() { compare(C.linkColor('<span style=" color:#0000ff;">x</span>', "#64d2ff"), '<span style=" color:#0000ff;">x</span>') }
    function test_inlineCodeMono() { compare(C.linkColor("<span style=\" font-family:'monospace';\">x</span>", "#64d2ff"), "<span style=\" font-family:'Adwaita Mono','Noto Sans Mono','monospace';\">x</span>") }
    function test_openableLink() {
        verify(C.openableLink("https://x.org/a")); verify(C.openableLink("http://x")); verify(C.openableLink("mailto:a@b.c"))
        verify(!C.openableLink("file:///etc/passwd")); verify(!C.openableLink("javascript:x")); verify(!C.openableLink("x.org"))
    }
    function test_linkColorRejectsBadColor() { compare(C.linkColor('<a href="u"><span style=" color:#0000ff;">x</span></a>', 'red;"><img'), '<a href="u"><span style=" color:#0000ff;">x</span></a>') }
    // review fixes (Phase 6a final review)
    function test_noHtmlAcrossBlankLine() { compare(rendered("`a\n\n<b>x</b>\n\n`"), "`a\u2029<b>x</b>\u2029`") }
    function test_suggestionLabelSetMode() { compare(C.suggestionLabel({ type: "setMode", mode: "acceptEdits", destination: "session" }), "Allow all edits this session") }
    function test_suggestionLabelRules() { compare(C.suggestionLabel({ type: "addRules", rules: [{ toolName: "Bash", ruleContent: "ls:*" }], behavior: "allow", destination: "projectSettings" }), "Always allow Bash(ls:*) in this project") }
    function test_suggestionLabelUnknown() { compare(C.suggestionLabel({ type: "weird" }), ""); compare(C.suggestionLabel(undefined), "") }
    function test_suggestionLabelUndescribed() {
        compare(C.suggestionLabel({ type: "addDirectories", directories: ["/"], destination: "session" }), "");
        compare(C.suggestionLabel({ type: "addRules", rules: [{ toolName: "Bash" }], behavior: "deny", destination: "session" }), "");
        compare(C.suggestionLabel({ type: "addRules", rules: [{ toolName: "Bash" }], behavior: "allow", destination: "elsewhere" }), "");
        compare(C.suggestionLabel({ type: "setMode", mode: "bypassPermissions", destination: "session" }), "");
    }
    function test_queuedTurnStaysBusy() { let s = C.addUser(C.addUser(C.initial(), "a"), "b"); s = C.reduce(s, { type: "result", subtype: "success" }); compare(s.busy, true); s = C.reduce(s, { type: "result", subtype: "success" }); compare(s.busy, false) }
    function test_interruptClearsQueue() { let s = C.addUser(C.addUser(C.initial(), "a"), "b"); s = C.reduce(s, { type: "result", subtype: "error_during_execution" }); compare(s.busy, false) }
    function test_isErrorShown() { const s = C.reduce(C.addUser(C.initial(), "x"), { type: "result", subtype: "success", is_error: true, result: "API Error: overloaded" }); compare(s.error, "API Error: overloaded") }
    function test_previewEdit() { compare(C.inputPreview("Edit", { file_path: "/a", old_string: "x\ny", new_string: "z" }), "- x\n- y\n+ z") }
    function test_previewWrite() { compare(C.inputPreview("Write", { file_path: "/a", content: "hi" }), "hi") }
    function test_previewMcp() { compare(C.inputPreview("mcp__x__y", { a: 1 }), JSON.stringify({ a: 1 }, null, 2)) }
    function test_previewCap() { const p = C.inputPreview("Write", { content: Array(40).fill("l").join("\n") }); compare(p.split("\n").length, 31); verify(p.endsWith("… 10 more lines")) }
    function test_listOpsAppendAndSet() {
        const m1 = { id: "a", role: "user", blocks: [] }, m2 = { id: "b", role: "assistant", blocks: [] };
        const rows = [{ mid: "a", json: JSON.stringify(m1) }];
        const ops = C.listOps(rows, [m1, Object.assign({}, m2)]);
        compare(ops, [{ op: "append", index: 1, row: { mid: "b", json: JSON.stringify(m2) } }]);
        const m1b = { id: "a", role: "user", blocks: [{ kind: "text" }] };
        compare(C.listOps(rows, [m1b]), [{ op: "set", index: 0, row: { mid: "a", json: JSON.stringify(m1b) } }]);
        compare(C.listOps(rows, [m1]), []);
    }
    function test_listOpsReset() {
        const rows = [{ mid: "a", json: "{}" }, { mid: "b", json: "{}" }];
        compare(C.listOps(rows, [{ id: "z", role: "user", blocks: [] }])[0].op, "reset");
        compare(C.listOps(rows, [])[0].op, "reset");
    }
    function test_paragraphsSplit() { compare(C.paragraphs("a\nb\n\nc\n\n\nd"), ["a\nb", "c", "d"]) }
    function test_paragraphsKeepFence() { compare(C.paragraphs("x\n\n```\none\n\ntwo\n```\n\ny"), ["x", "```\none\n\ntwo\n```", "y"]) }
    function test_paragraphsKeepTildeFence() { compare(C.paragraphs("~~~\na\n\nb\n~~~"), ["~~~\na\n\nb\n~~~"]) }
    function test_paragraphsKeepLooseList() { compare(C.paragraphs("1. a\n\n2. b\n\n- c\n\n  more\n\nend"), ["1. a\n\n2. b\n\n- c\n\n  more", "end"]) }
    function test_paragraphsKeepIndentedCode() { compare(C.paragraphs("t\n\n    code\n\n    more"), ["t\n\n    code\n\n    more"]) }
    function test_paragraphsUnclosedFence() { compare(C.paragraphs("```\na\n\nb"), ["```\na\n\nb"]) }
    function test_paragraphsEmpty() { compare(C.paragraphs(""), []) }
    // smooth writing: a few characters per frame, catching up within ~10 frames, never past the end
    function test_revealSmall() { compare(C.revealStep("abcdef", 0), 2) }
    function test_revealCatchUp() { compare(C.revealStep("x".repeat(500), 0), 50) }
    function test_revealEnd() { compare(C.revealStep("abc", 2), 3); compare(C.revealStep("abc", 3), 3); compare(C.revealStep("abc", 9), 3) }
    function test_revealSurrogate() { compare(C.revealStep("a\uD83D\uDE00b", 0), 3) }   // never cut an emoji in half
    function test_summary() { compare(C.toolSummary("Bash", { command: "ls -la" }), "ls -la"); compare(C.toolSummary("Write", { file_path: "/a/b/fav.txt" }), "/a/b/fav.txt"); compare(C.toolSummary("Mystery", {}), "Mystery") }
}

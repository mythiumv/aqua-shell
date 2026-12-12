#!/usr/bin/env python3
"""Saved Claude Code sessions for Aqua's Claude panel.

  claude-sessions.py [--root DIR] list        -> [{id, title, cwd, updated}] newest first
  claude-sessions.py [--root DIR] show <id>   -> last 200 messages, same shape as services/claudestream.js

Session files are tens of MB, so `list` only JSON-parses the few lines it needs.
"""
import glob
import json
import os
import re
import sys

UUID = re.compile(r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}")
CAP = 200


def block(kind, **kw):
    b = {"kind": kind, "text": "", "name": "", "toolId": "", "input": None, "result": "", "isError": False, "final": True}
    b.update(kw)
    return b


def user_text(content):
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        return "\n".join(c.get("text", "") for c in content if isinstance(c, dict) and c.get("type") == "text")
    return ""


def summarize(path):
    title = first = cwd = ""
    with open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            if '"type":"ai-title"' in line:
                try:
                    title = json.loads(line).get("aiTitle") or title
                except ValueError:
                    pass
            elif (not cwd or not first) and '"type":"user"' in line and '"isMeta":true' not in line:
                try:
                    d = json.loads(line)
                except ValueError:
                    continue
                cwd = cwd or d.get("cwd", "")
                first = first or user_text(d.get("message", {}).get("content")).strip()
    return {
        "id": os.path.basename(path)[:-len(".jsonl")],
        "title": title or (first.replace("\n", " ")[:60] if first else "Untitled"),
        "cwd": cwd,
        "updated": int(os.path.getmtime(path) * 1000),
    }


def list_sessions(root):
    files = glob.glob(os.path.join(root, "*", "*.jsonl"))
    files = [f for f in files if UUID.fullmatch(os.path.basename(f)[:-len(".jsonl")])]
    return sorted((summarize(f) for f in files), key=lambda s: s["updated"], reverse=True)


def show(root, sid):
    if not UUID.fullmatch(sid):
        return []
    paths = glob.glob(os.path.join(root, "*", sid + ".jsonl"))
    if not paths:
        return []
    paths.sort(key=os.path.getmtime, reverse=True)   # same id in two project dirs: the live one
    msgs, by_id, tools = [], {}, {}
    with open(paths[0], encoding="utf-8", errors="replace") as f:
        for line in f:
            if '"type":"user"' not in line and '"type":"assistant"' not in line:
                continue
            try:
                d = json.loads(line)
            except ValueError:
                continue
            if d.get("isMeta") or d.get("isSidechain") or d.get("isCompactSummary") or d.get("type") not in ("user", "assistant"):
                continue
            m = d.get("message") or {}
            content = m.get("content")
            if d["type"] == "user":
                if isinstance(content, list):
                    for c in content:
                        if isinstance(c, dict) and c.get("type") == "tool_result" and c.get("tool_use_id") in tools:
                            t = tools[c["tool_use_id"]]
                            r = c.get("content")
                            t["result"] = r if isinstance(r, str) else user_text(r)
                            t["isError"] = bool(c.get("is_error"))
                text = user_text(content)
                # slash-command echoes and their output aren't conversation
                if text.lstrip().startswith(("<command-", "<local-command-")):
                    continue
                if text.strip():
                    msgs.append({"id": d.get("uuid", "u%d" % len(msgs)), "role": "user", "blocks": [block("text", text=text)]})
                continue
            mid = m.get("id") or d.get("uuid", "a%d" % len(msgs))
            if mid not in by_id:
                by_id[mid] = {"id": mid, "role": "assistant", "blocks": []}
                msgs.append(by_id[mid])
            for c in content if isinstance(content, list) else []:
                if not isinstance(c, dict):
                    continue
                if c.get("type") == "text":
                    by_id[mid]["blocks"].append(block("text", text=c.get("text", "")))
                elif c.get("type") == "thinking":
                    by_id[mid]["blocks"].append(block("thinking", text=c.get("thinking", "")))
                elif c.get("type") == "tool_use":
                    t = block("tool", name=c.get("name", ""), toolId=c.get("id", ""), input=c.get("input") or {})
                    tools[t["toolId"]] = t
                    by_id[mid]["blocks"].append(t)
    return msgs[-CAP:]


def main(argv):
    root = os.path.expanduser("~/.claude/projects")
    if len(argv) >= 2 and argv[0] == "--root":
        root, argv = argv[1], argv[2:]
    if argv[:1] == ["list"]:
        out = list_sessions(root)
    elif len(argv) == 2 and argv[0] == "show":
        out = show(root, argv[1])
    else:
        print(__doc__, file=sys.stderr)
        return 2
    json.dump(out, sys.stdout, separators=(",", ":"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

import json
import os
import subprocess
import sys
import tempfile
import time
import unittest

SCRIPT = os.path.join(os.path.dirname(__file__), "..", "services", "claude-sessions.py")
A = "11111111-1111-4111-8111-111111111111"
B = "22222222-2222-4222-8222-222222222222"


def rec(**kw):
    return json.dumps(kw, separators=(",", ":"))


class Sessions(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        proj = os.path.join(self.tmp.name, "-home-user")
        os.makedirs(proj)
        self.a = os.path.join(proj, A + ".jsonl")
        self.b = os.path.join(proj, B + ".jsonl")
        with open(self.a, "w") as f:
            f.write("\n".join([
                rec(type="user", cwd="/home/user", isSidechain=False, message={"role": "user", "content": "write a file please"}),
                rec(type="user", cwd="/home/user", isMeta=True, isSidechain=False, message={"role": "user", "content": "<meta stuff>"}),
                rec(type="assistant", cwd="/home/user", isSidechain=False, message={"id": "m1", "role": "assistant", "content": [{"type": "text", "text": "ok"}]}),
                rec(type="assistant", cwd="/home/user", isSidechain=False, message={"id": "m1", "role": "assistant", "content": [{"type": "tool_use", "id": "t1", "name": "Write", "input": {"file_path": "/x/y.txt"}}]}),
                rec(type="user", cwd="/home/user", isSidechain=False, message={"role": "user", "content": [{"type": "tool_result", "tool_use_id": "t1", "content": "File created"}]}),
                rec(type="ai-title", aiTitle="Writing a file", sessionId=A),
            ]) + "\n")
        with open(self.b, "w") as f:
            f.write(rec(type="user", cwd="/home/user/proj", isSidechain=False, message={"role": "user", "content": "x" * 100}) + "\n")
        os.utime(self.a, (time.time() - 100, time.time() - 100))

    def tearDown(self):
        self.tmp.cleanup()

    def run_cli(self, *args):
        out = subprocess.run([sys.executable, SCRIPT, "--root", self.tmp.name, *args], capture_output=True, text=True, check=True)
        return json.loads(out.stdout)

    def test_list_sorted_newest_first(self):
        self.assertEqual([s["id"] for s in self.run_cli("list")], [B, A])

    def test_title_from_ai_title(self):
        self.assertEqual(next(s for s in self.run_cli("list") if s["id"] == A)["title"], "Writing a file")

    def test_title_fallback_first_user_text(self):
        self.assertEqual(next(s for s in self.run_cli("list") if s["id"] == B)["title"], "x" * 60)

    def test_cwd(self):
        self.assertEqual(next(s for s in self.run_cli("list") if s["id"] == B)["cwd"], "/home/user/proj")

    def test_show_attaches_tool_result(self):
        msgs = self.run_cli("show", A)
        tool = [b for m in msgs for b in m["blocks"] if b["kind"] == "tool"]
        self.assertEqual(len(tool), 1)
        self.assertEqual(tool[0]["result"], "File created")

    def test_show_merges_assistant_by_id(self):
        msgs = self.run_cli("show", A)
        self.assertEqual([m["role"] for m in msgs], ["user", "assistant"])
        self.assertEqual([b["kind"] for b in msgs[1]["blocks"]], ["text", "tool"])

    def test_show_skips_meta(self):
        texts = [b["text"] for m in self.run_cli("show", A) for b in m["blocks"]]
        self.assertNotIn("<meta stuff>", texts)

    def test_show_caps_200(self):
        with open(self.b, "a") as f:
            for i in range(250):
                f.write(rec(type="user", cwd="/h", isSidechain=False, message={"role": "user", "content": "msg %d" % i}) + "\n")
        msgs = self.run_cli("show", B)
        self.assertEqual(len(msgs), 200)
        self.assertEqual(msgs[-1]["blocks"][0]["text"], "msg 249")

    def test_unknown_id_returns_empty_list(self):
        self.assertEqual(self.run_cli("show", "33333333-3333-4333-8333-333333333333"), [])

    def test_rejects_path_in_id(self):
        self.assertEqual(self.run_cli("show", "../../etc/passwd"), [])


if __name__ == "__main__":
    unittest.main()

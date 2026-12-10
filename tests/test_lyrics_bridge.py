import json
import os
import socket
import subprocess
import sys
import time
import unittest
import urllib.error
import urllib.request

SCRIPT = os.path.join(os.path.dirname(__file__), "..", "services", "lyrics-bridge.py")


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


class BridgeTest(unittest.TestCase):
    def setUp(self):
        self.port = free_port()
        self.proc = subprocess.Popen([sys.executable, "-u", SCRIPT, str(self.port)],
                                     stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        for _ in range(50):
            try:
                socket.create_connection(("127.0.0.1", self.port), timeout=0.1).close()
                break
            except OSError:
                time.sleep(0.05)

    def tearDown(self):
        self.proc.kill()
        self.proc.wait()
        self.proc.stdout.close()
        self.proc.stderr.close()

    def req(self, body, method="POST", header=True, raw=None, path="/"):
        data = raw if raw is not None else json.dumps(body).encode()
        r = urllib.request.Request(f"http://127.0.0.1:{self.port}{path}", data=data if method == "POST" else None, method=method)
        if header:
            r.add_header("X-Aqua-Lyrics", "1")
        r.add_header("Content-Type", "application/json")
        try:
            with urllib.request.urlopen(r, timeout=2) as resp:
                return resp.status, dict(resp.headers)
        except urllib.error.HTTPError as e:
            return e.code, dict(e.headers)

    def line(self):
        return json.loads(self.proc.stdout.readline())

    sheet = {"type": "sheet", "id": "a", "title": "T", "artist": "A", "lines": []}

    def test_sheet_then_sync_prints_both(self):
        self.assertEqual(self.req(self.sheet)[0], 204)
        self.assertEqual(self.req({"type": "sync", "id": "a", "pos": 1, "rate": 1, "playing": True})[0], 204)
        self.assertEqual(self.line()["type"], "sheet")
        self.assertEqual(self.line()["type"], "sync")

    def test_sync_unknown_id_409(self):
        self.assertEqual(self.req({"type": "sync", "id": "zz", "pos": 1, "rate": 1, "playing": True})[0], 409)
        self.req({"type": "clear"})
        self.assertEqual(self.line()["type"], "clear")  # nothing printed before it

    def test_clear_forgets_sheet(self):
        self.req(self.sheet)
        self.req({"type": "clear"})
        self.assertEqual(self.req({"type": "sync", "id": "a", "pos": 1, "rate": 1, "playing": True})[0], 409)

    def test_missing_header_403(self):
        self.assertEqual(self.req(self.sheet, header=False)[0], 403)

    def test_options_405_no_cors(self):
        code, headers = self.req(None, method="OPTIONS")
        self.assertEqual(code, 405)
        self.assertFalse(any(k.lower().startswith("access-control") for k in headers))

    def test_body_too_big_413(self):
        self.assertEqual(self.req(None, raw=b"x" * (257 * 1024))[0], 413)

    def test_bad_json_400(self):
        self.assertEqual(self.req(None, raw=b"{nope")[0], 400)
        self.assertEqual(self.req({"type": "weird"})[0], 400)

    def raw(self, headers, body=b"{}"):
        import http.client
        c = http.client.HTTPConnection("127.0.0.1", self.port, timeout=2)
        c.putrequest("POST", "/", skip_host=True)
        for k, v in headers.items():
            c.putheader(k, v)
        c.endheaders()
        c.send(body)
        code = c.getresponse().status
        c.close()
        return code

    def test_rebound_host_403(self):
        # DNS rebinding: an attacker's domain resolving to 127.0.0.1 keeps its own Host
        h = {"Host": f"evil.example:{self.port}", "X-Aqua-Lyrics": "1", "Content-Length": "16"}
        self.assertEqual(self.raw(h, b'{"type":"clear"}'), 403)
        for host in (f"127.0.0.1:{self.port}", f"localhost:{self.port}"):
            h["Host"] = host
            self.assertEqual(self.raw(h, b'{"type":"clear"}'), 204)

    def test_negative_length_400(self):
        h = {"Host": f"127.0.0.1:{self.port}", "X-Aqua-Lyrics": "1", "Content-Length": "-1"}
        self.assertEqual(self.raw(h, b""), 400)

    def test_other_path_404(self):
        self.assertEqual(self.req(self.sheet, path="/x")[0], 404)

    def test_exits_when_parent_dies(self):
        port = free_port()
        # a parent python that starts the bridge, prints its pid, then sleeps until killed
        parent = subprocess.Popen([sys.executable, "-c",
            "import subprocess,sys,time;"
            f"p=subprocess.Popen([sys.executable,{SCRIPT!r},'{port}']);"
            "print(p.pid,flush=True);time.sleep(60)"], stdout=subprocess.PIPE, text=True)
        child = int(parent.stdout.readline())
        time.sleep(0.5)
        parent.kill(); parent.wait(); parent.stdout.close()
        for _ in range(40):
            try:
                os.kill(child, 0)
            except ProcessLookupError:
                return
            time.sleep(0.05)
        os.kill(child, 9)
        self.fail("bridge outlived its parent")

    def test_port_in_use_exits_2(self):
        p = subprocess.run([sys.executable, SCRIPT, str(self.port)], capture_output=True, text=True, timeout=5)
        self.assertEqual(p.returncode, 2)
        self.assertTrue(p.stderr.strip())


if __name__ == "__main__":
    unittest.main()

#!/usr/bin/env python3
"""Aqua lyrics bridge: receives lyric messages from the Riff plugin and prints them
as JSON lines for the shell (services/Lyrics.qml). Localhost only.

Only accepts POST / with the X-Aqua-Lyrics: 1 header. It never answers CORS
preflights, so web pages can't send it anything; Riff can (web security off).
"""
import json
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

MAX_BODY = 256 * 1024
TYPES = {"sheet", "sync", "clear"}

lock = threading.Lock()
last_sheet = {"id": None}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def reply(self, code):
        self.send_response(code)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_OPTIONS(self):
        self.reply(405)

    do_GET = do_PUT = do_DELETE = do_OPTIONS

    def do_POST(self):
        if self.path != "/":
            return self.reply(404)
        port = self.server.server_address[1]
        # DNS rebinding: a hostile domain pointed at 127.0.0.1 still sends its own Host
        if self.headers.get("Host") not in (f"127.0.0.1:{port}", f"localhost:{port}") \
                or self.headers.get("X-Aqua-Lyrics") != "1":
            return self.reply(403)
        try:
            n = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            return self.reply(400)
        if n < 0:
            return self.reply(400)
        if n > MAX_BODY:
            return self.reply(413)
        try:
            msg = json.loads(self.rfile.read(n))
        except ValueError:
            return self.reply(400)
        if not isinstance(msg, dict) or msg.get("type") not in TYPES:
            return self.reply(400)

        with lock:
            t = msg["type"]
            if t == "sheet":
                last_sheet["id"] = msg.get("id")
            elif t == "clear":
                last_sheet["id"] = None
            elif last_sheet["id"] is None or msg.get("id") != last_sheet["id"]:
                return self.reply(409)
            print(json.dumps(msg, separators=(",", ":")), flush=True)
        self.reply(204)


def die_with_parent():
    """Exit when the shell dies, even on SIGKILL, so the port is freed for the next shell."""
    try:
        import ctypes
        import signal
        ctypes.CDLL("libc.so.6", use_errno=True).prctl(1, signal.SIGTERM)  # PR_SET_PDEATHSIG
    except (OSError, AttributeError):
        pass


def main():
    die_with_parent()
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 47380
    try:
        server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    except OSError as e:
        print(f"lyrics-bridge: can't listen on 127.0.0.1:{port}: {e}", file=sys.stderr)
        sys.exit(2)
    server.daemon_threads = True
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()

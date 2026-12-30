"""HTTP wrapper for the book search. Stdlib only, no external services.

    GET  /search?q=<arabic>&limit=5
    POST /search  {"q": "...", "limit": 5}
    GET  /health

Rate limit: 1 request per second per IP (burst 3). Query length cap: 200 chars.
"""
import json
import os
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

from search import SearchEngine

INDEX = os.environ.get("SAKINA_INDEX", "index.db")
MAX_QUERY_CHARS = 200
RATE_PER_SEC = 1.0
BURST = 3.0
DAILY_CAP = int(os.environ.get("SAKINA_DAILY_CAP", "20000"))
MAX_RESPONSE_BYTES = 32 * 1024

def _bootstrap_index():
    """Build the index on first start when there is no shell to run start.sh.

    Panel hosts run a fixed command (python3 app.py) and give no terminal, so the
    service has to be able to prepare its own index. Resumable, like start.sh.
    """
    if os.path.exists(INDEX) and os.path.getsize(INDEX) > 0:
        return
    here = os.path.dirname(os.path.abspath(__file__))
    os.chdir(here)
    os.makedirs("corpus", exist_ok=True)
    parent = os.path.dirname(INDEX)
    if parent:
        os.makedirs(parent, exist_ok=True)
    steps = [
        ("download from GitHub", [sys.executable, "-u", "fetch_corpus.py",
                                  "--list", "core_corpus.txt", "--out", "corpus"], True),
        ("download the archive.org mirror", [sys.executable, "-u", "fetch_archive.py",
                                             "--list", "archive_corpus.txt", "--out", "corpus"], False),
        ("build the index", [sys.executable, "-u", "build_index.py",
                             "--corpus", "corpus", "--out", INDEX], True),
    ]
    for label, cmd, required in steps:
        print("[bootstrap] %s" % label, flush=True)
        rc = subprocess.call(cmd)
        if rc != 0:
            print("[bootstrap] %s exited %d" % (label, rc), flush=True)
            if required:
                raise SystemExit("cannot start without the index (%s failed)" % label)
    if not (os.path.exists(INDEX) and os.path.getsize(INDEX) > 0):
        raise SystemExit("index is still missing after the build")


_bootstrap_index()
engine = SearchEngine(INDEX)


class Limiter:
    def __init__(self, rate, burst):
        self.rate, self.burst = rate, burst
        self.state = {}
        self.lock = threading.Lock()

    def allow(self, key):
        now = time.monotonic()
        with self.lock:
            tokens, last = self.state.get(key, (self.burst, now))
            tokens = min(self.burst, tokens + (now - last) * self.rate)
            if tokens < 1.0:
                self.state[key] = (tokens, now)
                return False, (1.0 - tokens) / self.rate
            self.state[key] = (tokens - 1.0, now)
            if len(self.state) > 50000:
                self.state.clear()
            return True, 0.0


limiter = Limiter(RATE_PER_SEC, BURST)


class DailyCap:
    """Whole-service ceiling so one IP (or a botnet) cannot drain the box."""

    def __init__(self, cap):
        self.cap = cap
        self.count = 0
        self.day = time.strftime("%Y-%m-%d")
        self.lock = threading.Lock()

    def allow(self):
        with self.lock:
            today = time.strftime("%Y-%m-%d")
            if today != self.day:
                self.day, self.count = today, 0
            if self.count >= self.cap:
                return False
            self.count += 1
            return True


cap = DailyCap(DAILY_CAP)


class Handler(BaseHTTPRequestHandler):
    server_version = "sakinah-search/1.0"

    def _send(self, code, payload, extra_headers=None):
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        for k, v in (extra_headers or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body)

    def _client(self):
        return self.headers.get("X-Forwarded-For", self.client_address[0]).split(",")[0].strip()

    @staticmethod
    def _mask(ip):
        """Never log a full address: 203.0.113.45 -> 203.0.113.x"""
        if ":" in ip:
            return ":".join(ip.split(":")[:4]) + ":x"
        parts = ip.split(".")
        return ".".join(parts[:3] + ["x"]) if len(parts) == 4 else "x"

    def do_GET(self):
        url = urlparse(self.path)
        if url.path == "/health":
            return self._send(200, {"ok": True, "passages": engine.n_docs,
                                    "served_today": cap.count})
        if url.path != "/search":
            return self._send(404, {"error": "not found"})
        params = parse_qs(url.query)
        q = (params.get("q") or params.get("query") or [""])[0]
        try:
            limit = min(int((params.get("limit") or ["5"])[0]), 10)
        except ValueError:
            limit = 5
        return self._search(q, limit)

    def do_POST(self):
        if urlparse(self.path).path != "/search":
            return self._send(404, {"error": "not found"})
        length = int(self.headers.get("Content-Length") or 0)
        if length > 4096:
            return self._send(413, {"error": "body too large"})
        try:
            payload = json.loads(self.rfile.read(length) or b"{}")
        except ValueError:
            return self._send(400, {"error": "invalid json"})
        try:
            limit = min(int(payload.get("limit", 5)), 10)
        except (TypeError, ValueError):
            limit = 5
        return self._search(str(payload.get("q") or payload.get("query") or ""), limit)

    def _search(self, q, limit):
        q = q.strip()
        if not q:
            return self._send(400, {"error": "missing q"})
        if len(q) > MAX_QUERY_CHARS:
            return self._send(400, {"error": "query longer than %d characters" % MAX_QUERY_CHARS})
        ok, wait = limiter.allow(self._client())
        if not ok:
            return self._send(429, {"error": "too_many_requests",
                                    "message": "استنى ثانية وحاول تاني"},
                              {"Retry-After": "%.1f" % wait})
        if not cap.allow():
            return self._send(503, {"error": "daily_cap_reached",
                                    "message": "الخدمة وصلت حدها اليومي، جرّب بكرة"})
        payload = engine.search(q, limit)
        if len(json.dumps(payload, ensure_ascii=False).encode()) > MAX_RESPONSE_BYTES:
            payload["results"] = payload["results"][:3]
        return self._send(200, payload)

    def log_message(self, fmt, *args):
        sys.stderr.write("%s %s\n" % (self._mask(self._client()), fmt % args))


def warmup():
    for q in ("الصلاة", "الزكاة", "الطلاق", "الربا"):
        engine.search(q)


if __name__ == "__main__":
    # 0.0.0.0 is right inside the container; the systemd path pins 127.0.0.1 so
    # the service is never reachable directly from the internet.
    host = os.environ.get("SAKINA_HOST", "0.0.0.0")
    port = int(os.environ.get("PORT", "8080"))
    warmup()
    print("listening on %s:%d  index=%s  passages=%d" % (host, port, INDEX, engine.n_docs), flush=True)
    # Panel hosts publish no address of their own, so open an outbound tunnel.
    # SAKINA_TUNNEL=0 turns it off (a real VPS with a public IP does not need it).
    if os.environ.get("SAKINA_TUNNEL", "1") == "1":
        try:
            import tunnel
            tunnel.start(port)
        except Exception as exc:
            print("[tunnel] not started: %s" % exc, flush=True)
    ThreadingHTTPServer((host, port), Handler).serve_forever()

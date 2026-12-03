"""Tiny HTTP service: /, /health, /metrics (Prometheus text format). Stdlib only."""
import json
import os
import signal
import socket
import threading
from collections import defaultdict
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

VERSION = os.getenv("VERSION", "dev")
PORT = int(os.getenv("PORT", "8080"))
HOSTNAME = socket.gethostname()
KNOWN_PATHS = {"/", "/health", "/metrics"}

_lock = threading.Lock()
_requests = defaultdict(int)  # (path, status) -> count


def record(path, status):
    # Unknown paths share one label so a scanner can't create unlimited series.
    label = path if path in KNOWN_PATHS else "other"
    with _lock:
        _requests[(label, status)] += 1


def render_metrics():
    lines = [
        "# HELP http_requests_total Total HTTP requests handled.",
        "# TYPE http_requests_total counter",
    ]
    with _lock:
        items = sorted(_requests.items())
    for (path, status), n in items:
        lines.append(f'http_requests_total{{path="{path}",status="{status}"}} {n}')
    lines += [
        "# HELP app_info Static information about this instance.",
        "# TYPE app_info gauge",
        f'app_info{{version="{VERSION}"}} 1',
    ]
    return "\n".join(lines) + "\n"


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = self.path.split("?")[0]
        if path == "/health":
            status, ctype, body = 200, "application/json", json.dumps({"status": "ok"})
        elif path == "/ready":
            status, ctype, body = 200, "application/json", json.dumps({"status": "ready"})
        elif path == "/":
            status, ctype = 200, "application/json"
            body = json.dumps({"version": VERSION, "pod": HOSTNAME})
        elif path == "/metrics":
            record(path, 200)  # count this scrape before rendering it
            status, ctype = 200, "text/plain; version=0.0.4; charset=utf-8"
            body = render_metrics()
            self._send(status, ctype, body)
            return
        else:
            status, ctype, body = 404, "application/json", json.dumps({"error": "not found"})
        record(path, status)
        self._send(status, ctype, body)

    def _send(self, status, ctype, body):
        data = body.encode()
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


if __name__ == "__main__":
    server = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    # As PID 1 in a container Python ignores SIGTERM by default; handle it so
    # pods stop immediately instead of waiting for the 30s kill timeout.
    signal.signal(
        signal.SIGTERM,
        lambda *_: threading.Thread(target=server.shutdown, daemon=True).start(),
    )
    print(f"version={VERSION} listening on :{PORT}", flush=True)
    server.serve_forever()

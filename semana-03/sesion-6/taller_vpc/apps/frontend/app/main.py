import html
import json
import logging
import os
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

LOG = logging.getLogger("frontend")
PORT = int(os.environ.get("PORT", "8080"))
BACKEND_URL = os.environ.get("BACKEND_URL", "http://10.0.2.10:8000")
FAILURE = "No encontré al BK"
TEMPLATE = Path(__file__).resolve().parents[1] / "templates" / "index.html"


def health_url(base):
    trimmed = base.strip().rstrip("/")
    if trimmed.endswith("/health"):
        return trimmed
    return trimmed + "/health"


def probe():
    url = health_url(BACKEND_URL)
    try:
        with urllib.request.urlopen(url, timeout=2) as response:
            raw = response.read(8192)
            status_code = response.status
        payload = json.loads(raw.decode("utf-8"))
        message = str(payload.get("message", "")).strip()
        if status_code != 200 or not message:
            LOG.info("unexpected backend payload from %s", url)
            return "sin conexión", FAILURE
        return "conectado", message
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError, ValueError) as exc:
        LOG.info("backend unreachable at %s (%s)", url, exc.__class__.__name__)
        return "sin conexión", FAILURE


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = self.path.split("?", 1)[0]
        if path not in ("/", "/index.html"):
            self._send(404, b"Not found\n", "text/plain; charset=utf-8")
            return
        try:
            status, message = probe()
            page = TEMPLATE.read_text(encoding="utf-8")
            page = page.replace("{{status}}", html.escape(status, quote=True))
            page = page.replace("{{message}}", html.escape(message, quote=True))
            self._send(200, page.encode("utf-8"), "text/html; charset=utf-8")
        except Exception:
            LOG.exception("failed to render the workshop page")
            self._send(200, (FAILURE + "\n").encode("utf-8"), "text/plain; charset=utf-8")

    def _send(self, status, body, content_type):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, fmt, *args):
        LOG.info("%s - %s", self.address_string(), fmt % args)


def main():
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    server = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    LOG.info("frontend listening on %s", PORT)
    LOG.info("backend target %s", BACKEND_URL)
    server.serve_forever()


if __name__ == "__main__":
    main()

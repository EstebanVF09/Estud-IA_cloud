import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PORT = int(os.environ.get("PORT", "8000"))
PAYLOAD = {
    "status": "ok",
    "message": "Hello from BK!",
}


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = self.path.split("?", 1)[0]
        if path != "/health":
            body = b'{"status":"not_found"}\n'
            self._send(404, body, "application/json")
            return
        body = (json.dumps(PAYLOAD, indent=2) + "\n").encode("utf-8")
        self._send(200, body, "application/json")

    def _send(self, status, body, content_type):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, fmt, *args):
        print("%s - %s" % (self.address_string(), fmt % args), flush=True)


def main():
    server = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    print(f"backend listening on {PORT}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()

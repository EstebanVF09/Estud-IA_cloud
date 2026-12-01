import configparser
import html
import json
import logging
import os
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import boto3
import urllib3
from botocore.config import Config
from botocore.exceptions import BotoCoreError, ClientError

urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)

LOG = logging.getLogger("frontend")
PORT = int(os.environ.get("PORT", "8080"))
BACKEND_URL = os.environ.get("BACKEND_URL", "http://backend:8000")
BACKEND_PORT = int(os.environ.get("BACKEND_PORT", "8000"))
AWS_ENDPOINT_URL = os.environ.get("AWS_ENDPOINT_URL", "https://emulator:9297")
AWS_REGION = os.environ.get("AWS_REGION", "us-east-1")
CREDENTIALS_FILE = os.environ.get(
    "AWS_SHARED_CREDENTIALS_FILE",
    "/home/emulator/.aws/emulator/9297/emulator_credentials",
)
FRONTEND_SG_NAME = os.environ.get("FRONTEND_SG_NAME", "frontend-sg")
BACKEND_SG_NAME = os.environ.get("BACKEND_SG_NAME", "backend-sg")
FAILURE = "No encontré al BK"
TEMPLATE = Path(__file__).resolve().parents[1] / "templates" / "index.html"


def health_url(base):
    trimmed = base.strip().rstrip("/")
    if trimmed.endswith("/health"):
        return trimmed
    return trimmed + "/health"


def load_credentials():
    parser = configparser.ConfigParser()
    read = parser.read(CREDENTIALS_FILE)
    if not read or not parser.has_section("default"):
        raise OSError("emulator credentials are not available")
    return (
        parser.get("default", "aws_access_key_id"),
        parser.get("default", "aws_secret_access_key"),
    )


def permission_allows(permission, frontend_group_id, port):
    pairs = permission.get("UserIdGroupPairs") or []
    if not any(pair.get("GroupId") == frontend_group_id for pair in pairs):
        return False
    protocol = str(permission.get("IpProtocol", ""))
    if protocol == "-1":
        return True
    if protocol not in ("tcp", "6"):
        return False
    start = permission.get("FromPort")
    end = permission.get("ToPort")
    if start is None or end is None:
        return False
    return int(start) <= port <= int(end)


def security_group_allows():
    """The emulator does not filter container packets. The page reads the rule."""
    access_key, secret_key = load_credentials()
    client = boto3.client(
        "ec2",
        region_name=AWS_REGION,
        endpoint_url=AWS_ENDPOINT_URL,
        aws_access_key_id=access_key,
        aws_secret_access_key=secret_key,
        verify=False,
        config=Config(connect_timeout=2, read_timeout=2, retries={"max_attempts": 1}),
    )
    described = client.describe_security_groups(
        Filters=[{"Name": "group-name", "Values": [FRONTEND_SG_NAME, BACKEND_SG_NAME]}]
    )
    groups = {group["GroupName"]: group for group in described["SecurityGroups"]}
    frontend = groups.get(FRONTEND_SG_NAME)
    backend = groups.get(BACKEND_SG_NAME)
    if not frontend or not backend:
        return False
    frontend_group_id = frontend["GroupId"]
    return any(
        permission_allows(permission, frontend_group_id, BACKEND_PORT)
        for permission in backend.get("IpPermissions") or []
    )


def probe_backend():
    url = health_url(BACKEND_URL)
    with urllib.request.urlopen(url, timeout=2) as response:
        raw = response.read(8192)
        status_code = response.status
    payload = json.loads(raw.decode("utf-8"))
    message = str(payload.get("message", "")).strip()
    if status_code != 200 or not message:
        LOG.info("unexpected backend payload from %s", url)
        return "sin conexión", FAILURE
    return "conectado", message


def probe():
    try:
        allowed = security_group_allows()
    except (OSError, BotoCoreError, ClientError, ValueError) as exc:
        LOG.info("security group check failed (%s)", exc.__class__.__name__)
        return "sin conexión", FAILURE
    if not allowed:
        LOG.info("backend-sg does not allow %s on tcp %s", FRONTEND_SG_NAME, BACKEND_PORT)
        return "sin conexión", FAILURE
    try:
        return probe_backend()
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError, ValueError) as exc:
        LOG.info("backend unreachable at %s (%s)", health_url(BACKEND_URL), exc.__class__.__name__)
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
    logging.getLogger("botocore").setLevel(logging.WARNING)
    logging.getLogger("urllib3").setLevel(logging.WARNING)
    server = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    LOG.info("frontend listening on %s", PORT)
    LOG.info("backend target %s", BACKEND_URL)
    server.serve_forever()


if __name__ == "__main__":
    main()

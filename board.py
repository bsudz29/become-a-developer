#!/usr/bin/env python3
"""Tiny stdlib-only local server for board.html.

Serves the Kanban dashboard on localhost and reads/writes ONLY the four
status markdown files in this repository: ideas.md, planned.md, testing.md,
and done.md.

Usage:
    python3 board.py        # macOS / Linux
    python board.py         # Windows
"""

from __future__ import annotations

import json
import os
import sys
import tempfile
import threading
import webbrowser
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

ROOT_DIR = Path(__file__).resolve().parent
BOARD_HTML = ROOT_DIR / "board.html"

ALLOWED_FILES: dict[str, Path] = {
    "ideas": ROOT_DIR / "ideas.md",
    "planned": ROOT_DIR / "planned.md",
    "testing": ROOT_DIR / "testing.md",
    "done": ROOT_DIR / "done.md",
}

DEFAULT_PORT = 8765
MAX_BODY_BYTES = 1_000_000


def get_mtime(path: Path) -> float:
    try:
        return path.stat().st_mtime
    except FileNotFoundError:
        return 0.0


def read_board_payload() -> dict[str, object]:
    files: dict[str, dict[str, object]] = {}
    for key, path in ALLOWED_FILES.items():
        if path.exists():
            content = path.read_text(encoding="utf-8").replace("\r\n", "\n")
            mtime = get_mtime(path)
        else:
            content = f"# {key.capitalize()} — Become a Developer\n\n---\n"
            mtime = 0.0
        files[key] = {
            "filename": path.name,
            "content": content,
            "mtime": mtime,
        }
    return {"files": files}


def read_mtimes_payload() -> dict[str, float]:
    return {key: get_mtime(path) for key, path in ALLOWED_FILES.items()}


def write_file_atomic(path: Path, content: str) -> float:
    normalized = content.replace("\r\n", "\n").replace("\r", "\n")
    if not normalized.endswith("\n"):
        normalized += "\n"

    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=str(ROOT_DIR))
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as handle:
            handle.write(normalized)
        os.replace(tmp_name, path)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise
    return get_mtime(path)


class BoardHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: object) -> None:
        # Keep terminal output quiet unless there is an error
        return

    def send_json(self, payload: object, status: int = HTTPStatus.OK) -> None:
        data = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def send_html(self, path: Path) -> None:
        if not path.exists():
            self.send_json({"error": f"Missing {path.name}"}, HTTPStatus.NOT_FOUND)
            return
        data = path.read_bytes()
        self.send_response(HTTPStatus.OK)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self) -> None:
        route = urlparse(self.path).path
        if route in ("/", "/board.html"):
            self.send_html(BOARD_HTML)
        elif route == "/api/board":
            self.send_json(read_board_payload())
        elif route == "/api/mtimes":
            self.send_json(read_mtimes_payload())
        else:
            self.send_json({"error": "Not found"}, HTTPStatus.NOT_FOUND)

    def do_PUT(self) -> None:
        route = urlparse(self.path).path
        prefix = "/api/board/"
        if not route.startswith(prefix):
            self.send_json({"error": "Not found"}, HTTPStatus.NOT_FOUND)
            return

        key = route[len(prefix):]
        path = ALLOWED_FILES.get(key)
        if path is None:
            self.send_json({"error": f"Unknown board file: {key}"}, HTTPStatus.BAD_REQUEST)
            return

        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            self.send_json({"error": "Invalid Content-Length"}, HTTPStatus.BAD_REQUEST)
            return

        if length <= 0 or length > MAX_BODY_BYTES:
            self.send_json({"error": "Invalid payload size"}, HTTPStatus.BAD_REQUEST)
            return

        try:
            raw = self.rfile.read(length).decode("utf-8")
            body = json.loads(raw)
        except (UnicodeDecodeError, json.JSONDecodeError):
            self.send_json({"error": "Invalid JSON body"}, HTTPStatus.BAD_REQUEST)
            return

        content = body.get("content")
        if not isinstance(content, str):
            self.send_json({"error": "Missing string field 'content'"}, HTTPStatus.BAD_REQUEST)
            return

        mtime = write_file_atomic(path, content)
        self.send_json({"ok": True, "key": key, "filename": path.name, "mtime": mtime})


def create_server() -> ThreadingHTTPServer:
    port = int(os.environ.get("BOARD_PORT", str(DEFAULT_PORT)))
    try:
        return ThreadingHTTPServer(("127.0.0.1", port), BoardHandler)
    except OSError:
        return ThreadingHTTPServer(("127.0.0.1", 0), BoardHandler)


def main() -> int:
    server = create_server()
    host, port = server.server_address
    url = f"http://{host}:{port}/"
    print(f"Become a Developer Board running at {url}")
    print("Editing: ideas.md, planned.md, testing.md, done.md")
    print("Press Ctrl+C to stop.")

    if os.environ.get("NO_OPEN") != "1":
        threading.Timer(0.3, lambda: webbrowser.open(url)).start()

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    sys.exit(main())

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

import argparse
import hashlib
import hmac
import json
import os
import secrets
import subprocess
import sys
import tempfile
import threading
import time
import webbrowser
from http import HTTPStatus
from http.cookies import SimpleCookie
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

ROOT_DIR = Path(__file__).resolve().parent
BOARD_HTML = ROOT_DIR / "board.html"

ALLOWED_FILES: dict[str, Path] = {
    "ideas": ROOT_DIR / "ideas.md",
    "planned": ROOT_DIR / "planned.md",
    "testing": ROOT_DIR / "testing.md",
    "done": ROOT_DIR / "done.md",
}
MAP_FILE = ROOT_DIR / "map.json"
BOARD_FILENAMES = [path.name for path in ALLOWED_FILES.values()] + [MAP_FILE.name]
GIT_LOCK = threading.Lock()
SYNC_STATE_LOCK = threading.Lock()

DEFAULT_PORT = 8765
MAX_BODY_BYTES = 1_000_000
AUTH_COOKIE_NAME = "board_session"

# Runtime configuration (populated in main())
BOARD_PASSWORD = ""
AUTH_TOKEN = ""
AUTO_SYNC_ENABLED = False
SYNC_DEBOUNCE_SECONDS = 8.0
PULL_INTERVAL_SECONDS = 45.0
LAST_AUTO_SYNC_ERROR = ""
PENDING_SYNC_AT: float | None = None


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


def read_map_payload() -> dict[str, object]:
    if MAP_FILE.exists():
        content = MAP_FILE.read_text(encoding="utf-8").replace("\r\n", "\n")
        mtime = get_mtime(MAP_FILE)
    else:
        default_map = {"width": 400, "height": 280, "gridSize": 5, "notes": "", "items": []}
        content = json.dumps(default_map, indent=2) + "\n"
        mtime = 0.0
    return {"filename": MAP_FILE.name, "content": content, "mtime": mtime}


def read_mtimes_payload() -> dict[str, float]:
    mtimes = {key: get_mtime(path) for key, path in ALLOWED_FILES.items()}
    mtimes["map"] = get_mtime(MAP_FILE)
    return mtimes


def run_git(*args: str, timeout: int = 25) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", *args],
        cwd=str(ROOT_DIR),
        capture_output=True,
        text=True,
        timeout=timeout,
    )


def get_git_status() -> dict[str, object]:
    branch_res = run_git("rev-parse", "--abbrev-ref", "HEAD")
    if branch_res.returncode != 0:
        return {"available": False, "error": "Not a Git repository"}

    branch = branch_res.stdout.strip()
    dirty_res = run_git("status", "--porcelain", "--", *BOARD_FILENAMES)
    dirty_files: list[str] = []
    for line in dirty_res.stdout.splitlines():
        if len(line) >= 4:
            dirty_files.append(line[3:].strip())

    ahead = 0
    behind = 0
    has_upstream = False
    ab_res = run_git("rev-list", "--left-right", "--count", "HEAD...@{u}")
    if ab_res.returncode == 0:
        parts = ab_res.stdout.strip().split()
        if len(parts) == 2:
            has_upstream = True
            ahead = int(parts[0])
            behind = int(parts[1])

    return {
        "available": True,
        "branch": branch,
        "hasUpstream": has_upstream,
        "dirtyFiles": dirty_files,
        "ahead": ahead,
        "behind": behind,
        "autoSync": AUTO_SYNC_ENABLED,
        "lastAutoSyncError": LAST_AUTO_SYNC_ERROR,
    }


def schedule_auto_sync() -> None:
    global PENDING_SYNC_AT
    if not AUTO_SYNC_ENABLED:
        return
    with SYNC_STATE_LOCK:
        PENDING_SYNC_AT = time.monotonic() + SYNC_DEBOUNCE_SECONDS


def auto_sync_worker(stop_event: threading.Event) -> None:
    global PENDING_SYNC_AT, LAST_AUTO_SYNC_ERROR
    next_pull_at = time.monotonic() + PULL_INTERVAL_SECONDS
    while not stop_event.is_set():
        now = time.monotonic()
        should_sync = False
        with SYNC_STATE_LOCK:
            if PENDING_SYNC_AT is not None and now >= PENDING_SYNC_AT:
                PENDING_SYNC_AT = None
                should_sync = True

        if should_sync:
            code, payload = git_sync_board()
            if code == HTTPStatus.OK:
                LAST_AUTO_SYNC_ERROR = ""
                next_pull_at = time.monotonic() + PULL_INTERVAL_SECONDS
            else:
                LAST_AUTO_SYNC_ERROR = str(payload.get("error", "Auto-sync failed"))
                print(f"[auto-sync] {LAST_AUTO_SYNC_ERROR}", flush=True)
        elif now >= next_pull_at:
            next_pull_at = now + PULL_INTERVAL_SECONDS
            # Only pull automatically when none of the 4 board files have pending unsynced edits
            with SYNC_STATE_LOCK:
                has_pending = PENDING_SYNC_AT is not None
            if not has_pending:
                status = get_git_status()
                dirty = status.get("dirtyFiles")
                if status.get("available") and status.get("hasUpstream"):
                    if isinstance(dirty, list) and len(dirty) > 0:
                        code, payload = git_sync_board()
                    else:
                        code, payload = git_pull_board()
                    if code == HTTPStatus.OK:
                        LAST_AUTO_SYNC_ERROR = ""
                    else:
                        LAST_AUTO_SYNC_ERROR = str(payload.get("error", "Auto-pull failed"))
                        print(f"[auto-pull] {LAST_AUTO_SYNC_ERROR}", flush=True)

        stop_event.wait(1.0)


LOGIN_PAGE_HTML = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1" />
<title>Sign in — Planning Board</title>
<style>
  * { box-sizing: border-box; }
  body {
    margin: 0; min-height: 100vh; display: grid; place-items: center;
    background: #121418; color: #eef0f4;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    padding: 16px;
  }
  form {
    width: 100%; max-width: 340px; background: #191c22;
    border: 1px solid #313744; border-radius: 12px; padding: 24px;
    display: flex; flex-direction: column; gap: 12px;
    box-shadow: 0 20px 60px rgba(0,0,0,0.45);
  }
  h1 { font-size: 17px; margin: 0; }
  p { margin: 0; font-size: 13px; color: #98a2b3; }
  input {
    width: 100%; padding: 10px 12px; border-radius: 8px;
    border: 1px solid #313744; background: #121418; color: #eef0f4; font-size: 14px;
  }
  input:focus { outline: none; border-color: #60a5fa; }
  button {
    padding: 10px 12px; border-radius: 8px; border: 1px solid #3b82f6;
    background: #2563eb; color: #fff; font-size: 14px; font-weight: 600; cursor: pointer;
  }
  button:hover { background: #1d4ed8; }
  .err { color: #fca5a5; font-size: 12.5px; }
</style>
</head>
<body>
  <form method="POST" action="/login">
    <h1>Become a Developer — Board</h1>
    <p>Enter the shared board passcode to continue.</p>
    __ERROR__
    <input type="password" name="password" placeholder="Passcode" autofocus required />
    <button type="submit">Unlock Board</button>
  </form>
</body>
</html>
"""


def git_pull_board() -> tuple[int, dict[str, object]]:
    with GIT_LOCK:
        pull_res = run_git("pull", "--rebase", "--autostash")
        if pull_res.returncode != 0:
            run_git("rebase", "--abort")
            detail = (pull_res.stderr or pull_res.stdout).strip() or "git pull failed"
            return HTTPStatus.CONFLICT, {"ok": False, "error": detail, "status": get_git_status()}

        msg = pull_res.stdout.strip()
        summary = "Already up to date" if "Already up to date" in msg else "Pulled latest updates"
        return HTTPStatus.OK, {
            "ok": True,
            "message": summary,
            "status": get_git_status(),
            "files": read_board_payload()["files"],
        }


def git_sync_board() -> tuple[int, dict[str, object]]:
    with GIT_LOCK:
        status_before = get_git_status()
        if not status_before.get("available"):
            return HTTPStatus.BAD_REQUEST, {"ok": False, "error": "Not a Git repository", "status": status_before}

        committed = False
        dirty_files = status_before.get("dirtyFiles")
        if isinstance(dirty_files, list) and len(dirty_files) > 0:
            add_res = run_git("add", "--", *BOARD_FILENAMES)
            if add_res.returncode != 0:
                detail = (add_res.stderr or add_res.stdout).strip() or "git add failed"
                return HTTPStatus.INTERNAL_SERVER_ERROR, {"ok": False, "error": detail, "status": get_git_status()}

            # Commit only the 4 planning board files via pathspec so other staged changes stay untouched
            file_list = ", ".join(dirty_files)
            commit_msg = f"Update planning board ({file_list})"
            commit_res = run_git("commit", "-m", commit_msg, "--", *BOARD_FILENAMES)
            if commit_res.returncode != 0:
                detail = (commit_res.stderr or commit_res.stdout).strip() or "git commit failed"
                return HTTPStatus.INTERNAL_SERVER_ERROR, {"ok": False, "error": detail, "status": get_git_status()}
            committed = True

        pulled = False
        if status_before.get("hasUpstream"):
            pull_res = run_git("pull", "--rebase", "--autostash")
            if pull_res.returncode != 0:
                run_git("rebase", "--abort")
                detail = (pull_res.stderr or pull_res.stdout).strip() or "Pull conflict — resolve manually in Git"
                return HTTPStatus.CONFLICT, {"ok": False, "error": detail, "status": get_git_status()}
            pulled = "Already up to date" not in pull_res.stdout

        pushed = False
        mid_status = get_git_status()
        ahead = mid_status.get("ahead", 0)
        if committed or (isinstance(ahead, int) and ahead > 0):
            push_res = run_git("push")
            if push_res.returncode != 0:
                detail = (push_res.stderr or push_res.stdout).strip() or "git push failed"
                return HTTPStatus.INTERNAL_SERVER_ERROR, {"ok": False, "error": detail, "status": get_git_status()}
            pushed = True

        if pushed and pulled:
            summary = "Pulled updates, committed & pushed"
        elif pushed:
            summary = "Synced & pushed to GitHub"
        elif pulled:
            summary = "Pulled latest updates"
        else:
            summary = "Already up to date"

        return HTTPStatus.OK, {
            "ok": True,
            "message": summary,
            "committed": committed,
            "pulled": pulled,
            "pushed": pushed,
            "status": get_git_status(),
            "files": read_board_payload()["files"],
        }


def write_file_atomic(path: Path, content: str) -> float:
    normalized = content.replace("\r\n", "\n").replace("\r", "\n")
    if not normalized.endswith("\n"):
        normalized += "\n"

    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=str(ROOT_DIR))
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as handle:
            handle.write(normalized)
        os.chmod(tmp_name, 0o644)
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

    def is_authenticated(self) -> bool:
        if not BOARD_PASSWORD:
            return True
        cookie_header = self.headers.get("Cookie", "")
        if not cookie_header:
            return False
        cookie = SimpleCookie()
        try:
            cookie.load(cookie_header)
        except Exception:
            return False
        morsel = cookie.get(AUTH_COOKIE_NAME)
        if morsel is None:
            return False
        return hmac.compare_digest(morsel.value, AUTH_TOKEN)

    def send_login_page(self, error: str = "", status: int = HTTPStatus.OK) -> None:
        err_html = f'<div class="err">{error}</div>' if error else ""
        data = LOGIN_PAGE_HTML.replace("__ERROR__", err_html).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def require_auth(self, is_api: bool) -> bool:
        if self.is_authenticated():
            return True
        if is_api:
            self.send_json({"error": "Authentication required"}, HTTPStatus.UNAUTHORIZED)
        else:
            self.send_login_page(status=HTTPStatus.UNAUTHORIZED)
        return False

    def handle_login(self) -> None:
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            self.send_login_page("Invalid request", HTTPStatus.BAD_REQUEST)
            return
        if length <= 0 or length > 4096:
            self.send_login_page("Invalid request", HTTPStatus.BAD_REQUEST)
            return
        raw = self.rfile.read(length).decode("utf-8", errors="ignore")
        form = parse_qs(raw)
        submitted = form.get("password", [""])[0]
        if hmac.compare_digest(submitted, BOARD_PASSWORD):
            self.send_response(HTTPStatus.SEE_OTHER)
            self.send_header("Location", "/")
            self.send_header(
                "Set-Cookie",
                f"{AUTH_COOKIE_NAME}={AUTH_TOKEN}; Path=/; HttpOnly; SameSite=Lax; Max-Age=2592000",
            )
            self.end_headers()
            return
        self.send_login_page("Incorrect passcode. Try again.", HTTPStatus.UNAUTHORIZED)

    def do_GET(self) -> None:
        route = urlparse(self.path).path
        if route in ("/", "/board.html"):
            if not self.require_auth(is_api=False):
                return
            self.send_html(BOARD_HTML)
        elif route == "/api/board":
            if not self.require_auth(is_api=True):
                return
            self.send_json(read_board_payload())
        elif route == "/api/map":
            if not self.require_auth(is_api=True):
                return
            self.send_json(read_map_payload())
        elif route == "/api/mtimes":
            if not self.require_auth(is_api=True):
                return
            self.send_json(read_mtimes_payload())
        elif route == "/api/git-status":
            if not self.require_auth(is_api=True):
                return
            self.send_json(get_git_status())
        else:
            self.send_json({"error": "Not found"}, HTTPStatus.NOT_FOUND)

    def do_POST(self) -> None:
        route = urlparse(self.path).path
        if route == "/login":
            self.handle_login()
            return
        if route == "/logout":
            self.send_response(HTTPStatus.SEE_OTHER)
            self.send_header("Location", "/")
            self.send_header("Set-Cookie", f"{AUTH_COOKIE_NAME}=; Path=/; HttpOnly; SameSite=Lax; Max-Age=0")
            self.end_headers()
            return
        if not self.require_auth(is_api=True):
            return
        if route == "/api/git-sync":
            status, payload = git_sync_board()
            self.send_json(payload, status)
        elif route == "/api/git-pull":
            status, payload = git_pull_board()
            self.send_json(payload, status)
        else:
            self.send_json({"error": "Not found"}, HTTPStatus.NOT_FOUND)

    def do_PUT(self) -> None:
        if not self.require_auth(is_api=True):
            return
        route = urlparse(self.path).path
        if route == "/api/map":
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
                content = body.get("content")
                if not isinstance(content, str):
                    raise ValueError("Missing string field 'content'")
                # Validate JSON before writing so map.json can never be corrupted
                parsed = json.loads(content)
                if not isinstance(parsed, dict) or not isinstance(parsed.get("items"), list):
                    raise ValueError("map.json must be an object with an 'items' array")
                pretty = json.dumps(parsed, indent=2) + "\n"
            except (UnicodeDecodeError, json.JSONDecodeError, ValueError) as exc:
                self.send_json({"error": str(exc)}, HTTPStatus.BAD_REQUEST)
                return
            mtime = write_file_atomic(MAP_FILE, pretty)
            schedule_auto_sync()
            self.send_json({"ok": True, "filename": MAP_FILE.name, "mtime": mtime})
            return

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
        schedule_auto_sync()
        self.send_json({"ok": True, "key": key, "filename": path.name, "mtime": mtime})


def create_server(port: int) -> ThreadingHTTPServer:
    try:
        return ThreadingHTTPServer(("127.0.0.1", port), BoardHandler)
    except OSError:
        return ThreadingHTTPServer(("127.0.0.1", 0), BoardHandler)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Local/Pi Kanban server for Become a Developer.")
    parser.add_argument("--port", type=int, default=int(os.environ.get("BOARD_PORT", str(DEFAULT_PORT))))
    parser.add_argument("--no-open", action="store_true", default=os.environ.get("NO_OPEN") == "1")
    parser.add_argument("--auto-sync", action="store_true", default=os.environ.get("BOARD_AUTO_SYNC") == "1")
    parser.add_argument("--sync-debounce", type=float, default=float(os.environ.get("BOARD_SYNC_DEBOUNCE", "8")))
    parser.add_argument("--pull-interval", type=float, default=float(os.environ.get("BOARD_PULL_INTERVAL", "45")))
    return parser.parse_args()


def main() -> int:
    global BOARD_PASSWORD, AUTH_TOKEN, AUTO_SYNC_ENABLED, SYNC_DEBOUNCE_SECONDS, PULL_INTERVAL_SECONDS
    args = parse_args()

    BOARD_PASSWORD = os.environ.get("BOARD_PASSWORD", "")
    if BOARD_PASSWORD:
        secret = secrets.token_bytes(32)
        # Derive a stable session token per server lifetime; restarting rotates tokens if needed
        AUTH_TOKEN = hmac.new(secret, BOARD_PASSWORD.encode("utf-8"), hashlib.sha256).hexdigest()

    AUTO_SYNC_ENABLED = bool(args.auto_sync)
    SYNC_DEBOUNCE_SECONDS = max(2.0, float(args.sync_debounce))
    PULL_INTERVAL_SECONDS = max(10.0, float(args.pull_interval))

    stop_event = threading.Event()
    if AUTO_SYNC_ENABLED:
        worker = threading.Thread(target=auto_sync_worker, args=(stop_event,), daemon=True)
        worker.start()

    server = create_server(args.port)
    host, port = server.server_address
    url = f"http://{host}:{port}/"
    print(f"Become a Developer Board running at {url}", flush=True)
    print("Editing: ideas.md, planned.md, testing.md, done.md, map.json", flush=True)
    print(f"Auth: {'passcode enabled' if BOARD_PASSWORD else 'local (no passcode)'}", flush=True)
    print(
        f"Auto-sync: {'ON (debounce ' + str(int(SYNC_DEBOUNCE_SECONDS)) + 's, pull ' + str(int(PULL_INTERVAL_SECONDS)) + 's)' if AUTO_SYNC_ENABLED else 'OFF (manual Sync button)'}",
        flush=True,
    )
    print("Press Ctrl+C to stop.", flush=True)

    if not args.no_open:
        threading.Timer(0.3, lambda: webbrowser.open(url)).start()

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")
    finally:
        stop_event.set()
        server.server_close()
    return 0


if __name__ == "__main__":
    sys.exit(main())

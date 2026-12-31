#!/usr/bin/env python3
"""Watch dev-board-tunnel.service logs and post new trycloudflare.com URLs to Discord.

Reads secrets from environment variables (never hardcode them in Git):
    DISCORD_WEBHOOK_URL   (required)
    BOARD_PASSWORD        (optional — included below the URL when set)
    TUNNEL_SERVICE        (optional, default: dev-board-tunnel.service)
    POLL_INTERVAL         (optional seconds, default: 10)
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request

URL_PATTERN = re.compile(r"https://[a-zA-Z0-9-]+\.trycloudflare\.com")


def post_discord(webhook_url: str, tunnel_url: str, board_password: str) -> None:
    lines = ["**New URL**", tunnel_url]
    if board_password:
        lines.append(f"Password: `{board_password}`")

    payload = json.dumps({"content": "\n".join(lines)}).encode("utf-8")
    req = urllib.request.Request(
        webhook_url,
        data=payload,
        # Custom User-Agent avoids Discord's default urllib 403 block
        headers={
            "Content-Type": "application/json",
            "User-Agent": "DevBoardNotifier/1.0",
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=10) as resp:
        resp.read()


def get_latest_tunnel_url(service_name: str) -> str | None:
    res = subprocess.run(
        ["journalctl", "-u", service_name, "-n", "50", "--no-pager"],
        capture_output=True,
        text=True,
        timeout=10,
    )
    if res.returncode != 0:
        return None
    matches = URL_PATTERN.findall(res.stdout)
    return matches[-1] if matches else None


def main() -> int:
    webhook_url = os.environ.get("DISCORD_WEBHOOK_URL", "").strip()
    if not webhook_url:
        print("Error: DISCORD_WEBHOOK_URL is not set.", file=sys.stderr, flush=True)
        return 1

    board_password = os.environ.get("BOARD_PASSWORD", "")
    service_name = os.environ.get("TUNNEL_SERVICE", "dev-board-tunnel.service").strip()
    poll_interval = max(3.0, float(os.environ.get("POLL_INTERVAL", "10")))

    print(f"Watching {service_name} for new trycloudflare.com URLs...", flush=True)
    last_url: str | None = None

    while True:
        try:
            current_url = get_latest_tunnel_url(service_name)
            if current_url and current_url != last_url:
                post_discord(webhook_url, current_url, board_password)
                last_url = current_url
                print(f"Posted new URL to Discord: {current_url}", flush=True)
        except (urllib.error.URLError, subprocess.SubprocessError, OSError) as exc:
            print(f"Notifier retry scheduled ({exc})", flush=True)

        time.sleep(poll_interval)


if __name__ == "__main__":
    sys.exit(main())

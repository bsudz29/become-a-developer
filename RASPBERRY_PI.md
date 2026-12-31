# Raspberry Pi 24/7 Board Setup (No Domain / No Tailscale)

Run `board.py` around the clock on a Raspberry Pi with automatic GitHub syncing, and share a private HTTPS link with your collaborator using a free **Cloudflare Quick Tunnel** (`trycloudflare.com`) + the built-in **passcode gate**.

> **Why passcode?** Free `trycloudflare.com` quick tunnels do not include Cloudflare Access login screens. Setting `BOARD_PASSWORD` enables `board.py`'s built-in session-cookie login screen so nobody without the passcode can view or edit your board (or trigger `git push`).

---

## 1. Clone the repo on the Raspberry Pi

Use a dedicated **GitHub SSH deploy key** (with write access) or a fine-grained Personal Access Token scoped **only** to `bsudz29/become-a-developer`:

```bash
sudo apt update && sudo apt install -y git python3
cd ~
git clone https://github.com/bsudz29/become-a-developer.git
cd become-a-developer

# Set commit identity for automatic board syncs
git config user.name "Board Bot"
git config user.email "board-bot@users.noreply.github.com"

# Store credentials once so auto-sync can push unattended (if using HTTPS + token)
git config credential.helper store
git pull   # enter your GitHub username + fine-grained token once
```

*(If using an SSH deploy key, clone with `git@github.com:bsudz29/become-a-developer.git` instead — no token helper needed.)*

---

## 2. Run `board.py` as a 24/7 `systemd` service

Create `/etc/systemd/system/dev-board.service` (replace `pi` and `/home/pi` if your username differs, and pick a strong passcode):

```bash
sudo tee /etc/systemd/system/dev-board.service > /dev/null <<'EOF'
[Unit]
Description=Become a Developer Kanban Board
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=pi
WorkingDirectory=/home/pi/become-a-developer
Environment=BOARD_PASSWORD=change-this-to-a-strong-passcode
Environment=BOARD_AUTO_SYNC=1
Environment=BOARD_PORT=8765
Environment=NO_OPEN=1
ExecStart=/usr/bin/python3 /home/pi/become-a-developer/board.py --auto-sync --no-open
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now dev-board.service
sudo systemctl status dev-board.service
```

What `--auto-sync` does:
- Waits **8 seconds** after the last card edit/move, then commits **only** `ideas.md`, `planned.md`, `testing.md`, and `done.md`, runs `git pull --rebase --autostash`, and pushes to GitHub.
- Checks GitHub every **45 seconds** so changes made by you or your AI on Mac/Windows appear on the Pi board automatically.
- Leaves `board.py` bound strictly to `127.0.0.1:8765` (nothing outside the Pi can bypass the tunnel).

*(Optional tuning flags: `--sync-debounce 8 --pull-interval 45`.)*

---

## 3. Install `cloudflared` for a free Quick Tunnel (no port forwarding)

On **64-bit Raspberry Pi OS (`arm64`)**:

```bash
curl -L https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-arm64.deb -o /tmp/cloudflared.deb
sudo dpkg -i /tmp/cloudflared.deb
rm /tmp/cloudflared.deb
```

*(For 32-bit Raspberry Pi OS, use `cloudflared-linux-arm.deb` instead.)*

Create `/etc/systemd/system/dev-board-tunnel.service`:

```bash
sudo tee /etc/systemd/system/dev-board-tunnel.service > /dev/null <<'EOF'
[Unit]
Description=Cloudflare Quick Tunnel for Dev Board
After=network-online.target dev-board.service
Wants=network-online.target

[Service]
Type=simple
User=pi
ExecStart=/usr/local/bin/cloudflared tunnel --no-autoupdate --url http://127.0.0.1:8765
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now dev-board-tunnel.service
```

*(If `which cloudflared` prints `/usr/bin/cloudflared`, use that path in `ExecStart`.)*

---

## 4. Get the current shareable URL

Because quick tunnels do not use a permanent domain, Cloudflare assigns a random `https://*.trycloudflare.com` URL whenever the tunnel restarts. Grab it anytime with:

```bash
sudo journalctl -u dev-board-tunnel.service -n 50 --no-pager | grep -oE 'https://[a-zA-Z0-9-]+\.trycloudflare\.com' | tail -n 1
```

Share that HTTPS link + your `BOARD_PASSWORD` with your friend. They open it in Chrome (or on their phone), unlock once, and stay signed in for 30 days via an `HttpOnly` cookie — **no Tailscale, no VPN, no Python required on their computer**.

---

## 5. Optional: Auto-post new URLs + password to a private Discord channel

1. In your private Discord channel: **Channel Settings → Integrations → Webhooks → New Webhook → Copy Webhook URL**.
2. Create `/etc/systemd/system/dev-board-notifier.service` (keep your real webhook URL and password only in this local file, never in Git):

```bash
sudo tee /etc/systemd/system/dev-board-notifier.service > /dev/null <<'EOF'
[Unit]
Description=Discord Notifier for Dev Board Tunnel URL
After=network-online.target dev-board-tunnel.service
Wants=network-online.target

[Service]
Type=simple
User=pi
SupplementaryGroups=systemd-journal
Environment=DISCORD_WEBHOOK_URL=https://discord.com/api/webhooks/REPLACE_ME
Environment=BOARD_PASSWORD=change-this-to-a-strong-passcode
ExecStart=/usr/bin/python3 /home/pi/become-a-developer/notify_tunnel.py
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now dev-board-notifier.service
```

Whenever `dev-board-tunnel.service` restarts with a new link, it posts:

```text
**New URL**
https://example-words.trycloudflare.com
Password: `your-passcode`
```

*(Omit `Environment=BOARD_PASSWORD=...` if you prefer pinning the password once instead of posting it on every restart.)*

---

## Handy maintenance commands

```bash
# Watch board logs / auto-sync messages
sudo journalctl -u dev-board.service -f

# Rotate passcode: edit BOARD_PASSWORD in /etc/systemd/system/dev-board.service, then:
sudo systemctl daemon-reload && sudo systemctl restart dev-board.service

# Update board.py/board.html on the Pi after pulling new changes
cd ~/become-a-developer && git pull --rebase && sudo systemctl restart dev-board.service

# Stop sharing immediately
sudo systemctl stop dev-board-tunnel.service
```

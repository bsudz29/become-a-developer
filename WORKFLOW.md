# Parallel Workflow — Working Together at the Same Time

A practical day-to-day guide for collaborating on **Become a Developer** across **macOS** and **Windows** using **Roblox Team Create**, **Rojo**, and **GitHub**.

---

## Golden Rules

1. **Both of you stay connected to GitHub and Team Create at all times.**
2. **Only one person connects the Rojo plugin to the shared Team Create place at a time** (the **Rojo Driver**).
3. **Never edit Rojo-managed scripts inside Roblox Studio's script editor.** Rojo will overwrite them on the next sync. Always edit `.luau` files locally and commit them to Git.
4. **Never remove `"$ignoreUnknownInstances": true`** from `default.project.json` — it is what keeps Team Create maps, builds, lighting, and UI safe from Rojo.
5. **Always `git pull` before starting work or connecting Rojo.**

---

## What You Can Do at the Same Time

| Person A | Person B | Safe in Shared Team Create? | How |
| --- | --- | --- | --- |
| Building (map, terrain, 3D, UI, lighting) | Building (map, terrain, 3D, UI, lighting) | **Yes** | Just work in Team Create together. |
| Coding with Rojo connected | Building (map, terrain, 3D, UI, lighting) | **Yes** | Person A drives Rojo; Person B builds in Team Create. |
| Coding (Rojo connected to Team Create) | Coding (editing `.luau` locally, **not** connected to Team Create) | **Yes** | Person B works on a Git branch and tests with `rojo build -o dev.rbxlx` or a private test place. |
| Coding (Rojo connected to Team Create) | Coding (Rojo connected to Team Create) | **No** | Your local `src/` folders will fight and overwrite each other's scripts. Use Scenario 2 below instead. |

---

## Scenario 1: One Codes, One Builds (Default Flow)

**Rojo Driver (coding scripts):**
1. Run `git pull` to get the latest scripts.
2. Confirm in chat that your teammate is **not** connected to Rojo.
3. Run `rojo serve` and click **Connect** in Studio's Rojo plugin (`localhost:34872`).
4. Edit `.luau` files locally and playtest in Team Create.
5. When done: commit and `git push`, click **Disconnect** in Rojo, and message *"Rojo free"*.

**Builder (maps, terrain, 3D models, lighting, UI):**
1. Build freely in Team Create — you do **not** need Rojo connected.
2. Do not edit scripts inside `ReplicatedStorage.Shared`, `ServerScriptService.Server`, or `StarterPlayer.StarterPlayerScripts.Client`.
3. If a UI button or 3D model needs a specific name/tag for a script, agree on the exact name in chat or add it to the other person's to-do list in [`handoff.md`](handoff.md). Current names are in [`references/how-it-works.md`](references/how-it-works.md).

---

## Scenario 2: Both Coding at the Same Time

When both of you want to write and test scripts simultaneously, **split your work onto Git branches** and test outside the shared Team Create place:

### 1. Divide Features (Avoid Editing the Same File)
Pick different areas or modules before starting, for example:
- Person A: `src/server/EconomyService.luau`
- Person B: `src/client/ShopController.luau`
- Coordinate before editing shared files like `default.project.json` or shared types/configs in `src/shared/`.

### 2. Create a Branch Each
```bash
git checkout main
git pull
git checkout -b feature/short-name
```
*(Mac and Windows use the exact same Git commands.)*

### 3. Test Without Fighting Team Create
Either:
- **Local build file (fastest, no extra Roblox place needed):**
  ```bash
  rojo build -o dev.rbxlx
  ```
  Open `dev.rbxlx` in Roblox Studio and playtest. (`*.rbxlx` is already gitignored, so it won't clutter Git.)
- **Private test/staging place (if your code needs your Team Create map/UI):**
  1. In the Team Create place, go to **File → Save to Roblox As...** (or **Download a Copy**) to make a private test place.
  2. Connect `rojo serve` to **your own private test place** instead of the shared Team Create place.

*(If you want, one person can still stay connected to the shared Team Create place while the other tests in `dev.rbxlx` or their private copy.)*

### 4. Push & Merge Back to `main`
```bash
git status
git add <your-files>
git commit -m "Describe your change"
git push -u origin feature/short-name
```
1. Open a Pull Request on GitHub (or merge into `main` together once both changes are ready).
2. Let the **next Rojo Driver** switch to `main`, run `git pull`, connect Rojo to the shared Team Create place, and verify both features work together in the live map.
3. Delete merged branches to stay tidy:
   ```bash
   git checkout main
   git pull
   git branch -d feature/short-name
   ```

> **Tip:** If you are using **GitHub Pull Requests**, wait until a PR merges to `main` before treating it as live in Team Create.

---

## Hand-Off Checklist (Switching the Rojo Driver)

Use a quick ping in chat so you never accidentally collide:

- **Outgoing driver:**
  1. Save all files in your editor.
  2. Commit and `git push`.
  3. Click **Disconnect** in the Rojo Studio plugin.
  4. Send: **"Rojo free — pushed `<commit/branch>`"**.
- **Incoming driver:**
  1. Run `git pull`.
  2. Start `rojo serve` (if not already running).
  3. Click **Connect** in the Rojo Studio plugin.
  4. Send: **"Taking Rojo"**.

---

## Keeping Things Smooth With AI Assistants

- **Planning board:** Say *"add to ideas"* or *"plan a feature"* to update [`ideas.md`](ideas.md) / [`planned.md`](planned.md) (or view all 4 status files visually via `python3 board.py` + `board.html`). Push updates right away so your teammate sees them.
- **Inspiration links:** Paste links, screenshots, or notes for AI to categorize in [`references/README.md`](references/README.md).
- **Rules stay in sync:** Both [`AGENTS.md`](AGENTS.md) and [`CLAUDE.md`](CLAUDE.md) hold the same project rules — update both together when rules change.
- **Before asking AI to edit code:** Pull the latest `main` (or switch to your feature branch) so the AI isn't working off stale files.

---

## Quick Troubleshooting

| Problem | Fix |
| --- | --- |
| **Scripts reverted / disappeared in Studio** | Someone edited a Rojo-managed script in Studio, or two people synced different local `src/` folders. Always edit locally in `.luau` files, `git pull`, and keep one Rojo Driver on Team Create. |
| **Rojo version mismatch error** | Run `rokit install` and `rojo plugin install`, then restart Roblox Studio. (Disable any duplicate marketplace Rojo plugin.) |
| **`Unknown HTTP error: Number of requests exceeded limit`** | Studio hit its concurrent HTTP plugin limit. Close extra Studio windows connected to Rojo, disable conflicting HTTP/sync plugins, wait ~60s, and reconnect. |
| **Git merge conflict on a `.luau` file** | Pull `main` into your branch, keep the intended code from both sides, test in `dev.rbxlx` or Studio, then commit and push. |
| **Whole-file line-ending diffs on Windows/Mac** | `.gitattributes` enforces LF (`* text=auto eol=lf`). Run `git add --renormalize .` only if old CRLF files snuck in; otherwise set `git config core.autocrlf input` (Mac) or `false` (Windows). |
| **Team Create assets missing in `dev.rbxlx`** | `dev.rbxlx` only contains Rojo-managed scripts. Save a private copy of the Team Create place if you need to test code against the real map and UI in parallel. |

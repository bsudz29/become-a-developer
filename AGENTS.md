# Become a Developer — AI Agent Rules

Project rules and workflows for AI coding assistants (Antigravity, Claude Code, Codex) working in this repository. Keep `AGENTS.md` and `CLAUDE.md` in sync.

## Project Overview

This is a collaborative Roblox game project developed across macOS and Windows using:
- **Roblox Team Create** (maps, terrain, lighting, 3D builds, and UI instances)
- **Rojo** (pinned in `rokit.toml`) for one-way script syncing
- **GitHub** for version control and collaboration

---

## Session Start — Role Check

At the beginning of a development session (once per session, unless the user already told you):
1. Ask whether the user is **developing solo** or **developing with 2 people**.
2. **Solo:** Assume **both Builder (Studio / Team Create) and Coder (`src/` / Rojo)** responsibilities, while still following the Team Create safety rules below (never edit Rojo-managed scripts inside Studio).
3. **2 people:** Ask whether this session is the **Builder** (Team Create / Studio MCP — instances, tags, attributes, builds only; never edit or create scripts inside `ReplicatedStorage.Shared`, `ServerScriptService.Server`, or `StarterPlayerScripts.Client`) or the **Coder** (Rojo Driver — `src/` `.luau` scripts, `git pull` before connecting `rojo serve`, `git push` on handoff).
4. Use `handoff.md` to sync Studio ↔ code contracts and queues whenever switching roles or handing off.

---

## Always Commit & Push (Required)

Work that exists only in Team Create or on one computer can be overwritten by the next Rojo sync. **GitHub must always have the latest scripts.**

1. **Before editing or running `rojo serve`:** Run `git status` and `git pull`. If there are uncommitted changes or a conflict, stop and tell the user. Never discard changes to get past it.
2. **After any change to project files (`src/`, docs, or planning board):** Commit the files you changed and run `git push` before saying the task is done. Do this without waiting to be asked. Leave unrelated changes out of the commit and tell the user about them.
3. **Verify the push:** Run `git fetch` and `git status -sb`, and confirm the branch is not ahead of or behind its upstream. If the push fails, say so clearly. Never force-push to fix it.
4. **Never let the board get ahead of the code:** Before moving a card to `testing.md` or `done.md`, confirm its `src/` changes are committed and pushed.
5. **If a managed script was edited in Studio:** Copy the change into the matching `src/` file, then commit and push it before anyone connects Rojo.
6. **Work on `main` by default:** Push small commits that build and keep the current game working. Use a branch only when both developers are coding at once or a change would leave the game broken for a while, and tell the user the branch name.
7. **Before the session ends or Rojo is handed off:** Repeat step 3 and remind the user if anything is still unpushed.

---

## Workflow & Sync Rules

- **One-way sync only:** Local Folder / GitHub → Roblox Studio Team Create via `rojo serve`.
- **Scope of this repo:** Scripts (`src/`), docs, and references only. Do **not** try to manage Studio-built maps, terrain, 3D assets, or UI hierarchies in Rojo.
- **Team Create safety:** **Never remove `"$ignoreUnknownInstances": true`** from `default.project.json` on any top-level service (`Workspace`, `ReplicatedStorage`, `ServerScriptService`, `StarterGui`, `StarterPlayer`, `Lighting`, `SoundService`) or `StarterPlayerScripts`. Do not add hardcoded `Baseplate` parts or `Lighting`/`SoundService` `$properties` that could overwrite Team Create settings.
- **No editing managed scripts in Studio:** Remind developers never to edit Rojo-managed scripts inside Roblox Studio's built-in script editor, because Rojo will overwrite them on the next sync. Always edit `.luau` files locally and commit them to Git.
- **One Rojo driver in Team Create:** Both developers stay connected to GitHub at all times, but only **one** person should connect `rojo serve` to the shared Team Create place at a time so local `src/` folders do not overwrite each other.
  - **Before connecting Rojo:** Always run `git pull` so you have the latest scripts, and confirm your collaborator has disconnected Rojo.
  - **When handing off:** Commit and push (`git push`), disconnect Rojo in Studio, and let your collaborator know Rojo is free.
  - **Working in parallel:** The non-driver can still build maps, terrain, 3D assets, lighting, and UI in Team Create freely, and edit `.luau` scripts locally on a branch (or test against a separate local/dev place via `rojo build -o dev.rbxlx`, which is gitignored).
- **Parallel workflow guide:** Read `WORKFLOW.md` whenever guiding developers on working together simultaneously, switching the Rojo Driver, branching/merging, or troubleshooting sync/Git issues.
- **Agent handoff board:** Read `handoff.md` when asked to check what's next, hand off to the other developer's AI, or sync Studio ↔ code contracts. Update the appropriate queue in `handoff.md`, commit, and `git push` when completing or handing off tasks. Keep it to one screen: exact Studio names, system notes, and long plans go in `references/how-it-works.md`, which you should read by section, only when needed.
- **Toolchain consistency:** Use Rokit (`rokit.toml`) so macOS and Windows collaborators run the same Rojo version.
- **Cross-platform line endings:** `.gitattributes` enforces LF line endings (`* text=auto eol=lf`).

---

## Reference Capture Workflow

When given a TikTok, Instagram, YouTube, or web link (or a screenshot/description) for inspiration:
1. Categorize it under **UI Examples**, **3D Models / Visuals**, or **Gameplay Mechanics**.
2. Log it inside `references/README.md` (or a dedicated file in `references/` if the breakdown is large, linked from `references/README.md`).
3. Include a clear summary and breakdown of the mechanic, UI layout, or visual style, along with concrete implementation ideas/tasks so it can be built later.

---

## Planning Board Workflow (`ideas.md`, `planned.md`, `testing.md`, `done.md`)

Tasks are split by status so agents only read what they need (keeping token usage low). `board.html` + `python3 board.py` provide a local Trello-style Kanban view over these four files.

- **`ideas.md`** — Uncommitted concepts, backlog items, and reference tables (only read when brainstorming or updating the backlog).
- **`planned.md`** — Active queue of tasks ready to build next.
- **`testing.md`** — Built features waiting on playtests, edge-case checks, or tuning.
- **`done.md`** — Archive of finished work (skip during normal turns unless history is needed).

When asked to **"add to ideas"**, **"plan a feature"**, or **"add to game-plan"** (or similar phrasing):
1. Add concise, actionable checkboxes (`- [ ] **Title:** Details`) to the matching status file under one of its category headings:
   - **Core Loop**
   - **UI & UX**
   - **Systems & Mechanics**
   - **Studio & Visuals**
   - **Backlog / Ideas**
   - **Monetization**
2. When moving a card between files (`planned.md` → `testing.md` → `done.md`), use `- [ ]` in `ideas.md`/`planned.md`/`testing.md` and `- [x]` in `done.md`. Preserve any `## Reference Tables` section verbatim.
3. After updating any of the four planning board files, commit only those updated file(s) and run `git push` to the current branch's upstream. Verify the push succeeded and report any failure. Leave unrelated changes out of the commit.

---

## Local Obsidian Resources (Mac-Only)

- A collaborator maintains a local macOS-only Obsidian vault with Roblox game resources outside this repository.
- You may read from that local vault path when explicitly asked to pull ideas, systems, or notes from the user's Obsidian resources (for example, when the path is provided in chat or in a gitignored `*.local.md` file).
- **Never hardcode any local macOS filesystem path into tracked project files, docs, or scripts**, because collaborators on Windows do not have access to it.
- Do not commit local Obsidian configs, symlinks, or raw vault dumps into Git. Distill useful notes into portable markdown inside `ideas.md` (or `planned.md`) or `references/`.

---

## Code Standards & Rojo Layout

- **Strict Luau:** Start every `.luau` file with `--!strict` and annotate types cleanly.
- **Modern Roblox APIs:** Use `task.wait`, `task.spawn`, `task.defer`, and `task.delay` instead of legacy `wait`, `spawn`, or `delay`.
- **Rojo naming conventions:**
  - `*.server.luau` — Server `Script`
  - `*.client.luau` — Client `LocalScript`
  - `*.luau` — `ModuleScript`
- **Directory layout:**
  - `src/shared/` → `ReplicatedStorage.Shared` (shared modules, constants, types, remote definitions/wrappers)
  - `src/server/` → `ServerScriptService.Server` (authoritative server logic, services, data persistence)
  - `src/client/` → `StarterPlayer.StarterPlayerScripts.Client` (client controllers, input, UI logic)

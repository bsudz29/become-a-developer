# Become a Developer — AI Agent Rules

Project rules and workflows for AI coding assistants (Antigravity, Claude Code, Codex) working in this repository. Keep `AGENTS.md` and `CLAUDE.md` in sync.

## Project Overview

This is a collaborative Roblox game project developed across macOS and Windows using:
- **Roblox Team Create** (maps, terrain, lighting, 3D builds, and UI instances)
- **Rojo** (pinned in `rokit.toml`) for one-way script syncing
- **GitHub** for version control and collaboration

---

## Workflow & Sync Rules

- **One-way sync only:** Local Folder / GitHub → Roblox Studio Team Create via `rojo serve`.
- **Scope of this repo:** Scripts (`src/`), docs, and references only. Do **not** try to manage Studio-built maps, terrain, 3D assets, or UI hierarchies in Rojo.
- **Team Create safety:** **Never remove `"$ignoreUnknownInstances": true`** from `default.project.json` on any top-level service (`Workspace`, `ReplicatedStorage`, `ServerScriptService`, `StarterGui`, `StarterPlayer`, `Lighting`, `SoundService`) or `StarterPlayerScripts`. Do not add hardcoded `Baseplate` parts or `Lighting`/`SoundService` `$properties` that could overwrite Team Create settings.
- **No editing managed scripts in Studio:** Remind developers never to edit Rojo-managed scripts inside Roblox Studio's built-in script editor, because Rojo will overwrite them on the next sync. Always edit `.luau` files locally and commit them to Git.
- **Toolchain consistency:** Use Rokit (`rokit.toml`) so macOS and Windows collaborators run the same Rojo version.
- **Cross-platform line endings:** `.gitattributes` enforces LF line endings (`* text=auto eol=lf`).

---

## Reference Capture Workflow

When given a TikTok, Instagram, YouTube, or web link (or a screenshot/description) for inspiration:
1. Categorize it under **UI Examples**, **3D Models / Visuals**, or **Gameplay Mechanics**.
2. Log it inside `references/README.md` (or a dedicated file in `references/` if the breakdown is large, linked from `references/README.md`).
3. Include a clear summary and breakdown of the mechanic, UI layout, or visual style, along with concrete implementation ideas/tasks so it can be built later.

---

## Game Plan Workflow

When asked to **"add to game-plan"** (or similar phrasing):
1. Append well-structured, actionable feature notes into `game-plan.md` under the appropriate category:
   - **Core Loop**
   - **UI & UX**
   - **Systems & Mechanics**
   - **Backlog / Ideas**
2. Keep tasks concise, clear, and implementable (include dependencies or server/client split when relevant).

---

## Local Obsidian Resources (Mac-Only)

- A collaborator maintains a local macOS-only Obsidian vault with Roblox game resources outside this repository.
- You may read from that local vault path when explicitly asked to pull ideas, systems, or notes from the user's Obsidian resources (for example, when the path is provided in chat or in a gitignored `*.local.md` file).
- **Never hardcode any local macOS filesystem path into tracked project files, docs, or scripts**, because collaborators on Windows do not have access to it.
- Do not commit local Obsidian configs, symlinks, or raw vault dumps into Git. Distill useful notes into portable markdown inside `game-plan.md` or `references/`.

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

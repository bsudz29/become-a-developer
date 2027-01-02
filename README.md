# Become a Developer

Collaborative Roblox game project managed with **Roblox Team Create**, **Rojo** (via **Rokit**), and **GitHub**.

This repository tracks **scripts (`src/`), planning docs, and references only**. Maps, terrain, 3D builds, lighting, and UI are created directly inside Roblox Studio Team Create. `default.project.json` sets `"$ignoreUnknownInstances": true` on top-level services so Rojo never deletes or overwrites Team Create work.

## Getting Started

1. Install [Rokit](https://github.com/rojo-rbx/rokit) (macOS or Windows).
2. Inside the repo folder, install the pinned tools:
   ```bash
   rokit install
   ```
3. Start the Rojo sync server:
   ```bash
   rojo serve
   ```
4. Open the Team Create place in Roblox Studio and connect the Rojo plugin to `localhost:34872`.

> **Important:** Do **not** edit Rojo-managed scripts inside Roblox Studio's built-in script editor. Rojo will overwrite them on the next sync. Always edit `.luau` files in this folder and commit changes to Git.

## Collaborating with Rojo + Team Create

Both developers can stay connected to **GitHub** and **Team Create** at the same time, but only **one** person should have the **Rojo plugin connected** to the shared Team Create place at a time:

1. **Before connecting Rojo:** Run `git pull` and confirm your collaborator is disconnected from Rojo.
2. **While connected:** Test and edit scripts locally; your collaborator can still build maps, terrain, and UI in Team Create freely (or write scripts locally / test via `rojo build -o dev.rbxlx`).
3. **Hand-off:** Commit & `git push`, click **Disconnect** in the Rojo plugin, and let your collaborator know Rojo is free.

See [`WORKFLOW.md`](WORKFLOW.md) for full step-by-step guides (including how to both code at the same time using Git branches and `rojo build -o dev.rbxlx`).

## Project Structure

- `src/shared/` → `ReplicatedStorage.Shared`
- `src/server/` → `ServerScriptService.Server`
- `src/client/` → `StarterPlayer.StarterPlayerScripts.Client`
- `WORKFLOW.md` → day-to-day parallel workflow (building & coding together safely)
- `references/` → categorized inspiration links and visual/mechanic breakdowns
- `ideas.md` / `planned.md` / `testing.md` / `done.md` → status-split planning files (run `python3 board.py` for the local Kanban view via `board.html`)
- `handoff.md` → shared Coder ↔ Builder handoff inbox
- `references/how-it-works.md` → Studio names, system notes, and plans
- `AGENTS.md` / `CLAUDE.md` → shared project rules for AI coding assistants

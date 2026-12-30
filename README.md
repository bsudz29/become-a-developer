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

## Project Structure

- `src/shared/` → `ReplicatedStorage.Shared`
- `src/server/` → `ServerScriptService.Server`
- `src/client/` → `StarterPlayer.StarterPlayerScripts.Client`
- `references/` → categorized inspiration links and visual/mechanic breakdowns
- `game-plan.md` → structured feature notes and implementation tasks
- `AGENTS.md` / `CLAUDE.md` → shared project rules for AI coding assistants

# Agent Handoff Board

Shared inbox between the **Coder (Rojo Driver — `src/`)** and the **Builder (Team Create — Studio MCP)**.

Instead of copy-pasting prompts back and forth:
1. Run `git pull` and read this file.
2. Complete tasks in your queue and check them off (`[x]`).
3. Leave any follow-up task or changed Studio name in the other agent's queue.
4. Commit and `git push` `handoff.md` (leave unrelated changes out of the commit).

> **Safety reminder:** Builder/MCP only touches Studio instances, tags, and attributes — **never** edit or create scripts inside `ReplicatedStorage.Shared`, `ServerScriptService.Server`, or `StarterPlayerScripts.Client`.

---

## Current Studio ↔ Code Contract

| Item | Exact Name / Tag / Attribute | Notes |
| --- | --- | --- |
| Starter plot template | `ServerStorage.StarterPlot` (Model) | Pivot centered on floor; contains `Shack`, `Computer`, `Server`, optional `Battery`, `EntranceSpawn`. |
| Plot spawns | `Workspace.PlotSpawns` (Folder) | Anchored, transparent, non-collidable `BasePart` markers (`Plot1`, `Plot2`, ...) facing the doorway direction. |
| Computer monitor | `Computer` → `Screen` (`BasePart`) | Front glass faces the doorway. The bezel and translucent corner crack are separate geometry. |
| Wall power | `StarterPlot.WallSources.PowerSource` | `DeviceType = Outlet`, `DeviceId = wall_power_1`, `IsPowerSource = true`. Power outputs `pwr_1`, `pwr_2`, `pwr_3`. |
| Wall network | `StarterPlot.WallSources.NetworkSource` | `DeviceType = Switch`, `DeviceId = wall_network_1`. Power input `pwr_in`. Ethernet jacks `eth_1`, `eth_2`, `eth_3`. |
| Device models | Attributes: `DeviceId` (`string`), `DeviceType` (`Computer` / `Potato` / `Battery` / `Server` / `Switch` / `Outlet`), optional `SlotCapacity` (`number`) | Server defaults to `4` NPC slots. |
| Wiring ports | Tag: `WiringPort` on `Attachment`; Attributes: `PortId` (`string`), `PortType` (`Power` / `Ethernet`) | Optional starter edge: `PrewiredTo = "deviceId:portId"` and `PrewiredLocked = true` on one end. Leave `Computer` ↔ `Server` Ethernet empty! |
| Store displays | Tag: `StoreDisplay` on display `Part`/`Model`; Attribute: `ItemId` (`string`) | Valid IDs: `starter_server`, `network_switch`, `power_outlet` (from `src/shared/Catalog.luau`). Client auto-adds `ProximityPrompt`. |
| Hardware templates | `ServerStorage.HardwareTemplates` (Folder) | `StarterServer`, `BasicSwitch`, and `SpareOutlet` have bottom-center pivots and local `-Z` fronts. The server and switch jacks face `-Z`. The outlet's sockets face up (`+Y`), with its indicator on the `-Z` edge. |
| Placement bounds | `StarterPlot.PlacementBounds` (`BasePart`, optional) | 10.7 × 6.05 stud walkable floor area inside `StarterPlot`. |

---

## Round 2 — Two-Person Implementation Split (from `game-plan.md` @ `17a8c6a`)

### Coder → Builder Queue (Team Create / MCP)

**Completed in Round 1:**
- [x] `ServerStorage.StarterPlot`, `Workspace.PlotSpawns`, `Computer.Screen`, `Workspace.HardwareStore`, `StoreDisplay` tags, `ServerStorage.HardwareTemplates`, and `PlacementBounds`.

**Completed in Round 2:**
- [x] Added the labeled wall power and network units and recessed amber power and blue Ethernet sockets. The new wall ports start empty. The starter potato and battery power connections still initialize.
- [x] Detailed the server with drive trays, a status strip, and a distinct rear service panel. Updated the potato shape, copper/zinc contacts, clip and curved lead. Refined the monitor frame, keyboard, and translucent corner crack.
- [x] Added plank relief, narrow seams, a crooked roof patch, a repair board, and local doorway, desk, and monitor lights in the starter template.
- [x] Refinished `Workspace.HardwareStore` with clearer glazing, lit display plinths, shelf lighting, and unobstructed aisles. Retained the three `StoreDisplay` tags and catalog IDs.
- [x] Set and verified bottom pivots and local forward direction on all three hardware templates.

### Builder → Coder Queue (`src/` / Rojo)

**Next tasks for Coder (do while Builder upgrades Studio):**
- [ ] **Full-screen PC OS + first-person mouse unlock:** When players interact with the computer (mouse or touch), open a full-screen desktop OS with `Modal = true` so the cursor releases in first person and restores camera lock cleanly on close (`Esc` or `X`). Keep the 3D `Computer.Screen` showing the game title + live active NPC count (`0` when nobody is playing).
- [ ] **Animated obby preview + single `Update Game` button:** Replace **Release Update** and **Upgrade Game** with a clean split screen:
  - **Left:** looping animation of a character running and jumping through the current version of the obby.
  - **Right:** a single **Update Game** button with the current update cost directly below it.
  - Each confirmed update adds a distinct visible feature driven by the server's published `version` (moving platform, new obstacle, checkpoint, small menu detail), keeping earlier additions visible and calling out the newest one. Reuse `HostingService`'s update action and cost (charge once on success; unchanged on failure).
- [ ] **Fix server placement rotation:** Show a directional preview (`FRONT / PORTS` bar + live `0°/90°/180°/270°` angle) and ensure placed models land flush with the floor facing the rotated direction. The live Studio build placed a purchased `StarterServer` flush with the floor at 90° (front points world `-X`). Use the bottom-pivot and `-Z` contracts above when publishing the code.
- [ ] **Plot Layout Edit Mode:** Let players pick up, move, and rotate already-placed equipment (`Server`, `Switch`, `Outlet`) inside plot bounds, safely disconnecting/re-validating attached cables and recalculating capacity on the server.
- [ ] **Dedicated source onboarding:** Use `wall_power_1` and `wall_network_1` with the port IDs listed above. In the live Studio build, `wall_power_1:pwr_1` powered `wall_network_1:pwr_in`, and Ethernet through `wall_network_1:eth_1` and `eth_2` brought the starter server online. Decide how onboarding should introduce this route alongside the existing starter setup.
- [ ] **Cable routing polish:** The direct PC-to-server Ethernet beam visibly crosses the desk edge. Include this run when testing cable routing around furniture.
- [ ] **2-player joint playtest:** After Round 2 builds/code land, verify separate plots, independent store buys, rotation, Edit Mode, full-screen OS + obby update previews, and wiring upgrades on both plots.

---

## Recent Handoff Log

- **Team Create version 15 (Builder):** Saved Round 2 upgrades through Studio MCP. Solo checks covered starter prewires, the wall-source route, store access, and buying and placing a server with a 90° rotation.
- **`17a8c6a` (Builder/Codex):** Finalized `game-plan.md` with animated obby preview + single **Update Game** button driven by published server version.
- **`d09f1d1` (Coder):** Cleaned up `game-plan.md` and logged Round 2 playtest feedback (full-screen PC OS + mouse unlock, rotation fix, Layout Edit Mode, *Build an AI*–style realistic ports/sources, model/shack/lighting/store upgrades).
- **`005f70b` (Builder):** Saved Team Create v12 (`HardwareStore`, `Computer.Screen`, `HardwareTemplates`, `PlacementBounds`).
- **`f74d847` (Coder):** Added `ComputerScreenController` + server-validated `PublishGame`, `ReleaseUpdate`, `UpgradeGame` in `HostingService`.
- **`9bf3fb1` (Coder):** Added `Catalog.luau`, `StoreService.luau`, `PlacementController.luau`, and `WiringService.RegisterDevice`.

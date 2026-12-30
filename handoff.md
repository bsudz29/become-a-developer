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
| Computer monitor | `Computer` → `Screen` (`BasePart`) | Front glass faces doorway; distinct from `MonitorBezel` and crack decal. |
| Device models | Attributes: `DeviceId` (`string`), `DeviceType` (`Computer` / `Potato` / `Battery` / `Server` / `Switch` / `Outlet`), optional `SlotCapacity` (`number`) | Server defaults to `4` NPC slots. |
| Wiring ports | Tag: `WiringPort` on `Attachment`; Attributes: `PortId` (`string`), `PortType` (`Power` / `Ethernet`) | Optional starter edge: `PrewiredTo = "deviceId:portId"` and `PrewiredLocked = true` on one end. Leave `Computer` ↔ `Server` Ethernet empty! |
| Store displays | Tag: `StoreDisplay` on display `Part`/`Model`; Attribute: `ItemId` (`string`) | Valid IDs: `starter_server`, `network_switch`, `power_outlet` (from `src/shared/Catalog.luau`). Client auto-adds `ProximityPrompt`. |
| Hardware templates | `ServerStorage.HardwareTemplates` (Folder) | Models: `StarterServer`, `BasicSwitch`, `SpareOutlet` (with `WiringPort` attachments). Document which local face is FRONT (`+Z` or `-Z`) below! |
| Placement bounds | `StarterPlot.PlacementBounds` (`BasePart`, optional) | 10.7 × 6.05 stud walkable floor area inside `StarterPlot`. |

---

## Round 2 — Two-Person Implementation Split (from `game-plan.md` @ `17a8c6a`)

### Coder → Builder Queue (Team Create / MCP)

**Completed in Round 1:**
- [x] `ServerStorage.StarterPlot`, `Workspace.PlotSpawns`, `Computer.Screen`, `Workspace.HardwareStore`, `StoreDisplay` tags, `ServerStorage.HardwareTemplates`, and `PlacementBounds`.

**Next tasks for Builder (do while Coder works on `src/`):**
- [ ] **Realistic Power & Network Sources ("Build an AI" style):** Add a distinct wall-mounted **Power Source** (breaker/outlet) and **Network Source** (router/modem) inside `StarterPlot`, and upgrade port geometry on devices to recessed physical **Power** sockets (gold/amber) and **RJ45-style Ethernet** jacks (blue) instead of bare abstract ports. Keep existing `WiringPort` tags and `PortId`/`PortType` attributes (note any newly added `DeviceId`/`PortId` names in the Coder queue below).
- [ ] **Model upgrades:** Heavily detail the **Server** (bezel, vents, drive bays, LED strip, clear front vs. rear port panel so rotation is obvious), the **Potato** (organic lumpy multi-part shape, mismatched copper/zinc prongs, clip + curved power cord), and **Computer** (beveled monitor frame, keycap rows, subtle crack decal).
- [ ] **Shack detail & lighting:** Upgrade wood plank relief, narrow gaps, crooked roof patch, mismatched repair board, and Studio **Lighting** (dim moody interior vs. warm doorway light + subtle screen glow).
- [ ] **Hardware Store redesign:** Overhaul `Workspace.HardwareStore` into a clean, well-lit retail shop with realistic shelving, lit display plinths, glass storefront/signage, and clear aisles. Keep `StoreDisplay` tags and `ItemId` attributes (`starter_server`, `network_switch`, `power_outlet`).
- [ ] **Template front & pivot check:** Confirm `StarterServer`, `BasicSwitch`, and `SpareOutlet` in `ServerStorage.HardwareTemplates` have their **pivot on the bottom** and note which local face (`-Z` or `+Z`) is the front/ports side so rotation previews match the real model.

### Builder → Coder Queue (`src/` / Rojo)

**Next tasks for Coder (do while Builder upgrades Studio):**
- [ ] **Full-screen PC OS + first-person mouse unlock:** When players interact with the computer (mouse or touch), open a full-screen desktop OS with `Modal = true` so the cursor releases in first person and restores camera lock cleanly on close (`Esc` or `X`). Keep the 3D `Computer.Screen` showing the game title + live active NPC count (`0` when nobody is playing).
- [ ] **Animated obby preview + single `Update Game` button:** Replace **Release Update** and **Upgrade Game** with a clean split screen:
  - **Left:** looping animation of a character running and jumping through the current version of the obby.
  - **Right:** a single **Update Game** button with the current update cost directly below it.
  - Each confirmed update adds a distinct visible feature driven by the server's published `version` (moving platform, new obstacle, checkpoint, small menu detail), keeping earlier additions visible and calling out the newest one. Reuse `HostingService`'s update action and cost (charge once on success; unchanged on failure).
- [ ] **Fix server placement rotation:** Show a directional preview (`FRONT / PORTS` bar + live `0°/90°/180°/270°` angle) and ensure placed models land flush with the floor facing the rotated direction. *(Local WIP edits started in `PlacementController.luau` + `StoreService.luau`.)*
- [ ] **Plot Layout Edit Mode:** Let players pick up, move, and rotate already-placed equipment (`Server`, `Switch`, `Outlet`) inside plot bounds, safely disconnecting/re-validating attached cables and recalculating capacity on the server.
- [ ] **Support dedicated Power & Network Sources in `WiringService`:** Wire up the new wall **Power Source** / **Network Source** units once the Builder reports their exact `DeviceId`s and `PortId`s.
- [ ] **2-player joint playtest:** After Round 2 builds/code land, verify separate plots, independent store buys, rotation, Edit Mode, full-screen OS + obby update previews, and wiring upgrades on both plots.

---

## Recent Handoff Log

- **`17a8c6a` (Builder/Codex):** Finalized `game-plan.md` with animated obby preview + single **Update Game** button driven by published server version.
- **`d09f1d1` (Coder):** Cleaned up `game-plan.md` and logged Round 2 playtest feedback (full-screen PC OS + mouse unlock, rotation fix, Layout Edit Mode, *Build an AI*–style realistic ports/sources, model/shack/lighting/store upgrades).
- **`005f70b` (Builder):** Saved Team Create v12 (`HardwareStore`, `Computer.Screen`, `HardwareTemplates`, `PlacementBounds`).
- **`f74d847` (Coder):** Added `ComputerScreenController` + server-validated `PublishGame`, `ReleaseUpdate`, `UpgradeGame` in `HostingService`.
- **`9bf3fb1` (Coder):** Added `Catalog.luau`, `StoreService.luau`, `PlacementController.luau`, and `WiringService.RegisterDevice`.

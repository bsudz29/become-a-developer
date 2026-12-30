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
| Computer monitor | `Computer` → `Screen` (`BasePart`) | Interactive `SurfaceGui` mounts here facing the doorway (auto-fallback if unnamed, `Screen` is preferred). |
| Device models | Attributes: `DeviceId` (`string`), `DeviceType` (`Computer` / `Potato` / `Battery` / `Server` / `Switch` / `Outlet`), optional `SlotCapacity` (`number`) | Server defaults to `4` NPC slots. |
| Wiring ports | Tag: `WiringPort` on `Attachment`; Attributes: `PortId` (`string`), `PortType` (`Power` / `Ethernet`) | Optional starter edge: `PrewiredTo = "deviceId:portId"` and `PrewiredLocked = true` on one end. Leave `Computer` ↔ `Server` Ethernet empty! |
| Store displays | Tag: `StoreDisplay` on display `Part`/`Model`; Attribute: `ItemId` (`string`) | Valid IDs: `starter_server`, `network_switch`, `power_outlet` (from `src/shared/Catalog.luau`). Client auto-adds `ProximityPrompt`. |
| Hardware templates | `ServerStorage.HardwareTemplates` (Folder) | Optional Models: `StarterServer`, `BasicSwitch`, `SpareOutlet` (with `WiringPort` attachments). Placeholders spawn until built. |
| Placement bounds | `StarterPlot.PlacementBounds` (`BasePart`, optional) | Anchored, transparent, non-collidable bounds for placing bought gear (falls back to `14×12` around plot pivot). |

---

## Coder → Builder Queue (Team Create / MCP)

- [x] Build `StarterPlot` shack graybox and store in `ServerStorage.StarterPlot` with `Workspace.PlotSpawns`.
- [x] **Computer screen check:** `ServerStorage.StarterPlot.Computer.Screen` faces the doorway. The translucent corner crack and `MonitorBezel` have distinct names so the controller selects the glass.
- [x] **Walk-in hardware store:** `Workspace.HardwareStore` is straight ahead of the starting plots, with seven labeled departments and the starter gear inside the entrance.
- [x] **Store displays:** Each product chassis carries `StoreDisplay` and its catalog `ItemId` (`starter_server`, `network_switch`, or `power_outlet`). The client supplies all three Inspect prompts.
- [x] **Hardware templates:** `ServerStorage.HardwareTemplates` contains `StarterServer`, `BasicSwitch`, and `SpareOutlet` with tagged wiring ports.
- [x] **Placement bounds:** `ServerStorage.StarterPlot.PlacementBounds` defines a 10.7 × 6.05 stud placement area in the open part of the shack floor.

---

## Builder → Coder Queue (`src/` / Rojo)

<!-- Add finished Studio notes, exact part names, bugs spotted in playtests, or new code tasks here. -->

- **Joint playtest:** Verify both players can inspect the store, buy hardware independently, and wire their upgrades on their own plots. The solo test confirmed the `SurfaceGui` mounts on the front of `Computer.Screen`, all three Inspect prompts appear, and a starter server bought with hosting earnings can be carried back and placed flush with the floor with both ports intact.

---

## Recent Handoff Log

- **Team Create version 12 (Builder):** Saved the walk-in store, monitor prep, three hardware templates, and placement bounds using Studio MCP.
- **`f74d847` (Coder):** Added `ComputerScreenController` (interactive `SurfaceGui` on `Computer.Screen` + `Use Computer` zoom prompt), replaced HUD's publish button with a computer prompt, and added server-validated `PublishGame`, `ReleaseUpdate`, and `UpgradeGame` in `HostingService`.
- **`9bf3fb1` (Coder):** Added `Catalog.luau`, `StoreService.luau`, `PlacementController.luau`, and `WiringService.RegisterDevice` for the walk-in hardware store MVP.
- **`6c05acf` (Coder):** Added `EconomyService`, `HostingService`, `StatusHUDController`, and port shape/icon cues (`⚡` square / `E` circle).
- **`08afa41` (Coder):** Added Phase 1 `Types`, `Config`, `Remotes`, `PlotService`, `WiringService`, and `WiringController`.

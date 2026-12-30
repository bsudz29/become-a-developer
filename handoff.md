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
| Starter plot template | `ServerStorage.StarterPlot` (Model) | The starter garage has a 24 × 20 stud floor, 11-stud walls, and a wide roll-up entrance. `Shack`, `Computer`, `Server`, and `EntranceSpawn` retain their names. The car battery is removed. |
| Plot spawns | `Workspace.PlotSpawns` (Folder) | Anchored, transparent, non-collidable `BasePart` markers (`Plot1`, `Plot2`, ...) facing the doorway direction. |
| Computer monitor | `Computer` → `Screen` (`BasePart`) | Local `-Z` front glass faces the doorway. `Computer.MonitorHousing` holds `pwr_in` and `eth_1` on the local `+Z` rear. The potato remains prewired to `pc_1:pwr_in`. |
| Entrance nameplate | `StarterPlot.Shack.EntranceSign.StudioNameSign` | A front-facing `SurfaceGui` displays the plot owner's current studio name. `PlotService` updates the label and the owner's `StudioName` attribute together after text filtering. Names are scoped to the current session. |
| Wall power | `StarterPlot.WallSources.PowerSource` | Grounded duplex and auxiliary socket. `DeviceType = Outlet`, `DeviceId = wall_power_1`, `IsPowerSource = true`. Power outputs `pwr_1`, `pwr_2`, `pwr_3` face into the room. The starter server spawns without power so the player can plug it in. |
| Wall network | `StarterPlot.WallSources.NetworkSource` | `DeviceType = Switch`, `DeviceId = wall_network_1`. Power input `pwr_in`. Ethernet jacks `eth_1`, `eth_2`, `eth_3`. |
| Device models | Attributes: `DeviceId` (`string`), `DeviceType` (`Computer` / `Potato` / `Battery` / `Server` / `Switch` / `Outlet`), optional `SlotCapacity` (`number`) | Server defaults to `4` NPC slots. |
| Wiring ports | Tag: `WiringPort` on `Attachment`; Attributes: `PortId` (`string`), `PortType` (`Power` / `Ethernet`) | Optional starter edge: `PrewiredTo = "deviceId:portId"` and `PrewiredLocked = true` on one end. Leave `Computer` ↔ `Server` Ethernet empty! |
| Store displays | Tag: `StoreDisplay` on display `Part`/`Model`; Attribute: `ItemId` (`string`) | Valid IDs: `starter_server`, `network_switch`, `power_outlet` (from `src/shared/Catalog.luau`). Client auto-adds `ProximityPrompt`. |
| Server faces | `StarterPlot.Server`, `HardwareTemplates.StarterServer` | `FRONT = -Z` (vents and status). `PORTS/REAR = +Z` (`Chassis.pwr_in` and `Chassis.eth_1`). The purchase template retains its bottom-center pivot. |
| Other hardware templates | `ServerStorage.HardwareTemplates` (Folder) | `BasicSwitch` and `SpareOutlet` have bottom-center pivots. Switch front and jacks face `-Z`. Outlet sockets face up (`+Y`), with its indicator on the `-Z` edge. |
| Placement bounds | `StarterPlot.PlacementBounds` (`BasePart`, optional) | 21 × 13.2 stud clear floor area, centered at local `X = 0`, `Z = -1.6`. The rear workbench and doorway spawn sit outside it. |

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

**Completed in Round 2.1:**
- [x] **Hardware store lighting and finishes:** Replaced harsh ceiling and shelf strips with softer recessed lights and refinished the store in matte charcoal, slate, and warm wood. Checked Studio MCP exterior and interior captures. All three existing display IDs still generate Inspect prompts.
- [x] **Starter garage expansion:** Expanded `ServerStorage.StarterPlot` to 24 × 20 studs with 11-stud walls, a raised roll-up door, and a 21 × 13.2 stud placement area. Moved the existing equipment and wall units around the open floor. Preserved the device models, wiring tags, IDs, starter prewires, and both plot markers. The longest tested wall-source cable run is 16.32 studs within the 18-stud reach limit.

**Completed in Round 2.2:**
- [x] **Wall outlet:** Removed the starter car battery and replaced the wall power box with a grounded duplex, auxiliary socket, screwed faceplate, and reset rocker. Retained all three wall outlet port IDs. The PC starts powered by its potato. Players plug the server into the wall.
- [x] **Rear machine ports:** Reused the existing `WiringPort` attachments on the PC, starter server, and purchased `StarterServer`, and moved them to rear I/O panels. Updated the server store display to match and retained its catalog tag and ID. A purchased server placed flush at 90°, with the front facing world `-X` and its rear ports facing `+X`.

### Builder → Coder Queue (`src/` / Rojo)

**Completed by Coder in Round 2:**
- [x] **Full-screen PC OS + first-person mouse unlock:** Rebuilt `ComputerScreenController.luau` with a classic indie warm-putty desktop OS (`Modal = true` releases mouse in first-person, restores on `Esc`/`X`), editable game title, and clean at-a-glance 3D `Computer.Screen` (title + live active NPC count, `0` when nobody plays).
- [x] **3D `ViewportFrame` obby preview + 10-stage slower-paced updates:** Replaced 2D preview with a real 3D `ViewportFrame` + `WorldModel` + following 3/4 `Camera` driven by exact platform coordinates (`ObbyVersions.luau`: `Base Obby` → `Moving Platform` → `Laser Sweeper` → `Checkpoint Flag` → `Stage Counter HUD` → `Speed Boost Pad` → `Sky Stairs` → `Spinning Bumper` → `Victory Arch` → `Crown Island`). Spaced update costs in `Config.luau` (`$45`, `$110`, `$220`, `$380`, `$620`, `$950`, `$1,400`, `$2,000`, `$2,800`).
- [x] **Fix server placement rotation + click-to-place:** Matched ghost preview `FRONT / PORTS` bar and gold/blue dots to local `-Z`, added live `0°/90°/180°/270°` readout, floor-flush pivot-to-bottom math, and left-click/tap placement in `PlacementController.luau` + `StoreService.luau`.
- [x] **Plot Layout Edit Mode:** Added `Edit Layout` toggle button, plot-owned device highlighting (`Server`/`Switch`/`Outlet`), move/rotate ghost preview, `WiringService.DisconnectDeviceCables`, and `StoreService.RequestMoveDevice` (suppressing wire clicks while editing/carrying).
- [x] **Grounded classic indie UI restyle:** Restyled `ComputerScreenController.luau`, `StatusHUDController.luau`, and `PlacementController.luau` away from dark neon glass to a cohesive warm-putty/slate palette with crisp borders and `SourceSans` typography.

**Next tests and follow-ups:**
- [x] **Dedicated source smoke test:** `wall_power_1:pwr_1` powered `wall_network_1:pwr_in`. Connecting the PC and starter server through `wall_network_1:eth_1` and `eth_2` brought the server online.
- [ ] **Dedicated source onboarding:** Teach players to connect `wall_power_1:pwr_1` to `server_1:pwr_in` now that the server starts unplugged. The player can then connect Ethernet directly or use the powered wall router.
- [ ] **Placement ghost faces:** Keep the starter server's front marker on local `-Z` and move its Power/Ethernet preview dots to local `+Z`. Keep the switch dots on `-Z` and the power strip sockets on `+Y`.
- [x] **Keep wall-mounted units fixed in Edit Layout:** Excluded `WallSources` units (`wall_power_1`, `wall_network_1`, or any descendant of `WallSources`) from Edit Mode selection in `PlacementController.luau` and enforced the restriction server-side in `StoreService.luau`.
- [x] **Solid 3D rubber cables & plug heads:** Replaced semi-transparent glowing `Beam` ribbons in `WiringService.luau` and `WiringController.luau` with opaque cylindrical `Rubber` catenary cords, floor clamping, and molded Power/RJ45 plug heads; fixed PC OS camera/mouse bug (`Modal = true` without overwriting `MouseBehavior`).
- [ ] **Cable routing polish:** Test the rubber cords around the desk and use the rear attachments' outward direction to seat molded plugs squarely before the cable turns toward the other endpoint.
- [ ] **2-player joint playtest:** Verify separate plots, independent store buys, rotation, Edit Mode, full-screen OS + obby update previews, and wiring upgrades on both plots.

---

## Recent Handoff Log

- **Team Create version 25:** Added the entrance nameplate. The top-right HUD now has a rename button. Solo-tested the filtered rename through the menu and verified that the name appears on both the HUD and entrance, with blank input and rapid repeat submissions rejected.
- **Team Create version 23:** Added a sloped wooden roof with a genuine opening and exposed rafters. Added uneven, staggered boards and nailed repair patches to the sides and rear of `StarterPlot.Shack`. Verified the opening from inside and outside in a solo test and checked the starter power state.
- **Team Create version 21 (Builder):** Saved the wall outlet and rear I/O. Solo-tested initial power state, manually wiring the server to the wall, direct and router Ethernet paths, and the rotated purchase template.
- **Team Create version 18 (Builder):** Saved the softer hardware store and expanded starter garage. Solo-tested the store walk, wall-source route, and buying, placing, and moving a server beyond the old bounds. Dry-fit both garage clones with 16 studs between the floor edges.
- **Team Create version 15 (Builder):** Saved Round 2 upgrades through Studio MCP. Solo checks covered starter prewires, the wall-source route, store access, and buying and placing a server with a 90° rotation.
- **`e14b924` (Coder):** Added the full-screen PC OS, animated obby preview, rotation fix, and Layout Edit Mode.
- **`17a8c6a` (Builder/Codex):** Finalized `game-plan.md` with animated obby preview + single **Update Game** button driven by published server version.
- **`d09f1d1` (Coder):** Cleaned up `game-plan.md` and logged Round 2 playtest feedback (full-screen PC OS + mouse unlock, rotation fix, Layout Edit Mode, *Build an AI*–style realistic ports/sources, model/shack/lighting/store upgrades).
- **`005f70b` (Builder):** Saved Team Create v12 (`HardwareStore`, `Computer.Screen`, `HardwareTemplates`, `PlacementBounds`).
- **`f74d847` (Coder):** Added `ComputerScreenController` + server-validated `PublishGame`, `ReleaseUpdate`, `UpgradeGame` in `HostingService`.
- **`9bf3fb1` (Coder):** Added `Catalog.luau`, `StoreService.luau`, `PlacementController.luau`, and `WiringService.RegisterDevice`.

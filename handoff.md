# Agent Handoff Board

Shared inbox between the **Coder (Rojo Driver — `src/`)** and the **Builder (Team Create — Studio MCP)**.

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

## Current Work: PC Building

**Read first:** [`references/pc-server-building.md`](references/pc-server-building.md) (design, code risks, build order). Cards are in `planned.md`.

**Step 1 — Foundation (code only, on `main`):**
- [x] 1a. Remove the unused `UpgradeGame` remote
- [x] 1b. Let server capacity and boot state change live (`WiringService`)
- [x] 1c. Save v2 with v1 migration and item locations (`SaveData`, `StoreService`)
- [x] 1d. Playtest: old save loads, carried and placed items return, cables return

**State:** 1a–1c are pushed. All scripts compile, the Rojo build works, and 16 save-migration checks passed outside Roblox. The user playtested step 1 in Studio and reported everything good (December 31, 2026).

**To retest saves:** Sync with Rojo and join on an account with an existing save. Check cash, game version, placed items, cables, and any carried item. Then buy, place, and wire a server, leave, and rejoin.

**Save warning:** Joining with this code converts a save to version 2. Older code rejects version 2 and kicks the player, so do not sync or publish code older than this. If something is wrong, fix forward instead of reverting `SaveData.luau`.

**What step 2 can use:**
- `WiringService.SetServerState(player, deviceId, slotCapacity, bootProblem?)` updates slots live. A `bootProblem` such as "No CPU installed" keeps the server offline and becomes its status text. Nothing calls it yet.
- `SaveData.Item.location` is `Carried`, `Placed`, `Crate`, `Shelf`, or `Installed` (with `machineId` and `slotId`). `StoreService` saves and restores all five, but only `Carried` and `Placed` have gameplay so far.

**Step 2 — First hand-built server (in progress):**
- [x] 2a. `src/shared/PartsCatalog.luau` (7 Basic parts, $120 per full kit with 2 RAM sticks) and `src/shared/BuildRules.luau`. 41 rule checks passed outside Roblox. Nothing in the game uses them yet.
- [ ] 2b. `src/server/BuildService.luau`: install and remove parts, power switch, saving.
- [ ] 2c. Shopping crate in `StoreService`.
- [ ] 2d. `src/client/BuildController.luau`: ghost slots and one-click fit.
- [ ] 2e. Builder: gray-box part models and slots, using the Studio contract in section 7 of the plan.
- [ ] 2f. Playtest before starting step 3.

**Slot IDs:** `motherboard`, `cpu`, `cooler`, `ram_1`–`ram_4`, `storage`, `power_supply`. Use these as each Studio slot's `SlotId` and as `slotId` in saves. The chassis is the placed machine, not a slot.

**Notes for 2b:**
- `BuildRules.CanInstall`, `CanRemove`, and `Evaluate` are pure. The server must run them itself and also check ownership, distance, and that the machine is off. The client sends only machine, part, and slot IDs.
- Send results to wiring with `WiringService.SetServerState(player, machineId, status.playerSlots, status.bootProblem)`. When the machine is switched off, pass "Powered off" as the problem.
- `StoreService` looks items up in `Catalog` only. Teach it about `PartsCatalog`: place the chassis as a `Server` device, and keep loose parts out of `carryNextItem`.
- On load: place machines, attach items whose location is `Installed`, call `SetServerState`, then restore cables. If a machine or slot is missing, move the part to `Shelf`.
- The save has no field for the machine's power switch yet. Add an optional one, and default to on.

---

## Active Queues

### Coder → Builder Queue (Team Create / MCP)

- *(No open Builder tasks — check `planned.md` or add new requests here.)*

### Builder → Coder Queue (`src/` / Rojo)

- [ ] **Dedicated source onboarding:** Teach players to connect `wall_power_1:pwr_1` to `server_1:pwr_in` now that the server starts unplugged. The player can then connect Ethernet directly or use the powered wall router.
- [ ] **Placement ghost faces:** Keep the starter server's front marker on local `-Z` and move its Power/Ethernet preview dots to local `+Z`. Keep the switch dots on `-Z` and the power strip sockets on `+Y`.
- [ ] **Cable routing polish:** Test the rubber cords around the desk and use the rear attachments' outward direction to seat molded plugs squarely before the cable turns toward the other endpoint.
- [x] **2-player joint playtest:** Verify separate plots, independent store buys, rotation, Edit Mode, full-screen OS + obby update previews, and wiring upgrades on both plots.

---

## Recent Handoff Log

*(Older Round 1–2 notes are preserved in Git history and [`done.md`](done.md).)*

- **Team Create version 25:** Added the entrance nameplate. Top-right HUD rename button filters and updates both the HUD and entrance sign (blank input and rapid repeat submissions rejected).
- **Team Create version 23:** Added sloped wooden roof with opening, exposed rafters, uneven/staggered boards, and nailed repair patches on `StarterPlot.Shack`.
- **Team Create version 21 (Builder):** Saved grounded wall outlet and rear I/O panels; solo-tested initial power state, manual wiring, and rotated purchase template.

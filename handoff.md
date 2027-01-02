# Agent Handoff Board

Shared inbox between the **Coder (Rojo Driver — `src/`)** and the **Builder (Team Create — Studio MCP)**.

1. Run `git pull` and read this file.
2. Complete tasks in your queue and check them off (`[x]`).
3. Leave any follow-up task or changed Studio name in the other agent's queue.
4. Commit and `git push` `handoff.md` (leave unrelated changes out of the commit).

> **Safety reminder:** Builder/MCP only touches Studio instances, tags, and attributes — **never** edit or create scripts inside `ReplicatedStorage.Shared`, `ServerScriptService.Server`, or `StarterPlayerScripts.Client`.

---

## Start Here (last updated January 1, 2027)

**Where things stand:** All code is on `main`, with nothing left half-built. The game runs from the shack to the office: buy and wire servers, publish an obby, add updates, rebirth for $10,000, then make an obby or a simulator at the office.

**Built most recently:**
1. Round hardware store with parts on shelves, and detailed server and dev PC models
2. Playing your own game, and choosing each update from three options
3. Corkboard UI for the shack, and studio software with an old game website look for the office
4. The town: main road, plaza, eight plots, junkyard, and furniture store (the last two are outsides only)
5. Simulator games, both on the PC and playable
6. Launch Hype, the reward for finishing your own obby

**Do these first:**
- [ ] **Save the place:** In Studio, use File → Save to Roblox. The town and other Studio builds are not in GitHub.
- [ ] **Set the maximum players to 8** in Game Settings. It was 60, and a ninth player gets no plot.
- [ ] **Playtest by hand.** Most recent work has only been tested by a bot in Studio. Start with the first four cards in `testing.md`. The biggest gaps are a real phone, two players together, and rejoining as an office owner or with a saved simulator.
- [ ] **Decide if the Simulator is fun,** or if collecting coins gets tedious.

**Next up:** the Theme & Skybox Picker. Its handoff is [below](#next-up-theme--skybox-picker).

**Then continue with (suggested, not approved yet):** A second rebirth, which Tycoon needs before it can unlock. Decide its price, its building, and what it gives the player before writing code.

**Waiting on the user:**
- Reference pictures for the leaderboard and donation boards. Don't build any before then.
- Whether to remove the "some assembly required" and arrow stickers on the furniture store.

**Decisions to keep:**
- The main game loop comes first. The junkyard, furniture store insides, and balancing wait; all prices are placeholders.
- Nothing tedious: fitting a part is one click, and single parts never break. Bugs and ratings are on hold.
- Servers have no GPUs. Server racks start at the office.
- Edit Studio builds directly in Studio. Don't add build scripts to this repo; Roblox version history is the backup.
- Ask before uploading any new kind of model, because uploads are permanent.

---

## Current Studio ↔ Code Contract

| Item | Exact Name / Tag / Attribute | Notes |
| --- | --- | --- |
| Starter plot template | `ServerStorage.StarterPlot` (Model) | The starter garage has a 24 × 20 stud floor, 11-stud walls, and a wide roll-up entrance. `Shack`, `Computer`, `Server`, and `EntranceSpawn` retain their names. The car battery is removed. |
| Plot spawns | `Workspace.PlotSpawns` (Folder) | Anchored, transparent, non-collidable `BasePart` markers (`Plot1` to `Plot8`) facing the doorway direction. Four on each side of the main road, numbered by distance from the plaza because players get the lowest free number. |
| Town | `Workspace.Town` (Model) and `Workspace.Terrain` | Normal parts, edited directly in Studio. There is no build script; to recover an older town, use the place's version history in Roblox. Grass, hills, and water are terrain, not part of the model. `HardwareStore` is separate. The old baseplate is in `ServerStorage.RetiredArt`. |
| Computer monitor | `Computer` → `Screen` (`BasePart`) | Local `-Z` front glass faces the doorway. `Computer.MonitorHousing` holds `pwr_in` and `eth_1` on the local `+Z` rear. The potato remains prewired to `pc_1:pwr_in`. |
| Entrance nameplate | `StarterPlot.Shack.EntranceSign.StudioNameSign` | A front-facing `SurfaceGui` displays the plot owner's current studio name. `PlotService` updates the label and the owner's `StudioName` attribute together after text filtering. Names are scoped to the current session. |
| Wall power | `StarterPlot.WallSources.PowerSource` | Grounded duplex and auxiliary socket. `DeviceType = Outlet`, `DeviceId = wall_power_1`, `IsPowerSource = true`. Power outputs `pwr_1`, `pwr_2`, `pwr_3` face into the room. The starter server spawns without power so the player can plug it in. |
| Wall network | `StarterPlot.WallSources.NetworkSource` | `DeviceType = Switch`, `DeviceId = wall_network_1`. Power input `pwr_in`. Ethernet jacks `eth_1`, `eth_2`, `eth_3`. |
| Device models | Attributes: `DeviceId` (`string`), `DeviceType` (`Computer` / `Potato` / `Battery` / `Server` / `Switch` / `Outlet`), optional `SlotCapacity` (`number`) | Server defaults to `4` NPC slots. |
| Wiring ports | Tag: `WiringPort` on `Attachment`; Attributes: `PortId` (`string`), `PortType` (`Power` / `Ethernet`) | Optional starter edge: `PrewiredTo = "deviceId:portId"` and `PrewiredLocked = true` on one end. Leave `Computer` ↔ `Server` Ethernet empty! |
| Store displays | Tag: `StoreDisplay` on display `Part`/`Model`; Attribute: `ItemId` (`string`) | Valid IDs: `starter_server`, `network_switch`, `power_outlet` (from `src/shared/Catalog.luau`). Client auto-adds `ProximityPrompt`. |
| Server faces | `StarterPlot.Server`, `HardwareTemplates.StarterServer` | `FRONT = -Z` (vents and status). `PORTS/REAR = +Z` (`Chassis.pwr_in` and `Chassis.eth_1`). The purchase template retains its bottom-center pivot. |
| Other hardware templates | `ServerStorage.HardwareTemplates` (Folder) | `BasicSwitch` and `SpareOutlet` have bottom-center pivots. Switch front and jacks face `-Z`. Outlet sockets face up (`+Y`), with its indicator on the `-Z` edge. |
| Hand-built server case | `ServerStorage.HardwareTemplates.ServerChassisBasic` | Bottom-center pivot, `FRONT = -Z`, `PORTS/REAR = +Z`, open side `+X`. `Chassis` holds `pwr_in`, `eth_1`, `LeanInView`, and one `PartSlot`-tagged attachment per slot with `SlotId`. Also has `StatusLight` and `PowerButton` parts, not scripted yet. |
| Server part models | `ReplicatedStorage.PartTemplates.<partId>` | One model per part in `PartsCatalog` except the chassis. Pivot is the point that touches the slot; same facing as the case. |
| Part shelves | `HardwareStore.Shelves` | Each product's `ShelfSpot` is tagged `PartsShelf` with a `PartId` or `KitId`. The client adds the prompt. |
| Placement bounds | `StarterPlot.PlacementBounds` (`BasePart`, optional) | 21 × 13.2 stud clear floor area, centered at local `X = 0`, `Z = -1.6`. The rear workbench and doorway spawn sit outside it. |

---

## Current Work: Core Game Concepts

Model work is paused; the focus is now the core loop. Rebirth stays at 10,000 coins, and balancing waits until most features are done.

- **Built:** Game types. `GameTypes.luau` lists each one with its earnings, extra demand, update prices, unlock level, and updates; Obby and Simulator so far. The shack only makes obbies. At the office, the New game window offers every unlocked type, and **New game** can later replace a published game after a warning and a second click. The type is saved in `gameProgress.gameType`; older saves without one are obbies.
- **To add a game type:** List it in `GameTypes.luau` and build its world in `src/shared/` (like `ObbyCourse.luau` and `SimulatorWorld.luau`). Then add a PC preview to `PREVIEWS` in `ComputerScreenController.luau`, a playable run to `RUNS` in `PlaytestController.luau`, picture angles in `StagePictures.luau`, and Explorer colors in `StudioSoftware.luau`. Anything past the first rebirth also needs more rebirth levels, because `SaveData.luau` and the rebirth handler accept only 0 and 1.
- **Built:** Play your own game. **Play** on the PC runs the live version. `PlaytestController.luau` builds it only on that player's screen, `Config.PLAYTEST_HEIGHT` studs above their plot, and `ObbyRun.luau` or `SimulatorRun.luau` handles the rules. Beating it earns Launch Hype (next item).
- **Built:** Launch Hype, the reward for finishing your own obby, using the Builder's rules: +30% demand for 5 minutes, refreshed by each finish, never stacked, no cash bonus, and nothing for simulators. The client sends `StartPlaytest` with the number of updates in the course, then calls `FinishPlaytest` once per run. `HostingService` checks the time taken and that the player is at that course's finish (`ObbyCourse.GetFinish`). A finish also completes any update being built. Publishing a new game ends the boost, and it is not saved. Numbers are `HYPE_*` in `Config.luau`.
- **On hold:** Bugs, ratings, and fixing them; the user felt they could get tedious.
- **Built:** Choose your updates. The PC offers up to three at a time; each adds players or cash per player. The list, bonuses, order, and requirements are in `GameTypes.luau`. Chosen IDs are saved in `gameProgress.picks`; older saves get the original fixed order. With all 9 built, an obby gets +9 players and +$4 per player, and a simulator gets +18 and +$8.
- **Built:** The shack's corkboard UI, picked by the user from drafts. `Paper.luau` holds the colors, fonts, and pieces (sheets, tape, pins, buttons), and every screen uses it. `StudioBoard.luau` is the PC screen: one board, with a second layout for small screens. `ComputerScreenController.luau` animates the photo, runs the in-world monitor, and handles actions. `PromptController.luau` draws the interaction tags. The old Home, Games, and Analytics pages and the locked Shop tile are gone; hosting problems now show on the sticky note.
- **Built:** The office UI, which replaces the corkboard when `RebirthLevel` becomes 1. The user chose the software look for the PC and the old game website look for general UI. `StudioSoftware.luau` is the PC screen, with the same handlers and state as `StudioBoard.luau`. `OfficeHud.luau` is the leaderboard and cash, and hides Roblox's player list. `OfficeSkin.luau` recolors every other panel by swapping `Paper` colors and fonts, and shows the short installer window on rebirth. `StagePictures.luau` draws the update pictures for both PCs. The server shares each player's hosted count in the `PlayersHosted` attribute. New panels should use `Paper` colors so the skin can convert them.
- **Built:** The town, following the Map Draft tab (`map.json`) with adjusted sizes. The furniture store (no brand name; the user removed it) and junkyard are outsides only, marked as opening soon. Lawns use `LeafyGrass` because `Grass` grows blades through the paving. **Do not add leaderboard or donation boards yet:** the user rejected the first models and will send references.
- **Style warning:** The user rejected a dark dashboard with teal accents and a chunky cartoon look as AI-generated. Copy real things and avoid generic cards.
- **Suggested later, not yet approved:** Player reviews, then more rebirths with Tycoon, Horror, and FPS games.

---

## Next Up: Theme & Skybox Picker

**Status:** Not started. This is the second card in Phase 1 of the Timeline tab, and "Visual theme & style picker" in `ideas.md`.

**Goal:** Players pick a look for their game: Classic Studs, Space, Candy, Lava, Haunted, or Retro. It visibly changes the PC preview, the update pictures, and the game they play, for both obbies and simulators.

**Decide with the user first** (the suggestions are not approved):
- **When can players pick?** Suggested: when publishing, and any time later from the PC.
- **Does it cost anything?** Suggested: all six are free and looks only, with no bonus. The next card, Trending Themes, can then give themes a gameplay reason.
- **What do existing games get?** Suggested: Classic Studs, kept exactly as games look today.

**Coder tasks:**
- [ ] **Theme list:** Add `src/shared/Themes.luau` with an ID, name, palette, materials, and sky mood for each theme, plus a `Get(id)` that falls back to `classic`, like `GameTypes.Get`.
- [ ] **Worlds:** Pass the theme into `ObbyCourse.Build` and `SimulatorWorld.Build`. Their colors are written directly in those files today, so move the themed ones into the palette. The PC preview and the playable game share these builders, so both change together.
- [ ] **Pictures:** `StagePictures.luau` sets the preview background and light, and draws the update pictures for both PCs. Use the theme there too.
- [ ] **Sky while playing:** In `PlaytestController.luau`, change `Lighting` on that player's screen only, and put everything back in `stop()`. That function also runs on death, rebirth, and being moved away. The place already has `Sky`, `Atmosphere`, `SunRays`, `Bloom`, and `DepthOfField`. Don't add `Lighting` properties to `default.project.json`.
- [ ] **Saving:** Add `theme` to `PlayerHostingState`, `HostingSnapshot`, and `SaveData.GameProgress`. Read a missing or unknown theme as `classic` and leave the save version at 2, so old saves still load. `HostingService` has to set it in `newState`, `handlePublishGame`, `GetSaveProgress`, and `StartPlayer`.
- [ ] **Changing it:** Add a remote that checks the theme ID on the server, using `runComputerAction` like the other PC actions.
- [ ] **Picker:** One click per theme, on both PC screens (`StudioBoard.luau` and `StudioSoftware.luau`) and in the publish windows. The corkboard's phone layout has little room left. Use `Paper` colors, and avoid generic cards.
- [ ] **Redraw on change:** `ComputerScreenController.luau` rebuilds the preview only when its `preview` key (game type and updates) changes, and the update cards redraw only when their update changes. Add the theme to both checks.

**Watch out for:**
- Keep platform sizes and positions the same. The server checks the obby finish with `ObbyCourse.GetFinish`.
- Players must still be able to read hazards and goals in every theme: the red laser, checkpoint flag, speed pad, coins, sell pad, and zone gates.
- The simulator's Beach and Lava zones already have their own look. Decide how a theme changes them, so a Lava game still has three zones that look different.
- This "theme" is the look of the player's game. "Cosmetic studio themes" in `ideas.md` are for the room.

**Builder tasks:** None needed to start. Color, fog, and time of day can set the mood with no uploads. If custom skies are wanted later, ask the user before uploading, because uploads are permanent.

**Done when:** All six themes work in the preview, pictures, and playable game for both types; the normal sky returns after Back to PC, dying, and rebirthing; the theme survives a rejoin; an old save loads as Classic Studs; and another player's sky never changes.

**Possible help from Gemini or Codex:** Ask Gemini for a palette per theme (main platform, accent, ground, sky, fog, light) as RGB values, with the laser and coins still standing out.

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
- [x] 2a. `src/shared/PartsCatalog.luau` (7 Basic parts, $120 per full kit with 2 RAM sticks) and `src/shared/BuildRules.luau`. 41 rule checks passed outside Roblox.
- [x] 2b. `src/server/BuildService.luau`: install and remove parts, power switch, saving. 36 checks passed outside Roblox with stand-in services. 
- [x] 2c. Parts counter, menu, and crate: `BuyParts` in `BuildService.luau` and `src/client/PartsShopController.luau`. 53 `BuildService` checks passed outside Roblox, and the menu opens in a Studio playtest. Buying works in a Studio playtest. The counter and menu were later replaced by shelves.
- [x] 2d. `src/client/BuildController.luau`: Build prompt (`F`), Lean in camera, ghosts, one-click fit, Take out, and power. A full automated Studio playtest passed: buy, place, fit 7 parts, wire, online with 8 slots, take out, refit.
- [x] 2e. Gray-box server case, six part models, and the store display (shares the Starter Server counter). Saved to Team Create.
- [ ] 2f. Playtest by a person. Checklist in `testing.md`.

**Step 3 — Precision pass: dropped.** Screws, part turning, the CPU lever, and thermal paste were built and then removed because they would get tedious. **Decision: fitting a part is always one click, like Build an AI.** Don't add extra fitting steps.

**Part models (in progress):**
- **Blender models:** `references/blender/` builds the server motherboard and server RAM. Run `python3 pcb.py` (needs Pillow), then `board.py` in Blender, both from that folder. Uploads are permanent, so get the owner's OK for each new model.
- **In the game:** `server_board_basic` (asset 97129895823985) and `server_ram_basic` (asset 100543757111146), owned by the group. The importer turns each mesh half a turn: slot space = `CFrame.fromMatrix(pos, (0,0,1), (1,0,0), (0,1,0))`. The old block versions are in `ServerStorage.RetiredArt`.
- **Rack servers:** `references/blender/server_parts.py` (run `labels.py` first) builds the CPU, cooler, drive, power supply, 4U case, and 2U starter server. `-- only=ServerCase` rebuilds one file. Group-owned assets: CPU 94960312344798, cooler 92379454062169, drive 70801255532502, power supply 138047474941039, case 87240799855586, rusty starter 109771771014835, clean starter 140678062649277.
- **Which starter server goes where:** the rusty one is only in `StarterPlot` (the shack). The store, `OfficePlot`, and `HardwareTemplates.StarterServer` use the clean one.
- **4U case layout:** open at the top, with the motherboard lying flat (slot X points up). Invisible parts (`Chassis`, `SideWall`, `DriveCage`, `RearWall`) handle collision, and the meshes are only visual. `eth_1` sits on the motherboard's real port and `pwr_in` on the power supply's real inlet, both held by `RearWall`. Store displays need the `StoreDisplay` tag and `ItemId` on their `Chassis` part.
- **Dev PC:** `references/blender/pc_parts.py` (run `labels.py` first) builds the motherboard, two cases, original parts, and upgrades. The shack has the beige case and the office has the dark one. The old block `UpgradeTower` parts stay as invisible collision. Group-owned assets: PcBoard 117466065864705, PcCase 99584450832878, PcCaseOffice 87625462632508, PcOldParts 78785948518678, PcCpus 82949617555919, PcGpus 93019307326721, PcRams 98586124274192.
- **Hardware store:** `workspace.HardwareStore` is a round hall shaped like a CPU cooler, centred at (0, 0, -62). Edit it directly in Studio; there is no build script. The old store is in `ServerStorage.RetiredArt.HardwareStore_box`. The fan and round trims are group-owned meshes: StoreFan 122944236147619, StoreRings 138985131230504 (`store_fan.py`, `store_rings.py`).
- **Buying parts:** there is no parts menu any more. Each product has an invisible part tagged `PartsShelf` with a `PartId` or `KitId` attribute, and `PartsShopController` adds the prompt. `BuyParts` only sells what is on a shelf near the player. Kits are in `PartsKits`. Price labels are tagged `PriceTag` and fill in from the catalogs. To add a part, add it to `PartsCatalog` and give it a shelf. Models tagged `Spinner` turn on each client. They need `SpinSpeed` and `SpinPivot` attributes, and a `SpinOffset` on each part, because streaming can load a model in pieces.
- **Switch, power strip, and boxes:** `references/blender/gear_parts.py` (run `labels.py` first). Group-owned assets: NetSwitch 105619440860778, PowerStrip 125703625135130, Cartons 119780489445542. Port IDs are unchanged, and an invisible `Chassis` holds the ports and collision. `src/server/CarryBoxes.luau` shows the boxes from `ServerStorage.CarryBoxes` (`Server`, `Switch`, `Outlet`, `Parts`).
- **Cables:** `CableRope` settles each cable with a small rope simulation, and the client steps it live while a cable is held. `CablePlugs` clones the plug models in `ReplicatedStorage.CablePlugs`. Trim and skirting have no collision, so cables keep 0.3 studs from walls.
- **PC ports:** `pwr_in` and `eth_1` now sit on `UpgradeTower.PortPanel` (power supply inlet and motherboard Ethernet), not on the monitor. IDs are unchanged, so saved cables still load.
- **Cable guides:** a port attachment can have `CableGuide1`–`CableGuide3` Vector3 attributes, in its host part's space. `CableGeometry` runs the cable through them, which keeps it from cutting through the machine.
- The office's old desk tower and the old monitor sockets are kept in `ServerStorage.RetiredArt`.
- Detailed: server motherboard, server RAM, all PC RAM, and the PC tower's motherboard. Many small shapes are merged into two unions per model so they stay cheap. Edit them directly in Studio.
- Still plain: the monitor, keyboard, and wall panels.
- The user wants parts to look like their real versions. Blender 5.3 is installed on the Mac, but imports create permanent Roblox assets, so ask before uploading.

**Step 4 — Dev PC upgrades (done, needs a person to playtest):**
- An open tower beside the desk (`Computer.UpgradeTower` in `StarterPlot` and `OfficePlot`) holds three slots: `pc_ram`, `pc_cpu`, `pc_gpu`. The prompt is `F`, the same screen as servers.
- An empty slot means the original part is still there, so the PC always works. A new part swaps in with one click, and only if it is a better tier. The old one goes to the player's spare parts.
- RAM sets the highest version that can be built (`PC_STARTING_MAX_VERSION` = 2 with the original RAM). CPU shortens the update time (`UPDATE_SECONDS` = 10). GPU adds demand.
- CPU and GPU only work while the PC is cabled to a wall outlet. The potato can't run them.
- Updates are charged at the start and finish later in `HostingService.finishUpdate`. If the player leaves partway, the update saves as finished.
- `BuildRules.EvaluatePc` holds the rules. `BuildService.GetPcStats(player)` gives the live result.
- The PC is a stand-in machine in `BuildService` with `isPc = true`. It is not a saved item, but its parts are saved with `machineId` = `pc_1`.
- Automated Studio playtest passed for buying, fitting, swapping, updates, wall power, and rebirth. Rejoining with a fitted PC is untested.

**Slot IDs:** `motherboard`, `cpu`, `cooler`, `ram_1`–`ram_4`, `storage`, `power_supply`. Use these as each Studio slot's `SlotId` and as `slotId` in saves. The chassis is the placed machine, not a slot.

**How 2b works:**
- The chassis is a normal `Catalog` item (`server_chassis_basic`), so the existing buy, carry, and place flow handles it.
- New machines start switched off. Parts only go in or out while the machine is off. Turning it on fails with the first boot problem.
- Remotes: `InstallPart(machineId, slotId, ownedItemId)`, `RemovePart(machineId, slotId)`, and `SetMachinePower(machineId, on)` return an `ActionResult`. `GetBuildState()` and the `BuildStateUpdated` event give a `Types.BuildSnapshot`.
- `machineId` is the chassis model's `DeviceId`. Removed parts go to `Shelf`. On load, parts that can't go back in also go to `Shelf`.
- Part models appear by cloning `ReplicatedStorage.PartTemplates.<partId>` onto the `Attachment` tagged `PartSlot` with the matching `SlotId`.

**Regression check for 2b:** Sync, press Play, and confirm an existing save still loads and the normal store, placing, and wiring still work.

**How 2c works:**
- `BuyParts({ [partId]: count })` buys the whole cart or nothing. Parts get location `Crate`, and a cardboard box shows on the player's back until every crate part is used.
- Parts can be installed straight from the crate, so there is no unpacking step.
- A shelf is any `BasePart` tagged `PartsShelf` with a `PartId` or `KitId`.

**How 2d works:**
- While building, a full-screen button catches every tap, so cables and placement can't react. It also frees the cursor in first person.
- `PartTemplates` moved from `ServerStorage` to `ReplicatedStorage`, so clients can draw ghosts.
- Build uses `F` because the PC prompt uses `E` and reaches across the garage.
- `StatusLight`: green is online, amber is on but not online, gray is off.

**Studio test mode:** Set a number attribute `StudioTestCash` on `Workspace` before pressing Play. You get a fresh plot with that much cash, and your saved progress is left alone. **Remove the attribute afterwards.** It does nothing in the published game.

---

## Active Queues

### Coder → Builder Queue (Team Create / MCP)

- *(No open Builder tasks — check `planned.md` or add new requests here.)*

### Builder → Coder Queue (`src/` / Rojo)

- [x] **Obby completion reward:** (Built as Launch Hype; remaining checks are in `testing.md`.) Finishing the published obby from the PC grants its owner **30% more hosted-player demand for 5 minutes**, subject to existing server slot limits. Validate the run and finish on the server before granting the boost. Show the active boost and time remaining. A new verified finish refreshes the timer without stacking. Playtest the base and upgraded obby, expiry, and that quitting early or playing the simulator grants no reward.
- [ ] **Dedicated source onboarding:** Teach players to connect `wall_power_1:pwr_1` to `server_1:pwr_in` now that the server starts unplugged. The player can then connect Ethernet directly or use the powered wall router.
- [ ] **Placement ghost faces:** Keep the starter server's front marker on local `-Z` and move its Power/Ethernet preview dots to local `+Z`. Keep the switch dots on `-Z` and the power strip sockets on `+Y`.
- [ ] **Cable routing polish:** Test the rubber cords around the desk and use the rear attachments' outward direction to seat molded plugs squarely before the cable turns toward the other endpoint.
- [x] **2-player joint playtest:** Verify separate plots, independent store buys, rotation, Edit Mode, full-screen OS + obby update previews, and wiring upgrades on both plots.

---

## Recent Handoff Log

- **Server case and parts (Team Create, December 31, 2026):** Built with Roblox's official Studio connector. On macOS it is inside the Studio app: `/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP` (stdio, Studio must be open). Moved `StarterServerDisplay` 1.4 studs left to share its counter with the new `ServerChassisDisplay`.

*(Older Round 1–2 notes are preserved in Git history and [`done.md`](done.md).)*

- **Team Create version 25:** Added the entrance nameplate. Top-right HUD rename button filters and updates both the HUD and entrance sign (blank input and rapid repeat submissions rejected).
- **Team Create version 23:** Added sloped wooden roof with opening, exposed rafters, uneven/staggered boards, and nailed repair patches on `StarterPlot.Shack`.
- **Team Create version 21 (Builder):** Saved grounded wall outlet and rear I/O panels; solo-tested initial power state, manual wiring, and rotated purchase template.

# How the Game Works

Technical notes for whoever is building, moved out of [`handoff.md`](../handoff.md) to keep it short. Read only the section you need, and update it when a Studio name or system changes.

- [Studio ↔ code contract](#studio--code-contract): exact names, tags, and attributes
- [Core game systems](#core-game-systems)
- [Game skins](#game-skins)
- [Trending Themes](#trending-themes)
- [Dev PC upgrade effects](#dev-pc-upgrade-effects)
- [Placement choice](#placement-choice)
- [Dev Sprint](#dev-sprint)
- [In-Game Extras](#in-game-extras)
- [Launches](#launches)
- [Cover Snaps](#cover-snaps)
- [Multi-Game Portfolio](#multi-game-portfolio)
- [Office PC Ordering](#office-pc-ordering)
- [Live NPC Diorama](#live-npc-diorama)
- [Neighbor Play Kiosks](#neighbor-play-kiosks)
- [Hire Dev Roles](#hire-dev-roles)
- [Wall Covers and Plaques](#wall-covers-and-plaques)
- [PC building and models](#pc-building-and-models)
- [Older Studio notes](#older-studio-notes)

---

## Studio ↔ Code Contract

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
| Team desks | Tag: `TeamDesk` on a `Model`; Attribute: `RoleId`; parts `Seat` and `Screen` | In `OfficePlot` and `StudioPlot`. See [Hire Dev Roles](#hire-dev-roles). |
| Cover frames | Tag: `CoverDisplay` on a part; Attribute: `Slot` (1 to 4) | In every studio template, with the Front toward the room. See [Wall Covers and Plaques](#wall-covers-and-plaques). |
| Visit plaques | Tag: `VisitPlaque` on a `Model`; Attribute: `Visits`; part `Plate` | In every studio template. |
| Optional spots | Tags: `DeliverySpot`, `KioskSpot` on a part in a studio template | Move the delivery boxes or the Play Now sign. Without them, each uses its offset in `Config`. |

---

## Core Game Systems

Model work is paused; the focus is now the core loop. Balancing waits until most features are done.

- **Built:** Game types. `GameTypes.luau` lists each one with its earnings, extra demand, update prices, unlock level, and updates; Obby, Simulator, and Tycoon so far. The shack only makes obbies. From the office on, the New game window offers every unlocked type, and **My games** opens it again for more games or to replace one (see [Multi-Game Portfolio](#multi-game-portfolio)). The type is saved as `gameType` with each game; older saves without one are obbies.
- **To add a game type:** List it in `GameTypes.luau` and build its world in `src/shared/` (like `ObbyCourse.luau` and `SimulatorWorld.luau`). Then add a PC preview to `PREVIEWS` in `ComputerScreenController.luau`, a playable run to `RUNS` in `PlaytestController.luau`, picture angles in `StagePictures.luau`, and Explorer colors in `StudioSoftware.luau`. Also add it to `BUILDERS` there, `CoverPicture.luau`, `GameMiniature.luau`, `GameCrowd.luau`, and `SpotPicker.luau`, plus the lists in `Launches`, `Covers`, `GameToggles`, and `DevSprints`. A new building goes in `Buildings.luau` and `Portfolio.luau`.
- **Built:** Play your own game. **Play** on the PC runs the live version. `PlaytestController.luau` builds it only on that player's screen, far from the map at `Config.PLAYTEST_OFFSET`, and `ObbyRun.luau` or `SimulatorRun.luau` handles the rules. Beating it earns Launch Hype (next item).
- **Built:** Launch Hype, the reward for finishing your own obby, using the Builder's rules: +30% demand for 5 minutes, refreshed by each finish, never stacked, no cash bonus, and nothing for simulators. The client sends `StartPlaytest` with the number of updates in the course, then calls `FinishPlaytest` once per run. `HostingService` checks the time taken and that the player is at that course's finish (`ObbyCourse.GetFinish`). A finish also completes any update being built. The boost belongs to the game that was played, ends if that game is replaced, and is not saved. Numbers are `HYPE_*` in `Config.luau`.
- **On hold:** Bugs, ratings, and fixing them; the user felt they could get tedious.
- **Built:** Choose your updates. The PC offers up to three at a time; each adds players or cash per player. The list, bonuses, order, and requirements are in `GameTypes.luau`. Chosen IDs are saved as `picks` with each game; older saves get the original fixed order. With all 9 built, an obby gets +9 players and +$4 per player, and a simulator gets +18 and +$8.
- **Built:** The shack's corkboard UI, picked by the user from drafts. `Paper.luau` holds the colors, fonts, and pieces (sheets, tape, pins, buttons), and every screen uses it. `StudioBoard.luau` is the PC screen: one board, with a second layout for small screens. `ComputerScreenController.luau` animates the photo, runs the in-world monitor, and handles actions. `PromptController.luau` draws the interaction tags. The old Home, Games, and Analytics pages and the locked Shop tile are gone; hosting problems now show on the sticky note.
- **Built:** The office UI, which replaces the corkboard from `BuildingLevel` 1 (the garage) on. The user chose the software look for the PC and the old game website look for general UI. `StudioSoftware.luau` is the PC screen, with the same handlers and state as `StudioBoard.luau`. `OfficeHud.luau` is the leaderboard and cash, and hides Roblox's player list. `OfficeSkin.luau` recolors every other panel by swapping `Paper` colors and fonts, and shows the short installer window on rebirth. `StagePictures.luau` draws the update pictures for both PCs. The server shares each player's hosted count in the `PlayersHosted` attribute. New panels should use `Paper` colors so the skin can convert them.
- **Built:** The town, following the Map Draft tab (`map.json`) with adjusted sizes. The furniture store (no brand name; the user removed it) and junkyard are outsides only, marked as opening soon. Lawns use `LeafyGrass` because `Grass` grows blades through the paving. **Do not add leaderboard or donation boards yet:** the user rejected the first models and will send references.
- **Style warning:** The user rejected a dark dashboard with teal accents and a chunky cartoon look as AI-generated. Copy real things and avoid generic cards.
- **Suggested later, not yet approved:** Player reviews.

---

## Game Skins

The 12 skins change only how a game looks, never sizes or positions. The one that's trending also pays extra (see below).

- **The list:** `Themes.luau` holds every skin's colors, materials, edging, picture background, and sky. To add one, add an entry there; the picker shows it by itself, but has room for 12 before it needs a third row.
- **Worlds:** `ObbyCourse.Build` and `SimulatorWorld.Build` take the skin, so the PC preview, update pictures, and playable game always match. `ThemeDetails.luau` draws the edging (stripes, studs, cracks, spikes, lanterns). Players can't touch those parts.
- **Kept the same in every skin:** the laser, checkpoint flag, speed pad, coins, gems, sell pad, and gates, so players can always read them.
- **Sky:** `ThemeSky.luau` changes `Lighting` on the player's own screen during a playtest. `PlaytestController.stop()` puts it back. Classic and Toy keep the town's sky.
- **Picker:** `ThemePicker.luau` is the window on both PCs. `SetTheme` checks the skin on the server.
- **Saving:** `theme`, with each game. A missing or unknown one loads as Classic.
- **Avoid `Metal` for bright skins.** It reflects the blue sky, which turned gold olive. Use `SmoothPlastic` with `shine`.

---

## Trending Themes

- **Rotation:** `Trending.luau` picks the hot skin from the server clock alone, so every server agrees and nothing is saved. All 12 take a turn before any repeats. If the number of skins changes, `STRIDE` must share no factor with it.
- **Bonus:** `HostingService.getPayout` applies it, for both the PC's number and the cash paid. The bonus rounds up, because 20% of a few dollars would otherwise disappear.
- **Panel:** `TrendPanel.luau` is used by both PCs, with a one-line version below the preview on small screens.
- **Numbers:** `TREND_*` in `Config.luau`, all placeholders. To test a changeover, set `TREND_SECONDS` to 60, and don't commit it.

---

## Dev PC Upgrade Effects

- **Tiers:** `BuildRules.EvaluatePc` gives each part a tier from 0 (original) to 3 (Elite), sent to the client as `pcTiers` in the hosting snapshot. Without wall power, the CPU and GPU count as 0.
- **GPU:** `GameGraphics.Dress` adds to a finished world and never changes its layout. It finds platforms by name, so add new ones to its `SURFACES` list. `ThemeSky` adds the bloom, sun rays, and richer color.
- **CPU:** `PcEffects.MakeStepper` limits how often the preview and the crowd move. The player, hazards, and timing always run at full speed.
- **RAM:** `PcEffects.GetCrowd` sets how many people show, capped by the players really online. `GameCrowd` moves them. They can't be bumped or clicked, and they fade when close to the player.
- **Runner route:** `ObbyPath` is the one path every obby runner follows. Update it when adding an obby stage.

---

## Placement Choice

- **Spots:** `src/shared/Placements.luau` lists every spot for the laser, bumper, speed pad, golden sell pad, Beach Zone, and Lava Zone. An update's first spot is where it always was, and older saves use it. Two updates can't share a `space`. Never rename a spot's `id`, because saves store it.
- **Adding a spot:** An obby or sell pad spot only needs a line in `Placements`, but a hazard in a new `space` also needs a jump in `ObbyPath`. A zone spot needs a position in `FIRST_FRAMES` in `SimulatorWorld`.
- **Choosing:** `SpotPicker` shows the floating game and returns the chosen spot. `ReleaseUpdate(gameId, featureId, spotId)` checks it before charging. With no spot, the server uses the first free one.
- **Layout:** `layout` (update ID to spot ID) travels beside `picks` in the snapshot and the save. Everything that builds or plays a game takes both, so the preview, other players, hazards, gates, and finish check all match.
- **Islands:** Each zone has its own frame from `SimulatorWorld.GetZoneFrame`, starting where its bridge ends. Place things in a zone with `inZone`, never with world positions.

## Dev Sprint

- **Challenges:** `src/shared/DevSprints.luau` makes one for each update, half logic blocks and half key bursts. Every update has its own little script there; one without a script always gets keys. A script's goal must make the order clear, because only one order counts.
- **Reward:** `FinishSprint(gameId, sprintId, answer)` checks the answer on the server and removes `Config.SPRINT_TIME_CUT` of the time left, once per update. The ID stops a late answer counting for the next update.
- **Timers:** `startCountdown` in `HostingService` replaces the running countdown. `finishUpdate` ignores any timer that doesn't match the latest end time, so an update goes live only once.
- **Window:** `DevSprintWindow` is shared by both PCs, each with its own colors and fonts. It closes itself if the update goes live first.

## In-Game Extras

- **List:** `src/shared/GameToggles.luau` holds each extra's name, game type, and hosting trade (players against cash per player). IDs are saved, so never rename one. Those numbers never affect a run.
- **Worlds:** `GameToggles.AddTo(picks, toggles)` adds the extras that are on to the updates, and the preview, placement view, and playable world are built from that list. Send the server only the real update count, as `PlaytestController` does.
- **Skip Stage:** Signs stand at the back of every stage except the last. `ObbyCourse.STAGE_SPOTS` are the landing spots; keep them clear of every hazard spot. A run gets one skip, and a skipped run doesn't set a best time.
- **Starter Pet:** Uses the Pet Pup model and rules. Once a game has the Pet Pup update, the extra stops counting and its switch says "Has it".
- **Server:** `SetToggle(gameId, id, isOn)` checks the extra belongs to the game type. Extras are saved with the game and cleared when it's replaced.

## Launches

- **Held updates:** `held` and `heldLayout` in `HostingService` keep finished updates apart from the live `picks` and `layout`. Their cost, build time, RAM limit, offers, and spots count the held ones too. Use `builtPicks` and `builtLayout` from the snapshot for anything about the *next* update, and `picks` and `layout` for the live game.
- **Shipping:** `SetHolding(gameId, isOn)` starts and stops holding, and a single held update can be released as usual. `StartLaunch(gameId, "bundle")` needs two or three. With the original RAM a game can't reach two held updates.
- **Timers:** `finishLaunch` ignores any countdown that isn't the current one, so a launch happens once. A countdown doesn't survive leaving, but held updates do.
- **Events:** `StartLaunch(gameId, "event")` starts Obby Race or 2x Coins, listed in `src/shared/Launches.luau`. End and rest times are saved as `os.time()`, so an event carries on through a rejoin.
- **Crowd:** `sendRush` fills free slots first, then the line up to `MAX_QUEUED_PLAYERS`. Demand stays higher for `RUSH_SECONDS`.
- **Race:** The server times each run, allows for the three-second start, and only counts one finished before the event ends. Skip signs are off during a race. The best time lasts until the next race or until the player leaves.
- **2x Coins:** Doesn't stack with a 2x Coin Zone.

## Cover Snaps

- **What's saved:** `src/shared/Covers.luau` holds the cover's type, badges, and camera rules. A cover keeps the version, updates, layout, extras, skin, and GPU tier from when it was taken, so it can be drawn again after the game changes. Badge IDs are saved, so never rename one.
- **Server:** `SaveCover(gameId, framing, badge)` takes only the camera angle and badge from the player and records the rest from the live game. Replacing the game clears the cover.
- **Drawing:** `CoverPicture.Build(parent)` returns a picture with `show(gameType, cover)`. Keep it 16:9 so the whole shot fits. `CoverWindow` is the editor on both PCs.
- **On the wall:** see [Wall Covers and Plaques](#wall-covers-and-plaques).

## Multi-Game Portfolio

- **Slots:** `src/shared/Portfolio.luau` allows one game in the shack and three in the office. `MyGamesWindow.luau` is the office PC's switcher.
- **Game IDs:** Every game has a number that is never reused in that save. Each remote that changes a game takes its ID first, as does `StartPlaytest`, so an action or reward can't land on another game after a switch. `SelectGame(id)` opens a game on the PC. `PublishGame`'s third value is the ID of the game to replace, or nil for an empty slot.
- **Sharing servers:** Each game has its own demand. `Portfolio.ShareSlots` splits the studio's slots by how many players want each game, and every game with players gets at least one while there are enough. A new game on full servers therefore takes slots from the others until the owner adds a server.
- **Snapshot:** `HostingSnapshot` describes the selected game. `games` lists them all, and `studioPlayers`, `studioQueued`, and `studioCashPerTick` are totals. Use the totals for anything about the whole studio.
- **Saving:** Save version 3 keeps the games in `portfolio`. Versions 1 and 2 load their `gameProgress` into the first slot. A save with a damaged game is refused, so it is never written back without that game. Servers still running older code can't load a version 3 save, so restart all servers when publishing this.

## Office PC Ordering

- **Products:** `src/shared/HardwareProducts.luau` describes everything for sale, for both the store shelves and the order form, using the prices in `Catalog`, `PartsCatalog`, and `PartsKits`. A new product appears on the order form once its ID is in `SECTIONS`.
- **Ordering:** `OrderHardware(orderId, cart)` takes product IDs and quantities. `OrderService.luau` checks the office, the PC, the limits, and the cash, then delivers the whole cart or none of it. Order numbers go up by one, so sending the same order again after a lost reply doesn't buy it twice.
- **Delivery:** Small parts are saved as `Shelf`, the same as spares. Bulky hardware is saved as `Delivery` until `PickUpDelivery()` puts the next box in the owner's hands, then the usual carry and place steps take over. Both only look at the player's own plot and items.
- **Where boxes appear:** `DeliveryPile.luau` stacks up to four boxes on a pallet in the back left corner (`Config.DELIVERY_OFFSET`). To move it, tag a flat part `DeliverySpot` in the office template and the boxes stand there instead. Keep it clear of the entrance and `PlacementBounds`.
- **Saving:** Save version 4. Servers still running older code can't load it, so restart all servers when publishing this.

## Live NPC Diorama

- **What others can see:** `HostingService` writes the game selected on the PC to the plot's Model as `ShownGame` (type, skin, and updates with their spots) and `ShownPlayers`. `src/shared/ShownGame.luau` writes and reads that text. The game's title isn't included, because player-written titles have to be filtered before other players see them.
- **When it shows:** `MiniatureController.luau` runs on each client. It builds a miniature for every studio within 130 studs of the camera, rebuilds it when `ShownGame` changes, and removes it out of range. They move 30 times a second, and only while on screen.
- **Building it:** `GameMiniature.luau` uses the same world builders as the PC preview, then shrinks the result to fit 44 x 20 x 28 studs. Size, lean, and height above the roof are at the top of the file. It starts 17.5 studs up, so a taller roof would need `BOTTOM` raised.
- **Who plays:** `GameCrowd.MakeWalkers` moves everyone, the same as the crowd in the playable games. `FriendAvatars.luau` loads three of the owner's friends at random. Plain runners stand in until they load, or if they can't.

## Neighbor Play Kiosks

- **The sign:** `KioskService.luau` puts one up while a studio has a published game. `KioskSign.luau` builds it just outside the fence, left of the path when facing out (`Config.KIOSK_OFFSET`). To move it, tag a part `KioskSpot` in the studio template. The sign stands on the ground below that part and faces the way its Front does.
- **What it shows:** The server raises `KioskRevision` on the sign when something on it changes, and nearby clients ask for the details with `GetKiosk`. `KioskFace.luau` draws the cover, or the game as it looks now if it has none. Titles go through Roblox's text filter first. Until that answers, the sign shows the game type's default title.
- **Visiting:** `StartVisit` sends the owner's live version, skin, spots, extras, and PC tiers. `PlaytestController` runs the visit on the visitor's client, far from the map. It never calls `StartPlaytest` or `FinishPlaytest`, so visits give no Launch Hype and never finish updates. It ends if the owner leaves or moves.
- **Likes:** Saved with the game as a list of user IDs, up to `Config.MAX_LIKES`. Replacing a game starts again from zero. Players can like or tip only games they have played in this server.
- **Tips:** `SendTip` uses numbers that go up by one, like hardware orders, so sending one again after a lost reply doesn't pay twice. Amounts and the wait between tips are in `Config`. The two players' saves are separate, so a server crash right after a tip could keep one side of it and not the other.
- **Saving:** Save version 5. Servers still running older code can't load it, so restart all servers when publishing this.

## Hire Dev Roles

The first four can be hired from the office on, and the rest from the glass office on. `unlockLevel` in `Team.luau` sets this, and the Team window shows only unlocked roles.

| Role | Price | Bonus |
| --- | --- | --- |
| Scripter | $8,000 | Updates take 25% less time, on top of the CPU |
| Builder | $12,000 | Four updates to choose from instead of three |
| Artist | $18,000 | The hot skin earns +35% cash instead of +20% |
| Sound Designer | $25,000 | 3 more players want to join each game |
| Game Designer (glass office) | $500,000 | Every game earns $3 more per player |
| Marketer (glass office) | $800,000 | 15% more players want to join every game |
| Community Manager (glass office) | $1.2 million | The rush after a launch lasts 50% longer |
| Server Engineer (glass office) | $1.5 million | Servers hold 10% more players |

- **Where to change them:** Prices and wording are in `src/shared/Team.luau`, and the bonus sizes are in `Config`.
- **Hiring:** The Team button is under Properties on the office PC. `HostingService` checks the PC, then `TeamService` checks the office and the cash. Hiring someone twice charges once.
- **Desks:** `OfficePlot` has four models tagged `TeamDesk`, each with a `RoleId`. `TeamController` needs the parts named `Seat` (the person sits on top, facing its Front) and `Screen` (the picture goes on its Front).
- **People:** The server puts `Team` and `TeamTask` on the plot. Each client builds the people within 90 studs, so neighbors see them too. `TeamPeople.luau` has their looks, and `TeamScreens.luau` has what's on their monitors.
- **Floor space:** `PlacementBounds` is now 21 x 19.5 studs. Anything saved outside it comes back to the owner's hands as a box when they next join.
- **Saving:** Save version 6. Servers still running older code can't load it, so restart all servers when publishing this.

## Wall Covers and Plaques

- **Visits:** Each player in a game adds one visit every `Config.VISIT_SECONDS` (10, a placeholder). A real neighbor adds one the first time they play a game in that server. With 4 players, 100 visits take about 4 minutes and 1K about 40. With 40 players, 100K take about 7 hours and 1M about 3 days.
- **Two counts:** Each game has its own visits, which end when it's replaced. The studio's total never goes down, and the plaques use that one, so they survive replaced games and moves.
- **Frames:** The `Slot` on a `CoverDisplay` part is the game's place in My games. An empty slot leaves the frame dark. `WallCovers.luau` draws within 60 studs, using what the Play Now sign already fetched, so titles are filtered. Keep the part wide enough for a 16:9 picture with a caption below.
- **Plaques:** `PlaqueService` colors the `Plate` once it's earned. The template's own look is the unearned one. The milestones are in `src/shared/Visits.luau` and must match the `Visits` attributes.
- **Saving:** Save version 7. Servers still running older code can't load it, so restart all servers when publishing this.

## Second Rebirth and Tycoon

All numbers are placeholders.

- **Building:** `ServerStorage.StudioPlot`, a 38 x 36 stud brick loft. It was first built as a second rebirth; it's now building 4. See [Ten Buildings](#ten-buildings).
- **Reward:** A fourth game slot (`Portfolio.luau`), Tycoon games, and about twice the equipment floor.
- **Template:** `StudioPlot` has the same contract as `OfficePlot`, with four `CoverDisplay` frames and its own `DeliverySpot`. The building itself is the `Loft` model, which can be restyled freely.
- **Tycoon rules:** Step on a button to buy it. Droppers make bricks, and the collector pays for them. Buying everything completes the game, in about two and a half minutes with every update. There's no Launch Hype, like the Simulator.
- **Where things are:** `TycoonWorld.luau` builds the factory and lists every button, price, and spot. `TycoonBelt.luau` moves the bricks for the preview, miniature, pictures, and the playable game. `TycoonRun.luau` has the rules.
- **Earnings:** $7 per player, +8 demand, and updates at 8 times the obby's prices. All nine updates add 24 players and $12 per player.
- **Choices:** The Brick Upgrader and Golden Statue each have three spots. The extras are Starter Cash and a 2x Cash Pad. The event is Brick Rush.
- **Visitors:** Someone already playing when an event starts has to leave and come back to get it. The Simulator works the same way.

## Horror

Unlocked by the glass office. Walk into an old house at night, find the keys, and leave by the back door.

- **Files:** `HorrorPlan.luau` has the room layout, key spots, and the paths monsters walk. `HorrorWorld.luau` builds the house: without a roof for the PC and the floating miniature, and closed in for playing. `HorrorFigures.luau` has the Lurker, doll, and ghost. `HorrorRun.luau` is the playable game, and `HorrorPreview.luau` is the one on the PC.
- **Keys:** Three, or four with the East Wing. They're in different rooms each run.
- **Updates:** The Lurker chases players it sees, and gives up on ones hiding in a closet. The Creepy Doll moves only while nobody is looking. The Haunted Portrait jumps out. The Fuse Box must be switched on before the door opens. The Secret Room is behind a bookcase. Flickering Lights, Thunderstorm, and East Wing change the house itself.
- **Getting caught:** The monster's face fills the screen for a moment, then the player is back at the front door with their keys. Nothing is lost.
- **Camera during a scare:** It is set last in every frame with `BindToRenderStep`. Setting it once doesn't work, because the normal camera takes over again.
- **Extras:** Glowing Keys and Nightmare Mode. The launch event is Lights Out.
- **Lighting:** Always night, in every skin. `ThemeSky.Apply` has an `isNight` option.
- **Sounds:** None yet.

## Motion Capture

Built into the production studio. The player picks a move on the stage, their avatar performs it for 6 seconds, and the people in that game do it from then on. Each game can have one move, worth +$5 per player. Recording is free and can be redone at any time.

- **Moves:** `Moves.luau` lists all six. Avatars play Roblox's own animations, so nothing was uploaded. Blocky people and friends' avatars in games follow the poses in the same file, which are close to the real animations. A new move needs both.
- **Where people do them:** In the playable game and the floating miniature, including for visitors. In an obby they do it at the finish, because they could be in the middle of a jump. In other games everyone stops for it now and then. The PC preview doesn't show moves.
- **Server:** `MocapService.luau` checks the stage, the distance, and the game, then `HostingService.SetMove` saves it. While recording, the plot has a `MocapMove` attribute, so everyone nearby sees the lights and the screen.
- **Client:** `MocapController.luau` runs the stage and the camera, `MocapWindow.luau` is the window, and `MocapScreen.luau` draws the stick figure from where the avatar's joints really are.
- **Stage model:** `MocapStage` has the `MocapStage` tag. Keep the parts named `Spot` (where the player stands, facing its Front), `Screen` (the picture goes on its Front), `CameraRing`, and `Beacon`. Later buildings need a copy of it, or their players can't change their moves.
- **Saving:** `move`, with each game. The save version didn't change, because a missing or unknown one just means no move.

## Ten Buildings

**Plan, approved by the user.** Buildings 1 to 7 are built. Costs for 8 to 10 are placeholders, to tune as each one is built.

| # | Building | What's new there | Cost |
| --- | --- | --- | --- |
| 1 | Shack | Obby, one game | Free |
| 2 | Garage | Second game | $10,000 |
| 3 | Office | Simulator, team, third game | $75,000 |
| 4 | Loft | Tycoon, fourth game | $400,000 |
| 5 | Warehouse | Server racks, 50% more players want to join | $1.5 million |
| 6 | Glass office | Horror, four more people to hire | $5 million |
| 7 | Production studio | Motion capture stage, fifth game | $10 million |
| 8 | High-rise | FPS | $30 million |
| 9 | Downtown tower | First floors bought with cash | $120 million |
| 10 | Tech campus | A skyscraper in the middle, with buildings around it to buy in any order | $400 million |

- **Moving up (built):** Finish the building's goals, then pay the cost. Games, team, cash, and hardware come along. Placed hardware arrives as a delivery, and a hand-built server keeps its parts inside its box. Cables don't come along, so the server needs plugging in again.
- **Where things are:** `Buildings.luau` lists every building's template, cost, wording, and goals. `GoalService.luau` measures goals and keeps the best each has reached, as `Goal_` attributes on the player. `GoalPanel.luau` is the checklist, and its hints are the starter guide. Small screens show only the next goal.
- **Levels:** `BuildingLevel` is 0 for the shack, 1 garage, 2 office, 3 loft, 4 warehouse, 5 glass office, 6 production studio. The PC gets its software at the garage. Team and hardware orders start at the office.
- **Saving:** Save version 9. Older saves move from rebirth levels to buildings when they load, so office owners stay in the office. Servers still running older code can't load it, so restart all servers when publishing.
- **Garage template:** `GaragePlot` has the `OfficePlot` contract and prewires, two `CoverDisplay` frames, and its own `DeliverySpot`. The building itself is the `Garage` model, which can be restyled freely.
- **Town lots (built):** All eight lots are 104 x 92 studs, so every building up to the downtown tower fits on the plot a player starts with. The town island and main road run farther west for them. Small buildings stand near the street with a yard behind. The marker is 51 studs from the middle of the road, so a deep building sits farther back from its own pivot, as `WarehousePlot` does.
- **Front fence:** Each lot's `FrontFence` model is hidden while its building has the `OpenFront` attribute. `MiniatureOffset` on a template moves the floating game above a taller roof.
- **Warehouse template:** `WarehousePlot` has the `StudioPlot` contract: tags, prewires, four `CoverDisplay` frames, and a `DeliverySpot`. The building itself is the `Warehouse` model, which can be restyled freely.
- **Glass office template:** `GlassPlot` is `WarehousePlot` with a new building, so equipment positions, prewires, and wall frames are the same. The building is the `GlassOffice` model, which can be restyled freely. The first four team desks are downstairs on the right, and the four new ones are on the balcony above them, up the stairs at the back. The lounge and meeting room are only decoration.
- **Production studio template:** `ProductionPlot` is `GlassPlot` with a new building, a fifth `CoverDisplay` frame, and the `MocapStage`. The building is the `ProductionStudio` model, which can be restyled freely: an office on the right and a soundstage on the left. It is 86 studs wide, close to the most a lot can hold. `PlacementBounds` is a little narrower, to keep equipment out of the soundstage.
- **Server racks (built):** The `server_rack` ($5,000) holds 6 servers of any kind. The `rack_server` ($12,000) holds 40 players and only goes in a rack. Both are ordered on the PC from the warehouse on, which `unlockLevel` in `Catalog.luau` sets.
  - **Using one:** Point at a rack while carrying a server, or moving one in Edit Layout, and it snaps to the nearest free slot. On touch, stand near the rack. Moving a rack takes its servers along.
  - **Cables:** A rack needs one power and one network cable, and its servers share them. The second socket of each kind leads to the next rack.
  - **Code:** `Racks.luau` finds racks and free slots. A server in a rack has `RackId` and `RackSlot` attributes, and its saved placement has the same two. `WiringService` links it to the rack. The same code runs shelves.
  - **Model:** `HardwareTemplates.ServerRack` faces `-Z`, with a `RackSlot` attachment where the bottom of each server goes. Cables run from its roof down the back, through the `CableGuide` points.
- **Equipment shelf (built):** `equipment_shelf` ($200) holds 3 servers, switches, or power strips, which keep their own cables. It uses the rack's snapping, attributes, and saving, with `DeviceType` `Shelf`. It's sold at the back of the hardware store, and on the PC from the office on.
  - **In every building:** Each studio template has one named `Shelf` with the `DeviceId` `shelf_1`, and `server_1` starts on its top board. It belongs to the building, so it stays behind on a move. Shelves and racks a player bought arrive boxed, with their equipment back in place once they're put down.
  - **Model:** `HardwareTemplates.EquipmentShelf` is 3.6 studs tall, which keeps it under the wall covers. Replacing it means replacing the copy in each template too.
- **Campus:** Skyscraper (floors light up as they're bought), server hall, power and cooling plant, game studios, motion capture stage, esports arena, visitor center, and a park. It goes in a new district outside town with eight large lots. Far-away campuses show as simple versions.
- **Skyscraper look:** Based on the user's five photos of 270 Park Avenue in New York. Keep the shapes, but use the player's studio name, and no real company's name, logo, or flag.
  - **Base:** The tower sits on dark bronze columns that fan out from a few points at street level, with rounded inner corners. Between them are big triangles: dark dimpled metal at the top, sloped glass below.
  - **Entrance:** A tall glass lobby with warm light, under a thin, curved, pale bronze canopy. Wide curved steps lead up from a pale stone plaza with bronze bollards, railings, and three flagpoles.
  - **Broad sides:** Tall vertical strips of bronze and dark blue glass, all the way up.
  - **Narrow sides:** Large bronze diamond braces over dark glass.
  - **Top:** Five tiers step in as they rise. The top two glow warm gold at night.
  - **Night:** Floors light up warm as they're bought, and thin lines of light run up the fins.
- **Skyscraper model (built):** `ServerStorage.CampusTower`, about 600 studs tall on a 230 x 181 stud plaza, with floors 11 studs apart so it looks huge beside an avatar. Doors, steps, and the desk are human-sized. It has about 2,000 parts. Nothing places it in the game yet. Its pivot is at the middle of the lobby floor, and the entrance faces -Z. The lobby is open to walk into. `StudioNameSign` is over the front entrance and `BackNameSign` is its copy at the back, which `PlotService` doesn't fill in yet. Each `WindowLight` has a `Floor` number, for lighting floors as they're bought.
- **Campus island (built):** `Workspace.CampusIsland` is east of town. The main road crosses a bronze arch bridge to it. It has streets, three roundabouts, a shore path, and eight empty lots of 300 x 380 studs. The sea was extended so no edge shows from it.
- **Campus lots:** `Workspace.CampusLots` holds `Lot1` to `Lot8`. Each is an invisible marker: put a tower's pivot on it and the entrance faces the avenue. Nothing uses them in the game yet. All eight towers standing at once ran at 60 frames a second on a Mac; phones are untested.
- **Stages:** 1. Goals, moving without resets, and the garage. 2. The campus district and the skyscraper's outside. 3. Buildings 5 to 9. 4. Campus buildings and skyscraper floors. Balance after stage 1 and again at the end.
- **Playing a game is its own place (built):** `JoinScreen.luau` covers the trip each way and hides every studio window until the player is back. The town unloads while they're away, but studios don't, because `PlotService` marks them `Persistent`. Don't use `ReplicationFocus` for this: it stops the server seeing where the player is, which breaks Launch Hype.

## Balancing

**First pass, done after stage 1.** Tested with a simulation that uses the real tables, not with real players. Estimated time in each building:

| Player | Shack | Garage | Office | Loft, every game finished |
| --- | --- | --- | --- | --- |
| Quick | 10 min | 13 min | 14 min | 11 min |
| Average | 16 min | 14 min | 22 min | 24 min |
| Relaxed | 25 min | 13 min | 31 min | 51 min |

In the loft, meeting the goals and saving for the warehouse takes about 18, 25, and 37 minutes.

**Second pass, for buildings 5 to 7.** Estimated time, from moving in to being ready for the next building:

| Player | Warehouse | Glass office | Production studio, everything finished |
| --- | --- | --- | --- |
| Quick | 27 min | 34 min | 20 min |
| Average | 31 min | 39 min | 23 min |
| Relaxed | 38 min | 45 min | 48 min |

An average player gets to the glass office after about 1 hour 50 minutes of play. The warehouse asks for 225 players at once, because demand there tops out at about 270. Horror updates cost 150 times an Obby update. With everything finished, the glass office earns about $10,000 a second and the production studio about $18,000, which building 8's cost should follow.

- **Before:** An average player spent 3 minutes in the garage, then 51 in the office buying 17 identical servers.
- **Demand:** GPUs bring +2, +5, and +9 players to each game, down from +4, +12, and +26. They multiplied with every game, so they made all other upgrades pointless.
- **Servers:** A hand-built server holds 16 players, up from 8, and costs $1,000 with its case. An average player reaches the loft with about 8 servers, down from 22.
- **Updates:** Simulator updates cost 8 times an Obby update, and Tycoon updates 25 times.
- **Where the numbers are:** `Config.UPDATE_COSTS`, `GameTypes`, `PartsCatalog`, `Catalog`, `Team`, and `Buildings`.

## PC Building and Models

**Read first:** [`pc-server-building.md`](pc-server-building.md) (design, code risks, build order). Cards are in `planned.md`.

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
- **Cable routing:** if the straight way is blocked, `CableRoute` searches a 0.4-stud grid for a clear path and `CableRope` settles the cable along it. Only parts with `CanCollide` count. `WiringService.RefreshCables` lays nearby cables again after equipment is placed or moved, so call it from any new code that does either.
- **Port direction:** point a port attachment's front (`-Z`) out of the machine and the plug follows its exact angle. Otherwise the nearest face of its part is used.
- **PC ports:** `pwr_in` and `eth_1` now sit on `UpgradeTower.PortPanel` (power supply inlet and motherboard Ethernet), not on the monitor. IDs are unchanged, so saved cables still load.
- **Cable guides:** a port attachment can have `CableGuide1`–`CableGuide3` Vector3 attributes, in its host part's space. `CableGeometry` runs the cable through them, which keeps it from cutting through the machine.
- The office's old desk tower and the old monitor sockets are kept in `ServerStorage.RetiredArt`.
- Detailed: server motherboard, server RAM, all PC RAM, and the PC tower's motherboard. Many small shapes are merged into two unions per model so they stay cheap. Edit them directly in Studio.
- Still plain: the monitor, keyboard, and wall panels.
- The user wants parts to look like their real versions. Blender 5.3 is installed on the Mac, but imports create permanent Roblox assets, so ask before uploading.

**Step 4 — Dev PC upgrades (done, needs a person to playtest):**
- An open tower beside the desk (`Computer.UpgradeTower` in `StarterPlot` and `OfficePlot`) holds three slots: `pc_ram`, `pc_cpu`, `pc_gpu`. The prompt is `F`, the same screen as servers.
- An empty slot means the original part is still there, so the PC always works. A new part swaps in with one click, and only if it is a better tier. The old one goes to the player's spare parts.
- RAM sets the highest version that can be built (`PC_STARTING_MAX_VERSION` = 2 with the original RAM). CPU shortens the update time (`UPDATE_SECONDS`, 10 to 60 seconds by version). GPU adds demand.
- CPU and GPU only work while the PC is cabled to a wall outlet. The potato can't run them.
- Updates are charged at the start and finish later in `HostingService.finishUpdate`. If the player leaves partway, the update saves as finished.
- `BuildRules.EvaluatePc` holds the rules. `BuildService.GetPcStats(player)` gives the live result.
- The PC is a stand-in machine in `BuildService` with `isPc = true`. It is not a saved item, but its parts are saved with `machineId` = `pc_1`.
- Automated Studio playtest passed for buying, fitting, swapping, updates, and wall power. Rejoining with a fitted PC is untested.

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

## Older Studio Notes

- **Server case and parts (Team Create, December 31, 2026):** Built with Roblox's official Studio connector. On macOS it is inside the Studio app: `/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP` (stdio, Studio must be open). Moved `StarterServerDisplay` 1.4 studs left to share its counter with the new `ServerChassisDisplay`.

*(Older Round 1–2 notes are preserved in Git history and [`done.md`](../done.md).)*

- **Team Create version 25:** Added the entrance nameplate. Top-right HUD rename button filters and updates both the HUD and entrance sign (blank input and rapid repeat submissions rejected).
- **Team Create version 23:** Added sloped wooden roof with opening, exposed rafters, uneven/staggered boards, and nailed repair patches on `StarterPlot.Shack`.
- **Team Create version 21 (Builder):** Saved grounded wall outlet and rear I/O panels; solo-tested initial power state, manual wiring, and rotated purchase template.

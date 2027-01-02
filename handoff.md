# Handoff

The shared to-do list for two people: the **Coder** (`src/`, Rojo) and the **Builder** (Studio, Team Create).

1. **Start:** `git pull`, read this page, and put your name on a task.
2. **Finish:** Remove the task here, move its board card, and add anything the other person now needs to do.
3. **Push:** Commit and `git push` so the other person sees it.

Keep this page to one screen. Details go in [`references/how-it-works.md`](references/how-it-works.md).

## Working On Now

| Role | Who | Task |
| --- | --- | --- |
| Coder | – | – |
| Builder | Brian, while Dom is away | – |
| Connected to Rojo (one person at a time) | – | – |

## Coder To-Do

- [ ] **Dedicated source onboarding:** Teach players to connect `wall_power_1:pwr_1` to `server_1:pwr_in` now that the server starts unplugged. The player can then connect Ethernet directly or use the powered wall router.
- [ ] **Placement ghost faces:** Keep the starter server's front marker on local `-Z` and move its Power/Ethernet preview dots to local `+Z`. Keep the switch dots on `-Z` and the power strip sockets on `+Y`.

## Builder To-Do

- [ ] **Look at the team desks:** Four are new in `OfficePlot`, along the left wall as you walk in, and `GlassPlot` has four more upstairs. `PlacementBounds` in the office is narrower to make room. Restyle them freely, but keep each `TeamDesk` tag, its `RoleId`, and the parts named `Seat` and `Screen`. [Notes](references/how-it-works.md#hire-dev-roles)
- [ ] **Look at the garage, loft, warehouse, glass office, and production studio:** `GaragePlot`, `StudioPlot`, `WarehousePlot`, `GlassPlot`, and `ProductionPlot` are new in `ServerStorage`. Restyle the `Garage`, `Loft`, `Warehouse`, `GlassOffice`, and `ProductionStudio` models freely, but keep the tags, attributes, and equipment. [Notes](references/how-it-works.md#ten-buildings)
- [ ] **Look at the bigger town lots:** All eight are 104 x 92 studs now, and the road and island run farther west. Keep each lot's `FrontFence` model and the `PlotSpawns` markers. [Notes](references/how-it-works.md#ten-buildings)
- [ ] **Look at the campus island and skyscraper:** `CampusIsland` is new in `Workspace`, and `CampusTower` in `ServerStorage`. Restyle them freely, but keep `CampusLots`, the tower's name signs, and the `Floor` numbers on its windows. [Notes](references/how-it-works.md#ten-buildings)
- [ ] **Look at the Play Now signs:** They work now, as a wooden sign outside the fence by each path. To move one, tag a part `KioskSpot` in the studio template. If you want to model a nicer sign, agree on the board size with the Coder first. [Notes](references/how-it-works.md#neighbor-play-kiosks)
- [ ] **Look at the wall frames and plaques:** New in `StarterPlot` and `OfficePlot`, in a model named `WallDisplays` on the back wall. Move or restyle them freely, but keep the tags and attributes. [Notes](references/how-it-works.md#wall-covers-and-plaques)
- [ ] **Try the new cable routing:** It is pushed now. In a fresh playtest, drag cables around the desk and place equipment on top of them. Details are in `testing.md`.
- [ ] **Try the PC upgrades:** Fit each GPU, CPU, and RAM, then look at the PC preview and play your game. Note any scenery or glow to change; it is all in `src/client/GameGraphics.luau`.
- [ ] **Try the 12 skins:** Pick each one on the PC and play it. Compare with the [palette sheet](references/theme-palettes.md) and note anything to change; every color and sky is in `src/shared/Themes.luau`.

## Questions to Decide

- **Leaderboard and donation boards:** Waiting for reference pictures. Don't build any before then.
- **Furniture store:** Keep or remove the "some assembly required" and arrow stickers?

## Rules We Agreed On

- The Builder never edits scripts in Studio, because Rojo overwrites them.
- The main game loop comes first. Prices are placeholders until balancing.
- Nothing tedious: fitting a part is one click, and parts never break. Bugs and ratings are on hold.
- Servers have no GPUs. Server racks start at the warehouse.
- Studio builds are edited in Studio, with no build scripts in this repo.
- Ask before uploading a new kind of model, because uploads are permanent.

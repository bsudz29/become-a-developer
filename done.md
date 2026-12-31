# Done — Become a Developer

Archive of verified completed work. Paired with [`ideas.md`](ideas.md), [`planned.md`](planned.md), and [`testing.md`](testing.md) on [`board.html`](board.html).

---

## Core Loop

- [x] **Expanded starter garage (`ServerStorage.StarterPlot`):** Roomy 24 × 20 stud garage with 11-stud walls, a wide roll-up doorway, 21 × 13.2 stud clear placement area, and a clear sightline from the door to the cracked monitor and potato cord (TC v18).
- [x] **Potato-powered PC & grounded wall outlet:** Removed the starter car battery beside the server, replaced the wall power box with a grounded duplex outlet (`wall_power_1`), and left the starter server unplugged at spawn (TC v21).
- [x] **Publish & hosting loop:** Publish from the plot computer, release updates, simulate NPC demand/viral spikes/queue overflow, earn cash per tick, and auto-admit queued NPCs when new hosting capacity comes online (`HostingService.luau`, `EconomyService.luau`).
- [x] **Walk-in hardware store:** Open from the start with Inspect/Buy `ProximityPrompt`s on catalog-backed displays (`StoreService.luau`, `Catalog.luau`).

---

## UI & UX

- [x] **Computer-driven publishing & 3D monitor:** Replaced the HUD **Publish First Game** button with a prompt directing players to their plot computer. **Publish Game** lives on the computer before release; the 3D `Computer.Screen` shows the game title and live NPC count (`0` when empty).
- [x] **Full-screen desktop OS:** Mouse/touch-accessible warm-putty desktop OS with `Modal = true` cursor unlock in first person (restored on `Esc`/`X`), editable game title, and live stats for players, queue, revenue/tick, online servers, and network status (`ComputerScreenController.luau`).
- [x] **PC app launcher & live analytics:** The PC opens to **Games**, **Analytics**, and a locked **Shop**. **Games → Obby** opens the existing publish/update flow and animated preview. Analytics shows live players, queue, earnings per second, and hosting status. Verified publishing, the first update, Ethernet disconnect/reconnect, and launcher navigation on an emulated iPhone in Studio.
- [x] **3D obby preview & single Update Game button:** Left pane renders a looping 3D `ViewportFrame` + `WorldModel` runner following exact course coordinates; right pane uses a single **Update Game** button with the current cost directly below (`ComputerScreenController.luau`, `ObbyVersions.luau`).
- [x] **Classic indie UI restyle:** Moved `ComputerScreenController.luau`, `StatusHUDController.luau`, and `PlacementController.luau` to a cohesive warm-putty/slate palette with crisp borders and `SourceSans` typography.
- [x] **Studio renaming & entrance nameplate:** Top-right HUD rename button filters and updates both the owner's `StudioName` attribute and `StarterPlot.Shack.EntranceSign.StudioNameSign` (TC v25, `4f074b4`).
- [x] **Wiring interaction & feedback:** Dragging plugs, compatible socket highlights (gold Power / blue Ethernet), cancel/unplug with mouse and touch, separate `PWR`/`NET` indicators, offline reasons, and slot counts.
- [x] **Solid 3D rubber cables & plug heads:** Replaced semi-transparent `Beam` ribbons with opaque cylindrical `Rubber` catenary cords, floor clamping, and molded Power/RJ45 plug heads (`WiringService.luau`, `WiringController.luau`).
- [x] **Plot-wide cable reach & port snapping:** Removed the 18-stud limit for compatible ports on the owner's plot. Click, drag, and touch use the same port selection, pluggable targets stay highlighted while the player moves the camera, and the preview shares socket alignment, sag, and floor clearance with connected cables. Verified a 68.6-stud Ethernet run and reconnect in Studio.

---

## Systems & Mechanics

- [x] **PC building 1 — Foundation:** Removed the unused `UpgradeGame` remote, added live server capacity and boot problems (`WiringService.SetServerState`), and added save v2 with v1 migration and item locations. Playtested in Studio.
- [x] **2-player joint playtest:** Both developers completed the joint playtest in the shared place (reported December 31, 2026).
- [x] **Starter plot & ownership assignment:** Grayboxed `ServerStorage.StarterPlot` and `Workspace.PlotSpawns`; `PlotService.luau` reserves free markers per player, clones plots, reuses on respawn, cleans up on leave, and validates ownership server-side.
- [x] **Physical wiring & wall source units:** `(deviceId, portId)` graph with plot ownership, port compatibility, occupancy validation, and double-count prevention (`WiringService.luau`). Dedicated wall units (`wall_power_1` outlet and `wall_network_1` switch) wired and smoke-tested.
- [x] **10-stage obby expansion track (first pass):** Expanded `ObbyVersions.luau` to 10 cumulative stages (`Base Obby` → `Crown Island`) rebuilt from the server's published version, wired through `HostingService.ReleaseUpdate`, with spaced update costs in `Config.luau` (`$45` → `$2,800`).
- [x] **Store purchases, rotation & placement:** Catalog displays, proximity/unlock/balance validation, double-purchase lock, carry visual, click-to-place, floor-flush `0°/90°/180°/270°` rotation, and dynamic `WiringService.RegisterDevice` (`StoreService.luau`, `PlacementController.luau`).
- [x] **Plot Layout Edit Mode:** `Edit Layout` toggle to move/rotate owned `Server`/`Switch`/`Outlet` hardware inside plot bounds (excluding fixed `WallSources` units), safely disconnecting attached cables on the server (`PlacementController.luau`, `StoreService.luau`, `WiringService.luau`).

---

## Studio & Visuals

- [x] **Shack weathering & lighting pass:** Sloped wooden roof with opening and exposed rafters, staggered/uneven planks, narrow seams, crooked roof patch, repair board, and doorway/desk/monitor lighting (TC v15, v23).
- [x] **Shack fixture mounts & scrap decor:** Attached both overhead fixtures to the new roof, bracketed the doorway and desk lamps, and added a rusty parts shelf with a small scrap pile against the opposite wall. Verified in a Studio playtest and saved to Team Create v33.
- [x] **Hardware model upgrades:** Detailed server (drive trays, status strip, rear service panel), organic potato (copper/zinc contacts, clip, curved lead), and refined monitor frame, keyboard, and corner crack (TC v15).
- [x] **Recessed rear I/O & wall outlets:** Replaced floating markers with recessed amber power sockets and blue RJ45 jacks on rear I/O panels for the PC, starter server, and `StarterServer` template + store display (TC v21).
- [x] **Hardware store redesign:** Matte charcoal, slate, and warm wood finishes, softer recessed ceiling/shelf lighting, clearer glazing, lit display plinths, unobstructed aisles, and intact `StoreDisplay` tags (TC v15, v18).

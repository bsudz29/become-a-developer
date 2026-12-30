# Game Plan — Become a Developer

Use this document to track game design and implementation tasks. Commit and push updates to `game-plan.md`.

---

## Core Loop

### Starter plot — the potato-powered starter garage

Every new player starts with their own run-down, roomy **small starter garage** (roughly 24 × 20 studs — plenty of floor space for expansion servers, switches, outlets, and layout editing without feeling cramped), a working computer plugged into a potato, and a tiny rusty server. From the doorway, players should see the cracked screen and be able to follow its power cord straight to the potato.

### Develop, publish, and expand

- [ ] Start with the potato powering the PC and a realistic **wall power outlet** feeding the starter server (remove the car battery beside the server). Teach players to plug power into the outlet and Ethernet into the network source/PC to bring their first game online.
- [ ] Let players publish their first obby from the plot computer and return to release updates. Show NPCs joining the game, generating revenue as they play, and queuing when the servers are full.
- [ ] Let players reinvest their earnings in servers, networking gear, and power equipment. Admit waiting NPCs as soon as newly installed hardware brings more hosting capacity online.

### Buy hardware at the store

- [x] Open the walk-in hardware store from the start and provide Inspect/Buy prompts on purchasable displays.
- [ ] Guide new players from publishing their first game to buying their first upgrade at the store and installing it back on their plot.

---

## UI & UX

### Interactive computer OS

- [x] Replace the HUD's **Publish First Game** button with a prompt directing players to their plot's computer.
- [ ] Put **Publish Game** on the computer before the first release. Keep the game title and live NPC player count readable on the 3D monitor, with `0` when nobody is playing.
- [ ] Let players open the **full-screen desktop OS** with mouse or touch. Release the cursor in first person (`Modal = true`) and restore camera lock on close (`Esc` or `X`). Show live player count, queue, revenue per tick, online servers, and network status in the OS.

### Published obby preview and updates

- [ ] On the left, show a looping 3D preview of a character running and jumping through the current obby. Prototype it in a `ViewportFrame` with a camera that follows the runner and frames new sections as the course grows.
- [ ] On the right, use a single **Update Game** button in place of **Release Update** and **Upgrade Game**. Show the current update cost directly below the button.
- [ ] Make each successful update add a visible change to the preview. Use the extra space in 3D for branching paths, taller sections, and larger obstacles alongside smaller additions like checkpoints and menu details. Keep earlier additions visible and call out the newest one when the preview refreshes.

### Equipment and wiring feedback

- [x] Support picking up a plug, dragging a sagging `Beam`, highlighting compatible sockets (gold Power square / blue Ethernet circle), cancelling, and unplugging with mouse and touch.
- [x] Show separate `PWR` / `NET` indicators, offline reasons, and slot counts.
- [x] Replace semi-transparent glowing `Beam` cables with solid opaque rubber 3D catenary cords, floor clamping, and molded Power/RJ45 plug heads (`WiringService.luau`, `WiringController.luau`).
- [ ] Replace floating markers with recessed **Power** sockets and **RJ45-style Ethernet** jacks placed in **realistic locations** (rear/back I/O panels on servers and computers, not stuck on the front face). Show cords plugging directly into realistic wall **outlet** and **network** source units. Add cable motion and cable management once core interactions feel right.

### Visual polish, models & lighting

- [ ] **Shack detail & lighting pass:** Upgrade wood plank detail, narrow gaps, crooked roof patch, mismatched repair board, props, and Studio lighting (moody dim interior vs. warm doorway light and monitor glow).
- [ ] **Model upgrades:** Heavily improve the **Server** (bezel, vents, drive bays, LED strip, clear front/back port panel) and the **Potato** (organic lumpy shape, mismatched metal prongs, clips/cord), plus monitor/keyboard polish on the **Computer**.
- [ ] **Hardware store redesign:** Overhaul `Workspace.HardwareStore` from a rough blockout into a clean, well-lit retail store with realistic shelving, lit display plinths, and clear department signage (CPUs, GPUs, RAM, Servers & Racks, Networking & Cables, Power, Cooling).

---

## Systems & Mechanics

### Starter plot & assignment

- [x] Graybox `ServerStorage.StarterPlot` (`Shack`, `Computer`, `Server`, `EntranceSpawn`, `PlacementBounds`) and `Workspace.PlotSpawns` in Team Create.
- [x] In `src/server/PlotService.luau`, reserve a free plot marker per joining player, clone `StarterPlot`, reuse on respawn, destroy and release on leave, and validate ownership server-side.
- [ ] **2-player joint playtest:** Verify separate plots, independent store purchases, respawns, slot reuse after leave, doorway camera framing on desktop/mobile, and collision clearance.

### Physical wiring, sources & hosting

- [x] Track connections by `(deviceId, portId)` in `src/server/WiringService.luau`; validate ownership, compatibility, occupancy, and reach; support connecting/unplugging power and Ethernet in either order without double-counting servers.
- [x] Simulate NPC player demand, viral spikes, queue overflow, immediate admission when servers come online, and cash earnings in `src/server/HostingService.luau` + `src/server/EconomyService.luau`.
- [ ] Transition starter and expansion wiring to dedicated plot **Power Source** units (breakers or outlets) and **Network Source** units (routers or modems).
- [ ] Persist plot layout, owned equipment, and valid cable connections across sessions.

### Game update progression

- [ ] Extend the authored upgrade track beyond the current five features. Give each release a distinct addition and group later releases into course expansions so there is room to keep building on the same obby. Use the server's published version to rebuild the same cumulative preview whenever the player reopens the computer.
- [ ] Space upgrades farther apart by tuning prices against expected hosting income. Keep the first upgrade reachable, then increase the earnings needed between releases so the first burst of revenue cannot buy six upgrades back to back. Check pacing at starter capacity, during a viral spike, and after adding servers.
- [ ] Reuse the hosting service's update cost and release action. Charge once for a successful release and advance the preview after the server confirms the new version. Keep the version and preview unchanged if the update fails.
- [ ] Verify that publishing shows the base obby, consecutive updates add distinct features, and those features remain visible after closing and reopening the computer. Tie later update progression to the CPU, GPU, and RAM benefits below.

### Store purchases, placement & layout editing

- [x] Catalog-backed store displays (`StoreDisplay` + `ItemId`), proximity/unlock/balance validation, double-purchase lock, carry visual, and dynamic `WiringService.RegisterDevice` on placement (`Catalog.luau`, `StoreService.luau`, `PlacementController.luau`).
- [ ] **Fix server rotation:** Ensure pressing `R` / tapping Rotate visibly rotates a directional preview (front face + port locations + live `0°/90°/180°/270°` angle) and rotates the placed model's actual facing cleanly flush with the floor.
- [ ] **Plot Layout Edit Mode:** Let players pick up, move, and rotate already-placed hardware (`Server`, `Switch`, `Outlet`, and later desks/racks) inside their own plot bounds. Safely disconnect (or re-validate reach on) attached cables on the server and recalculate power/network capacity.
- [ ] Add an end-to-end test covering unaffordable purchases, rapid double-confirmations, and buying/carrying/wiring a second server (including how players get extra power/Ethernet ports).

### Hardware upgrades

| Equipment | Gameplay effect |
| --- | --- |
| CPU | Speeds up game development |
| GPU | Improves the published game's graphics |
| RAM | Allows larger content updates |
| Server rack | Adds concurrent NPC player slots |
| Network switch | Adds Ethernet ports for more equipment |
| Electrical panel | Raises the studio's power budget |
| Cooling system | Keeps equipment from overheating |
| Backup generator | Keeps connected servers online during outages |

- [ ] Let players physically install CPU, GPU, and RAM upgrades into labeled PC slots and apply their benefits while developing.
- [ ] Add power budgets, heat, and backup power after the hosting & layout loop feels solid. Give clear visual feedback to trace a tripped breaker or overheated server.

---

## Backlog / Ideas

### Studio rebirths

| Property | Infrastructure and upgrades |
| --- | --- |
| Wooden shack | Potato-powered PC and rusty server, with an extension cord and basic router as early upgrades |
| Garage studio | Multiple PCs, replaceable components, a network switch, and dedicated hosting |
| Corporate office | Developer teams, server racks, dedicated server rooms, cooling, and backup power |
| Skyscraper | Separate floors for development, servers, and cooling |

- [ ] Define which equipment and unlocks carry over at rebirth, introducing each property's new infrastructure through a placement and wiring task.
- [ ] Let players hire IT technicians at higher rebirths to handle repeated equipment installations and maintenance.

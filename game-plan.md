# Game Plan — Become a Developer

Living design and task doc for the game. Whenever you say **"add to game-plan"**, AI assistants should log structured, actionable items under the right section below, commit `game-plan.md`, and push.

---

## Core Loop

### Starter plot — the potato-powered shack

Every new player starts with their own run-down wooden shack, a working computer plugged into a potato, and a tiny rusty server. From the doorway, players should see the cracked screen and be able to follow its power cord straight to the potato.

### Develop, publish, and expand

- [ ] Start with the potato powering the PC and a small power source feeding the rusty server. Teach wiring by having the player plug a network cable from the network source / PC to bring their first game online.
- [ ] Let players develop and publish a playable minigame from their plot's computer, then return to it for meaningful updates tied to actual development progress (not vague cash-sink buttons). Show NPC players arriving, earning money as they play, and waiting in a queue when demand exceeds server capacity.
- [ ] Let players spend earnings at the hardware store to buy more servers and networking/power gear, carry them back, arrange them inside their plot, wire them up, and admit waiting NPCs as soon as capacity comes online.

### Buy hardware at the store

- [x] Provide a physical walk-in hardware store accessible from the start with Inspect/Buy prompts on displays.
- [ ] Guide new players from publishing their first game to buying their first upgrade at the store and installing it back on their plot.

---

## UI & UX

### Interactive computer OS

- [x] Replace the HUD's **Publish First Game** button with a prompt directing players to their plot's computer.
- [ ] Make the computer open a **full-screen desktop OS** when interacted with (mouse or touch), **unlocking the mouse cursor automatically in first-person** (`Modal = true`) and restoring camera lock cleanly on close (`Esc` or `X`).
- [ ] Clean up the PC UI layout and typography: keep the 3D monitor readable at a glance (game title + live active NPC count, `0` when nobody is playing), while the full-screen OS shows live analytics (players, queue, revenue/tick, online servers, network status).
- [ ] **Rework "Release Update" and "Upgrade Game":** Remove the confusing dual buttons and replace them with clear, understandable dev actions whose effects and progression (tied later to CPU/GPU/RAM upgrades) make immediate sense.

### Equipment, wiring & Build an AI–style feedback

- [x] Support picking up a plug, dragging a sagging `Beam`, highlighting compatible sockets (gold Power square / blue Ethernet circle), cancelling, and unplugging with mouse and touch.
- [x] Show separate `PWR` / `NET` indicators, offline reasons, and slot counts.
- [ ] **Realistic ports & sources ("Build an AI" style):** Replace floating abstract markers with realistic recessed **Power** sockets and **RJ45-style Ethernet** jacks, clear **Power Source** and **Network Source** hubs, and more tactile plug-in visuals and cable styling.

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
- [ ] **Realistic Power & Network Sources ("Build an AI" style):** Transition starter and expansion wiring to dedicated plot **Power Source** (breaker/outlet) and **Network Source** (router/modem) units, with realistic patch leads / cords and clear plug-in points.
- [ ] Add cable polish after core interactions feel right (cable motion, floor/desk contact, cable management accessories).
- [ ] Persist plot layout, owned equipment, and valid cable connections across sessions.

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

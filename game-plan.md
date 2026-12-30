# Game Plan — Become a Developer

Living design and task doc for the game. Whenever you say **"add to game-plan"**, AI assistants should log structured, actionable items under the right section below.

---

## Core Loop

<!-- Define the main player loop: actions, feedback, rewards, and progression cycle. -->

### Starter plot — the potato-powered shack

Every new player starts with their own run-down wooden shack, a working computer plugged into a potato, and a tiny rusty server. From the doorway, players should see the cracked screen and be able to follow its power cord straight to the potato.

### Develop, publish, and expand

- [ ] Start with the potato powering the PC and a small battery powering the rusty server. Teach wiring by having the player plug an Ethernet cable directly between the two to bring their first game online.
- [ ] Let players develop and publish a playable minigame from the computer on their plot, then return to the same computer to release updates and apply in-game upgrades. Show NPC players arriving and earning the developer money as they play. When a release goes viral, show new arrivals waiting for a free slot.
- [ ] Let the player spend earnings to buy another server, carry it to the plot, place it, and connect power and Ethernet. Admit waiting NPCs as soon as the new server comes online and adds capacity.

### Buy hardware at the store

- [ ] Give players access to a physical hardware store from the start. After publishing their first game in the shack, guide them to the store to spend their earnings on an upgrade, then return to their plot to install it.

---

## UI & UX

<!-- Screens, HUD elements, menus, onboarding, notifications, and polish tasks. -->

### Interactive computer screen

- [ ] Let players walk up to their plot's computer and interact with the physical monitor using mouse or touch. Put the **Publish Game** button on the monitor and replace the HUD's **Publish First Game** button with a prompt to use the computer.
- [ ] After publishing succeeds, show the game title on the monitor with its live active NPC player count directly below it. Update the count as players join or leave, and show zero when nobody is playing.
- [ ] Put the controls to release updates and apply game upgrades in the published game's screen. Keep physical hardware purchases and installation in the existing store and plot flow.

### Equipment and wiring feedback

- [ ] Let players pick up a plug, drag it, snap it into a compatible port, cancel, or unplug it. Support mouse and touch. Highlight compatible sockets and distinguish gold power cables from blue Ethernet cables with plug shapes or icons.
- [ ] Show separate power and network indicators on equipment. Display why a server is offline and how many hosting slots are in use so players can connect the visible queue to the problem.

### Hardware store layout

- [ ] Build a walk-in store in Team Create with labeled displays for CPUs, GPUs, and RAM. Give servers and racks, networking gear and cables, power equipment, and cooling their own sections. Put starter gear near the entrance so new players can find it quickly.
- [ ] Let players inspect a display to see the price, upgrade benefit, and compatibility with their equipment before buying. Show any unlock requirement on advanced hardware.

---

## Systems & Mechanics

<!-- Server/client systems, data saving, remotes, economy, progression, tools, etc. -->

### Starter plot build checklist

**Build one prototype in Team Create.** Treat these dimensions as starting points and test with an avatar before detailing or duplicating the shack.

- [ ] Block out a 14 × 12 stud floor, 9-stud walls, and a 5-stud-wide open doorway centered on the front wall. Put a 7 × 3 stud desk against the back wall, slightly left of center. Keep the middle open for movement and the camera.
- [ ] Give the shack uneven wooden planks, a few narrow gaps, a crooked roof patch, and a mismatched repair board. Anchor the structure and turn off collision on decorative scraps.
- [ ] Build the first computer with a chunky monitor and battered keyboard. Add a branching crack from one corner with a transparent decal. Keep the center of the dimly glowing screen readable.
- [ ] Place an oversized lumpy potato on the right end of the desk. Run a thick, bright cable from the monitor around its visible side to a plug stuck into the potato. Add two mismatched metal contacts so the power source reads clearly.
- [ ] Put a knee-high metal server box on the floor to the right of the desk. Add rusty seams, a vent, and one blinking status light. Leave space on the side facing the doorway for loose colored wires to stick out. Keep cables and wires non-collidable.
- [ ] Group the prototype as `StarterPlot` with separate `Shack`, `Computer`, and `Server` models. Keep the potato and cord with `Computer`. Set consistent pivots so each item can be upgraded independently.

**Assign plots during play.**

- [ ] In Studio, store the finished template in `ServerStorage.StarterPlot` and place one oriented marker per plot in `Workspace.PlotSpawns`. Align the template pivot with the floor center and add an entrance spawn point facing the desk.
- [ ] In `src/server`, reserve a free marker for each joining player, clone the template there, and record the owner's user ID. Reuse the assignment on respawn. On departure, remove the clone and release the marker. Validate ownership on the server before allowing equipment changes.
- [ ] Playtest with two players. Verify separate plots, correct respawns, and reuse after someone leaves. Check the doorway view on desktop and mobile, then walk up to both machines without snagging on props.

### Physical wiring and hosting prototype

- [ ] In Team Create, give the starter devices and upgrade equipment named port attachments. Build one expansion setup with a powered switch, a spare outlet, and a second server. Provide labeled component slots on an upgradeable PC.
- [ ] In `src/client`, add placement, rotation, and pickup previews. Start with a sagging Beam between attachments and a plug that follows the pointer during a drag. Test the interactions in the shack before adding cable motion, floor and desk contact, and cable management accessories.
- [ ] In `src/server`, validate plot ownership, placement bounds, port compatibility, occupancy, and cable reach. Track connections by equipment and port ID. Disconnect affected cables when equipment is removed and restore valid connections when a plot is loaded.
- [ ] Count each server toward simulated player capacity once it has power and a network path to the developer PC. Test connecting power and Ethernet in either order, unplugging Ethernet while the server stays powered, and reconnecting without counting the server twice.
- [ ] Reuse the hosting service to publish from the monitor and supply the game title and active player count. Validate plot ownership and action requirements on the server for publishing, updates, and game upgrades. Test that the monitor switches to the published view and the count follows hosting changes.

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

- [ ] Let players physically install CPU, GPU, and RAM upgrades. Apply their benefits when the PC is in use.
- [ ] Add power budgets, heat, and backup power after the hosting prototype works. Give players enough feedback to trace a tripped panel or overheated server and restore capacity.

### Store purchases and installation

- [ ] Give each display a catalog item ID. When the player buys from a display, validate their proximity, unlocks, and balance on the server. Charge once per completed purchase and add the item to their owned equipment.
- [ ] Let players carry purchased hardware back to their plot, then place standalone gear or fit components into compatible PC slots. Use the existing plot ownership and wiring checks when equipment is installed.
- [ ] Prototype one end-to-end purchase with a starter server. Verify that the player can find its display, buy it, bring it back, and wire it online to increase hosting capacity. Test an unaffordable purchase and a repeated confirmation without losing funds or granting extra hardware.

---

## Backlog / Ideas

<!-- Unscoped ideas, future updates, experiments, and stretch goals. -->

### Studio rebirths

| Property | Infrastructure and upgrades |
| --- | --- |
| Wooden shack | Potato-powered PC and rusty server, with an extension cord and basic router as early upgrades |
| Garage studio | Multiple PCs, replaceable components, a network switch, and dedicated hosting |
| Corporate office | Developer teams, server racks, dedicated server rooms, cooling, and backup power |
| Skyscraper | Separate floors for development, servers, and cooling |

- [ ] Define which equipment and unlocks carry over at rebirth. Introduce each property's new infrastructure through a placement and wiring task.
- [ ] Let players hire IT technicians at higher rebirths to handle repeated equipment installations.

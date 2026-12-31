# Planned — Become a Developer

Active queue of committed tasks ready to build next. Move finished items to `testing.md` (for verification) or `done.md` (once verified).

---

## Core Loop

- [ ] **Starter wiring onboarding:** Teach new players to plug the starter server's power into the wall outlet (`wall_power_1:pwr_1` → `server_1:pwr_in`) and connect Ethernet (directly or through the powered wall router) to bring their first game online.
- [ ] **First-upgrade onboarding:** Guide players from publishing their first game to buying their first upgrade at the hardware store and installing it back on their plot.

## UI & UX

- [ ] **Placement ghost faces:** Keep the starter server's front marker on local `-Z` and move its Power/Ethernet preview dots to local `+Z` (rear I/O). Keep switch dots on `-Z` and power strip sockets on `+Y`.
- [ ] **Cable routing polish & anti-clip detail:** Replace straight clipping cords with obstacle-aware splines/raycasts around desks, walls, and racks; seat molded plugs squarely along each rear attachment's outward direction; add strain-relief boots, surface clamping, and subtle sway before adding cable ratings.

## Systems & Mechanics

- [ ] **DataStore persistence:** Persist plot layout, owned equipment, and valid cable connections across sessions.

# Planned — Become a Developer

Active queue of committed tasks ready to build next. Move finished items to `testing.md` (for verification) or `done.md` (once verified).

---

## Core Loop

- [ ] **Starter wiring onboarding:** Guide a new player from an unplugged server to their first active players. Highlight the wall outlet and server power socket, then show a direct PC-to-server Ethernet connection or a route through the powered wall switch. Use live connection state to complete steps and point players to **Games → Obby** to publish and **Analytics** to diagnose an offline server.
- [ ] **First-upgrade onboarding:** After the first publish, guide the player through buying, carrying, placing, and wiring a second server. Explain when they need another power outlet or Ethernet port, and confirm the upgrade by showing the added capacity and any queued players it admits.

## UI & UX

- [ ] **Placement ghost faces:** Keep the starter server's front marker on local `-Z` and move its Power/Ethernet preview dots to local `+Z` (rear I/O). Keep switch dots on `-Z` and power strip sockets on `+Y`.
- [ ] **Cable routing around obstacles:** Extend the shared sag and floor clearance to route around desks, walls, and racks. Verify the same route in the preview and connected cable, and refine bend and sway before adding cable ratings.

## Systems & Mechanics

- [ ] **DataStore persistence:** Save owned equipment, plot layout, and cable connections in a versioned format. Restore devices before connections, skip missing or invalid port references, and verify that rejoining preserves the layout and online server capacity.

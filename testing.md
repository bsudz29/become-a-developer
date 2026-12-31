# Testing — Become a Developer

Implemented features waiting on playtests, edge-case checks, or tuning before moving to `done.md`.

---

## Systems & Mechanics

- [ ] **Play your own obby:** Automated Studio test passed: a run through v1.0, v1.3, and all 10 stages, the laser, falls back to the checkpoint, the finish, Restart, and Back to PC. A person should check whether each jump feels fair, the spinner knock, the speed pad, riding the moving platform, first person, phone controls, and dying or rebirthing during a run.
- [ ] **PC building 4 — Dev PC upgrades:** Automated Studio playtest passed. A person should check: fit RAM, move the PC from the potato to the wall outlet, fit a CPU and GPU, release an update and watch the countdown, then stop, press Play again, and confirm the parts are still fitted. Also check that the tower does not overlap hardware already placed to the right of the desk.
- [ ] **PC building 2 — First hand-built server:** Automated Studio playtest passed. A person should check: buy a full kit and the $15 case, carry both home, place the case, build it with `F` (one click per part, each with a snap sound), wire it, and turn it on. Then stop, press Play again, and confirm the finished server, its cables, and its power state return. Also try it on a phone-sized screen, in first person, with the case against a wall, and with a second player nearby.
- [ ] **Switch, power strip, and carried boxes:** Automated Studio test passed for carrying, placing, and running a server through both. A person should check carrying in first person, walking through the shack door with a server box, and saves with an older switch or strip placed.
- [ ] **Round hardware store:** Automated Studio test passed for walking in, buying from the shelves, buying a kit, and buying the servers, switch, and power strip. A person should check picking between the three graphics cards and RAM sticks by hand, first person, phone buttons and frame rate, and two players shopping at once.
- [ ] **Detailed dev PC:** Automated Studio test passed for the Elite RAM, Fast CPU, and Elite GPU upgrades and for cables in the shack. A person should check the office PC, Basic and Pro parts, and building on a phone.
- [ ] **Rack servers:** Automated Studio playtest passed (buy, place, fit 7 parts, wire, go online, take out, refit). A person should check: placing one from each direction, the green outline (front marker, port dots on the back), carrying one, building from above on a phone, and servers already saved in an older layout, because the new ones are longer.
- [ ] **Realistic cables:** Automated Studio playtest passed. A person should check: drag power and Ethernet cables around the garage and office, by mouse and by touch. Look for cables that jitter, tangle, or pass through things. Known issue: a cable crossing under the desk can go through its side panels.
- [ ] **DataStore persistence:** Studio rejoin tests restored placed and carried equipment, plot-relative layout, cables, cash, game progress, rebirth tier, and hosting capacity. Verify actual DataStore writes and cross-server rejoins on a private published test experience, including overlapping sessions for the same player.
- [ ] **Store & wiring end-to-end test:** Start on a fresh plot and publish through **Games → Obby**. Cover unaffordable purchases and rapid double-confirmations, then buy, carry, place, and wire a second server. Verify that the extra ports work and that Analytics reflects the new capacity and shows the right status when a cable is unplugged.
- [ ] **Obby preview expansion:** Play through consecutive updates beyond the first, then close and reopen the PC through **Games → Obby**. Verify that the preview restores the current version and highlights its latest addition.

# Game Plan — Become a Developer

Active roadmap of remaining design and implementation tasks. Completed work is archived in [`done.md`](done.md). Commit and push updates to `game-plan.md`.

---

## Core Loop

- [ ] **Starter wiring onboarding:** Teach new players to plug the starter server's power into the wall outlet (`wall_power_1:pwr_1` → `server_1:pwr_in`) and connect Ethernet (directly or through the powered wall router) to bring their first game online.
- [ ] **First-upgrade onboarding:** Guide players from publishing their first game to buying their first upgrade at the hardware store and installing it back on their plot.

---

## UI & UX

### Wiring & placement polish

- [ ] **Placement ghost faces:** Keep the starter server's front marker on local `-Z` and move its Power/Ethernet preview dots to local `+Z` (rear I/O). Keep switch dots on `-Z` and power strip sockets on `+Y`.
- [ ] **Cable routing polish:** Test the solid rubber cords around the desk and seat molded plugs squarely along each rear attachment's outward direction before curving toward the other endpoint.
- [ ] **Cable motion & management:** Add subtle cable motion and cable management tools once core interactions feel right.

---

## Systems & Mechanics

### Verification & persistence

- [ ] **2-player joint playtest:** Verify separate plots, independent store purchases, respawns, slot reuse after leave, doorway camera framing on desktop/mobile, collision clearance, rotation, Edit Mode, and OS/update previews on both plots.
- [ ] **Store & wiring end-to-end test:** Cover unaffordable purchases, rapid double-confirmations, and buying/carrying/wiring a second server (including how players get extra power/Ethernet ports).
- [ ] **DataStore persistence:** Persist plot layout, owned equipment, and valid cable connections across sessions.

### Game update progression

- [ ] **Update pacing check:** Tune `Config.UPDATE_COSTS` against hosting income at starter capacity, during a viral spike, and after adding servers so early revenue cannot buy six upgrades back to back.
- [ ] **Obby preview expansion:** Verify base publish + consecutive updates survive close/reopen, keep highlighting the newest addition, and tie later progression to CPU, GPU, and RAM upgrades.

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

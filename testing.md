# Testing — Become a Developer

Implemented features waiting on playtests, edge-case checks, or tuning before moving to `done.md`.

---

## Systems & Mechanics

- [ ] **DataStore persistence:** Studio rejoin tests restored placed and carried equipment, plot-relative layout, cables, cash, game progress, rebirth tier, and hosting capacity. Verify actual DataStore writes and cross-server rejoins on a private published test experience, including overlapping sessions for the same player.
- [ ] **2-player joint playtest:** Verify separate plots, independent wiring and store purchases, respawns, and slot reuse after a player leaves. Check doorway camera framing, rotation, clearance, and Edit Mode. Open **Games** and **Analytics** on both plots and confirm each PC shows only its owner's game and hosting stats.
- [ ] **Store & wiring end-to-end test:** Start on a fresh plot and publish through **Games → Obby**. Cover unaffordable purchases and rapid double-confirmations, then buy, carry, place, and wire a second server. Verify that the extra ports work and that Analytics reflects the new capacity and shows the right status when a cable is unplugged.
- [ ] **Update pacing check:** Tune `Config.UPDATE_COSTS` against hosting income at starter capacity, during a viral spike, and after adding servers so early revenue cannot buy six upgrades back to back.
- [ ] **Obby preview expansion:** Play through consecutive updates beyond the first, then close and reopen the PC through **Games → Obby**. Verify that the preview restores the current version and highlights its latest addition.

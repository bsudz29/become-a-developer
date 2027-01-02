# Handoff

The shared to-do list for two people: the **Coder** (`src/`, Rojo) and the **Builder** (Studio, Team Create).

1. **Start:** `git pull`, read this page, and put your name on a task.
2. **Finish:** Remove the task here, move its board card, and add anything the other person now needs to do.
3. **Push:** Commit and `git push` so the other person sees it.

Keep this page to one screen. Details go in [`references/how-it-works.md`](references/how-it-works.md).

## Working On Now

| Role | Who | Task |
| --- | --- | --- |
| Coder | Brian | Multi-Game Portfolio |
| Builder | – | – |
| Connected to Rojo (one person at a time) | – | – |

## Coder To-Do

- [ ] **Show covers in the studio:** Once the display setup is agreed, draw each owner's saved cover on their sign or frame for everyone to see. The PC side is done. [Notes](references/how-it-works.md#cover-snaps)
- [ ] **Next after Custom Cover Snaps: Multi-Game Portfolio.** Use the office PC to switch between published games, manage updates, and play each title. [Full plan](references/how-it-works.md#multi-game-portfolio-plan)
- [ ] **Next after Multi-Game Portfolio: Office PC Ordering.** Order servers, parts, and accessories in bulk from the office PC and receive them at the studio. [Full plan](references/how-it-works.md#office-pc-ordering-plan)
- [ ] **Next after Office PC Ordering: Live NPC Diorama.** Show miniature NPCs and friends' avatars playing the published game above the owner's plot. [Full plan](references/how-it-works.md#live-npc-diorama-plan)
- [ ] **Next after Live NPC Diorama: Neighbor Play Kiosks.** Let visitors play a plot's published Obby or Simulator, leave a thumbs-up, or tip the owner. [Full plan](references/how-it-works.md#neighbor-play-kiosks-plan)
- [ ] **Dedicated source onboarding:** Teach players to connect `wall_power_1:pwr_1` to `server_1:pwr_in` now that the server starts unplugged. The player can then connect Ethernet directly or use the powered wall router.
- [ ] **Placement ghost faces:** Keep the starter server's front marker on local `-Z` and move its Power/Ethernet preview dots to local `+Z`. Keep the switch dots on `-Z` and the power strip sockets on `+Y`.

## Builder To-Do

- [ ] **Neighbor kiosk mounts:** Once the Builder and Coder agree on the kiosk tag and placement, add a small arcade sign at each studio entrance clear of the doorway.
- [ ] **Cover Snap displays:** Agree on the display setup, then add a sign or frame to each studio template where the cover is readable from the room. Coder's suggestion: one flat part tagged `CoverDisplay`, 16:9 (such as 6.4 x 3.6 studs), with its Front face toward the room.
- [ ] **Try the new cable routing:** It is pushed now. In a fresh playtest, drag cables around the desk and place equipment on top of them. Details are in `testing.md`.
- [ ] **Try the PC upgrades:** Fit each GPU, CPU, and RAM, then look at the PC preview and play your game. Note any scenery or glow to change; it is all in `src/client/GameGraphics.luau`.
- [ ] **Try the 12 skins:** Pick each one on the PC and play it. Compare with the [palette sheet](references/theme-palettes.md) and note anything to change; every color and sky is in `src/shared/Themes.luau`.

## Questions to Decide

- **Second rebirth:** What are its price, building, and reward? Tycoon games need it first.
- **Leaderboard and donation boards:** Waiting for reference pictures. Don't build any before then.
- **Furniture store:** Keep or remove the "some assembly required" and arrow stickers?

## Rules We Agreed On

- The Builder never edits scripts in Studio, because Rojo overwrites them.
- The main game loop comes first. Prices are placeholders until balancing.
- Nothing tedious: fitting a part is one click, and parts never break. Bugs and ratings are on hold.
- Servers have no GPUs. Server racks start at the office.
- Studio builds are edited in Studio, with no build scripts in this repo.
- Ask before uploading a new kind of model, because uploads are permanent.

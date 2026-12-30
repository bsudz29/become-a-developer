# Game Plan — Become a Developer

Living design and task doc for the game. Whenever you say **"add to game-plan"**, AI assistants should log structured, actionable items under the right section below.

---

## Core Loop

<!-- Define the main player loop: actions, feedback, rewards, and progression cycle. -->

### Starter plot — the potato-powered shack

Every new player starts with their own run-down wooden shack, a working computer plugged into a potato, and a tiny rusty server. From the doorway, players should see the cracked screen and be able to follow its power cord straight to the potato.

---

## UI & UX

<!-- Screens, HUD elements, menus, onboarding, notifications, and polish tasks. -->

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

---

## Backlog / Ideas

<!-- Unscoped ideas, future updates, experiments, and stretch goals. -->

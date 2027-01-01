# Ideas — Become a Developer

Uncommitted concepts, future systems, and backlog items. Move an item to `planned.md` (or drag it in `board.html`) when it is ready to build.

---

## Core Loop

- [ ] **Balancing pass:** Do this alongside the tutorial, after most features are done. Tune part prices, `Config.UPDATE_COSTS`, hosting income, viral spikes, and the 10,000-coin rebirth together. Starting data is in the [building plan](references/pc-server-building.md).
- [ ] **Starter wiring onboarding:** Revisit after the core systems are working and the overall progression, unlock order, and early milestones are clear. Guide players from an unplugged server to their first active players. Highlight power and Ethernet connections, use live connection state to complete steps, and point players to the PC to publish and its sticky note to diagnose an offline server.
- [ ] **First-upgrade onboarding:** Revisit after the core systems and overall upgrade progression are established. Confirm which purchase should come first, then guide players through buying, carrying, placing, and wiring it. If that purchase is a second server, explain any extra power or Ethernet ports it needs and show the added capacity and queued players it admits.
- [ ] **More rebirth-unlocked game types:** Obby and Simulator are built. Add `Tycoon` → `Horror` → `FPS`, each needing another rebirth level, with rotating trending hype bonuses.
- [ ] **Playtest bonuses & update bugs (on hold):** Playing your own obby is built (see `testing.md`), with no reward. Bugs, ratings, and fixes are on hold because they could get tedious. If they come back, keep them light: an occasional quick fix and a small bonus, never a chore after every update.
- [ ] **Daily return hook:** Give players one new decision each day, not just a daily reward. For example, the PC could offer a choice of three "trending today" themes, and the pick boosts the matching update or game type until the next reset. Show a "Tomorrow" teaser on the PC before players leave. Could pair with offline earnings, dev events, and the junkyard's rotating stock. From [The Return Hook](references/README.md#the-return-hook-a-reason-to-come-back-tomorrow).
- [ ] **Junkyard / used parts bargain bin:** (The yard is built in town; it needs stock and buying.) Rotating discount bin outside the hardware store. New players start too broke for brand-new store gear, so they hunt cheap used parts (louder, hotter, flickering) while saving up for reliable store hardware.
- [ ] **Side-gig / freelance tech tickets:** Small starter jobs on the PC (*"Fix a friend's PC"*, *"Build a basic script"*) so brand-new players can actively grind early cash between revenue ticks.
- [ ] **Visual theme & style picker:** When creating or updating a game, pick a theme (*Classic Studs, Space, Candy, Lava, Haunted, Retro*) and mood/skybox that visibly re-skins the PC preview and playable Obby/Simulator.
- [ ] **Quick layout / placement choice (lite build mode):** Let players choose where new updates go in 1–2 clicks inside the floating game world or top-down view (e.g., placing the Laser Sweeper or Speed Pad on preset pads, picking spinner speed, or choosing the next Simulator zone).
- [ ] **Optional "Dev Sprint" micro-tasks:** While an update counts down (`UPDATE_SECONDS`), let players optionally speed it up at the desk with snappy, non-tedious micro-interactions (such as snapping 2–3 Scratch-style logic blocks like `[Touch Pad] → [+10 Coins]` or quick key bursts) instead of waiting passively.
- [ ] **Rewarding playtest ("Verified Fun" launch buff):** Give optional, fast playtesting a real payoff without adding bug-fix chores — beating a quick Obby checkpoint/finish or Simulator coin goal finishes the active update early or grants a short **Launch Hype** demand boost.
- [ ] **Launch events & "SHIP IT" hype moments:** Let players save up 2–3 updates or trigger a timed event (*x2 Coins Weekend*, *Obby Race*, *Boss Raid*) and hit a big **Launch Update** button with a short countdown, sparking a player rush so servers exist to survive your big launch.
- [ ] **Multiple games (game portfolio):** Instead of **New game** replacing your current game, unlock 2–3 published game slots in the office so players can manage a catalog of games — each earning, tracking fans/themes/updates, and offering update, sequel, or sunset choices.
- [ ] **Trending genres & themes ("What's Hot"):** Surface rotating genre + theme trends on the corkboard and office software (*"Space Obbies trending"*, *"Simulators peaking"*) so deciding what to build next is a fun creative choice rather than picking the biggest `+` button.

## UI & UX

- [ ] **Analytics history, studio dashboard & visit plaques:** Extend the PC Analytics app with per-game visits, concurrent player and revenue trends, ratings, and update history. Add a doorway-visible TV with live player count and earnings per second, plus wall plaques for `100`, `1K`, `100K`, and `1M` visits.
- [ ] **NPC reviews & comment feed:** Short funny player reviews inside the PC OS (*"plz add checkpoint"*, *"laggy server 2/5"*, *"goated obby 5/5"*) that subtly hint at what to upgrade or fix next.
- [ ] **"While You Were Gone" offline earnings:** Clean rejoin summary on the PC showing offline hosting revenue and events to pull players back daily.
- [ ] **Cable management rating & clips:** Reward tidy cable runs with snap-on clips and trays after obstacle-aware routing is ready.
- [ ] **Tie the hardware store to game making:** Climbable obby from the plaza up the cooling fins to the roof fan, checkpoint pads and studded blocks in the plaza, screens showing a game being built, and signs about making games.
- [ ] **Leaderboards outside hardware store:** (Waiting for the user's reference pictures; the first board models were rejected.) Display server/global leaderboards for Top CCU & Revenue in a high-traffic spot outside the hardware store (paired beside the Top 10 Donation Board).
- [ ] **Unlockable titles & badges:** Earn playful tags above your name or studio sign (*"Potato Engineer"*, *"Spaghetti Architect"*, *"Cable Wizard"*, *"Front-Page Legend"*, *"Zero Downtime"*).
- [ ] **Custom game thumbnails & cover snaps:** Let players frame a quick camera shot of their own Obby/Simulator and stamp a classic badge (`NEW!`, `UPDATE`, `x2 COINS`, `MEGA`). Display that cover on the PC software, the studio entrance sign, and town billboards.

## Systems & Mechanics

- [ ] **Modular buildable server racks:** Empty rack chassis (`4U` / `8U` / `12U`) where players snap in Compute Blades, Cooling Fans, UPS Batteries, and Top-of-Rack Switches with light adjacency/hot-aisle bonuses distinct from *Build an AI* (feeds into the power/heat system below). For the office stage onward, not the wooden shack. The current servers already fit: the buildable one is 4U (0.95 studs) and the sealed starter is 2U (0.475 studs), both with rack handles.
- [ ] **Power budgets, heat & backup power:** Add power budgets, heat, and backup power after the hosting & layout loop feels solid. Include active chaos emergencies: overheating servers (red LEDs, smoke, cooling or compressed-air fix), tripped wall breakers during viral spikes, and server-wide **thunderstorms** (rain on roof, flickering lights, outage risk). Offer two backup paths: **gas-powered generators** (cheap burst power, need **fuel refills**) vs. **solar panels + battery banks** (higher upfront cost, silent, charge in daylight to ride out storms/nights).
- [ ] **Repair bench (save broken parts):** Haul broken or junkyard-fried hardware to a studio workbench for a quick mini-fix instead of throwing it out and rebuying replacements.
- [ ] **Recurring dev events:** Periodic server-wide events (*Game Jam Weekend*, *Summer Surge*, *Holiday Event*) with boosted demand or limited-time trophies.
- [ ] **DDoS / bug wave mini-game:** Random traffic or bug attack event cleared through a quick terminal mini-game on the PC before active players leave.
- [ ] **Famous YouTuber review event:** Random creator "plays" or "reviews" your game with an announcement/notification, kicking off a multi-minute viral buff that spikes demand (and puts pressure on your servers, power, and cooling).
- [ ] **Delivery van / drone drop & unboxing:** Higher-tier hardware orders drop outside your garage in crates you carry in and unbox. Unlockable through progression or skipped early via Game Pass.
- [ ] **Sponsor offers & brand deals:** Milestone popups on the PC offering timed ad payouts (e.g., *"BloxCola billboard — +$500/min for 5 min"*), sometimes with a slight rating trade-off.
- [ ] **Visit neighbors & rate / tip:** Walk into other players' garages, inspect their setup/wiring, playtest their game, and leave a rating or tip.
- [ ] **Co-Dev / friend helper mode:** Let a friend temporarily work in your studio (carry hardware, reset breakers, playtest) for a shared bonus.
- [ ] **Friend avatars as NPC players:** Fetch the plot owner's Roblox friends (via `Players:GetFriendsAsync`, with fallback avatars) to populate the simulated players/preview runners in their games.
- [ ] **Simple monetization & loop toggles for your game:** Let players toggle lightweight in-game features (*Skip Stage sign*, *2x Coin Zone*, *Starter Pet*, *Free Daily Chest*) that visibly appear in the playable world and trade off between cash per player and player appeal/hype.
- [ ] **Playable neighbor kiosks ("Play Now" sign):** Place a small arcade/preview sign outside each plot so other real players in the server can launch and play your customized Obby or Simulator and leave a quick thumbs-up or tip.
- [ ] **Tie dev PC parts visually to game quality:** Make upgrades visibly transform your games — GPU adds lighting, bloom, particles, and skyboxes; CPU speeds up builds and unlocks richer feature tiers; RAM expands world size and simultaneous live NPCs; servers focus on catching launch spikes.
- [ ] **PC hardware ordering / delivery (office tier):** Once in the office, allow ordering hardware directly from the PC (with delivery) so players aren't forced to keep jogging to the hardware store when they want to focus on building and launching games.

## Studio & Visuals

- [ ] **PC & desk visual glow-ups:** Evolve the physical dev desk across tiers (*Potato + crate → Used laptop → Office PC → Dual-monitor → RGB ultrawide rig*).
- [ ] **Reactive studio soundscape:** Chunky plug-in *SNAP*, breaker *CLUNK*, potato hum, escalating server fan roar during viral spikes, and mechanical keyboard clacks.
- [ ] **Cosmetic studio themes:** Unlockable/purchasable interior styles (*Retro 90s, Cozy Loft, Cyberpunk, Minimalist White, Basement LAN Party*).
- [ ] **Walk-in furniture & decor store:** Build the interior of the closed town store with four signed sections: **Chairs**, **Tables**, **Decor**, and **Lighting**. Let players click or tap each section's display to open a menu filtered to that category. Stock chairs and stools, desks and tables, shelves and decorations, and lamps and LED strips. Let players buy items from the menu and place them in their studio using Layout Edit Mode. Pair the catalog with studio themes and the Studio Decor Pack pass.
- [ ] **Living town buzz:** As your game climbs the charts, town billboards and NPCs near the hardware store occasionally mention your studio/game title (*"Bro have you played [Game]?"*).
- [ ] **Live NPCs playing your game (studio diorama / screen):** Show tiny avatars (and friends later) actively jumping, dodging lasers, riding platforms, and grabbing coins on a live studio screen, display box, or floating diorama above your plot so every update comes alive without opening the PC.
- [ ] **Framed game covers & milestone trophies:** Hang framed cover snaps of shipped games alongside visit plaques (`100`, `1K`, `100K`, `1M`) and **Game of the Day** trophies on the studio walls so your creations anchor the room visually.

## Backlog / Ideas

- [ ] **Studio rebirth progression:** Define which equipment and unlocks carry over at rebirth, introducing each property's new infrastructure through a placement and wiring task.
- [ ] **IT technicians:** Let players hire IT technicians at higher rebirths to handle repeated equipment installations and maintenance.
- [ ] **Hire game dev roles:** In the office and beyond, hire a **Builder**, **Scripter**, **Artist**, and **Sound Designer** who sit at desks, visibly work, speed up updates, pitch update ideas, and unlock extra themes or features.

## Monetization

- [ ] **Top 10 Donation Board:** (Waiting for the user's reference pictures; the first board models were rejected.) Public leaderboard of top donors placed outside the hardware store, paired with celebratory server-wide feedback (chime, shoutout, donor tag) to encourage big spenders.
- [ ] **Game Pass — Braided / RGB Cable Kit:** Glowing, rainbow, braided, and matte cable sleeves plus custom plug styles.
- [ ] **Game Pass — Junior IT Tech (Auto-Reset):** Automatically resets tripped breakers or slows overheating in late-game studios.
- [ ] **Game Pass — 2x Cash / Sponsor Deal:** Classic progression multiplier to double hosting revenue without locking content behind a paywall.
- [ ] **Game Pass — Fast Carry / Sprint:** Movement speed QOL upgrade for walking hardware between the store and your plot.
- [ ] **Game Pass — Studio Decor Pack:** Neon wall signs, LED strips, plants, posters, gaming chairs, and extra layout props.
- [ ] **Game Pass — VIP Founder Pack:** Custom studio nameplate frame, exclusive monitor wallpaper, golden potato desk trophy, and a slight queue/demand perk.
- [ ] **Game Pass — Delivery Unlock Skip:** Skip the progression requirement for van/drone crate deliveries (see Systems & Mechanics).
- [ ] **Dev Product — Front-Page Boost:** Triggers a personal viral hype spike for pushing leaderboards or recording videos.
- [ ] **Dev Product — Server-Wide Stream Raid:** Triggers a viral hype event for everyone in the server to reward social play and group spending.
- [ ] **Dev Product — Tier-Scaled Cash Packs:** Cash bundles scaled to the player's current studio tier so they stay useful late game without breaking early pacing.
- [ ] **Dev Product — 15-Min Overclock:** Short-duration boost to development speed and hosting revenue.

---

## Reference Tables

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
| Backup generator | Keeps connected servers online during outages (uses gas refills) |
| Solar panel + battery | Clean silent backup power; charges in daylight to ride out nights and storms |

### Studio rebirths

| Property | Infrastructure and upgrades |
| --- | --- |
| Wooden shack | Potato-powered PC and rusty server, with an extension cord and basic router as early upgrades |
| Garage studio | Multiple PCs, replaceable components, a network switch, and dedicated hosting |
| Corporate office | Developer teams, server racks, dedicated server rooms, cooling, and backup power |
| Skyscraper | Separate floors for development, servers, and cooling |

# PC & Server Building Plan

**Status:** Planned, ready for review. Prices and timings are simulated starting points, not playtested.

**Goal:** Players build the dev PC and game servers part by part, with building at least as detailed as *Build an AI*. This also fills the gap before the first rebirth.

**Our twist:** The **dev PC makes better games** and brings in demand. **Servers hold the players** that demand creates. Players need both.

---

## 1. Reference: Build an AI

- **Link:** <https://www.tiktok.com/t/ZPF7QDwCs/> (4:52, building starts around 1:44)
- **Seen in the video:**

| Moment | How it works |
| --- | --- |
| Hold | One part at a time, large in a first-person hand |
| Aim | A translucent ghost shows the part in its slot. A small label lists the actions: **Fit**, **Lean in**, **Turn** |
| Fit | One click seats the part. No screws, latches, or thermal paste appear in this video |
| Lean in | Camera moves to the open side of the case and frees the cursor. Parts can be taken out and fitted here |
| Order shown | Motherboard, CPU, RAM, cooler, GPU, SSD, power supply, power cable, network cable, fans |
| Cables | Plug one end into the PC, carry the loose end, plug it into the strip or router |
| Errors | Red text on the machine, such as "Power supply too small". A full case refuses a third fan |
| Swap | Power off, take out the old part, fit the new one, power on. Spare parts sit on a shelf |
| Shop | Cards show price, stats, and needs. The page warns when *your* PC lacks RAM or wattage and names what else to buy |
| Payoff | Income per minute visibly jumps after power-on |

- **Keep:** ghost slots, Lean in, plain-language errors, "what else you need" warnings, the income jump.
- **Do differently:** walk-in store, game-hosting stats, tactile seating steps (section 4), and our own part names, models, and UI. Do not copy theirs.

---

## 2. What each part does

| Part | Dev PC | Server |
| --- | --- | --- |
| Case / chassis | Holds the parts | Holds the parts |
| Motherboard | Sets which CPU and RAM fit | Same |
| CPU | Faster updates | Player slots |
| CPU cooler | Required to boot | Required to boot |
| RAM | Raises the highest update you can build | Player slots |
| Storage | Required to boot | Required to boot |
| GPU | Better graphics, so more demand | Not used |
| Power supply | Must cover total watts | Same |

**Server slots = the lower of CPU slots and total RAM slots.** The machine screen names the limit, for example "RAM is holding this server at 4 players".

## 3. Parts and prices

### Servers

| Part | Basic | Pro | Elite |
| --- | --- | --- | --- |
| Chassis | $150 | $1,200 | $5,000 |
| Motherboard | $180 (2 RAM slots) | $1,800 (4) | $7,000 (4) |
| CPU | $260 (8 players) | $3,000 (16) | $12,000 (32) |
| Cooler | $80 | $800 | $3,000 |
| RAM, 2 sticks | 2 × $120 (4 players each) | 2 × $1,200 (8 each) | 2 × $5,000 (16 each) |
| Storage | $110 | $1,000 | $4,000 |
| Power supply | $180 (200 W) | $1,800 (450 W) | $7,000 (900 W) |
| **Total** | **$1,200, 8 slots** | **$12,000, 16 slots** | **$48,000, 32 slots** |
| Draw | 120 W | 280 W | 620 W |

CPU, motherboard, and RAM must be the same tier. Other parts can be mixed if the watts are covered. The existing 4-slot starter server stays as a sealed, pre-assembled unit.

### Dev PC (starts with old parts, 4 GB RAM, potato power)

| Upgrade | Basic | Pro | Elite |
| --- | --- | --- | --- |
| RAM (highest update) | 8 GB, $150 (v4) | 16 GB, $2,200 (v7) | 32 GB, $12,000 (v10) |
| CPU + cooler (build speed) | $1,800 (1.5×) | $10,000 (2×) | Office tier, later |
| GPU (total extra demand) | $1,600 (+4) | $12,000 (+12) | $40,000 (+26) |

The first PC keeps its motherboard and accepts every part in this table. The potato carries only the original parts: fitting a CPU or GPU upgrade asks for wall power first.

---

## 4. Building, step by step

**Controls:** click/tap = pick up, fit, take out. `F` / button = Lean in. `R` / button = Turn. `Esc` / Back = leave. Everything must work on touch with no hover-only information.

| # | Step | Player action | Feedback |
| --- | --- | --- | --- |
| 1 | Place case | Place it like current hardware, then Lean in | Camera moves to the open side |
| 2 | Side panel | Slide off | Scrape, inside lights up |
| 3 | Motherboard | Line up with the standoffs, fit | Four screws spin in |
| 4 | CPU | Turn until the gold corner matches, lower, close the lever | Lever clamps, *clunk* |
| 5 | Cooler | Tap for a dot of paste, seat, tighten | Fan plugs in |
| 6 | RAM | Match the notch, press each end | *Click* per end, clips close |
| 7 | Storage | Slide in at an angle, press flat | One screw |
| 8 | Power supply | Slide into the rear bay | *Thunk* |
| 9 | GPU (dev PC) | Line up with the slot, press | Slot latch clicks |
| 10 | Inside cables | Drag board, CPU, and GPU power leads to matching plugs | Plugs snap, lead routes itself |
| 11 | Close up | Slide panel on | Status light turns amber |
| 12 | Outside cables | Existing Power and Ethernet wiring | Existing plug feedback |
| 13 | Power on | Press the front button | Fans spin, lights turn green, slots and income count up |

**Precision rules**
- Ghosts show only for parts that fit. Snap within about 0.35 studs and 15° on desktop, with a wider range on touch.
- Wrong turn: the part bumps back with a short reason. **Nothing ever breaks or gets lost.**
- Order is free wherever it makes sense. Hard rules: motherboard before CPU, RAM, storage, and GPU; CPU before cooler.
- Parts only come out while the machine is off.
- A careful build earns a cosmetic "Clean Build" sticker. No income bonus, because the client reports precision and could fake it.
- The full version is for a player's **first build of each tier**. Afterwards, Quick Fit skips turning, paste, and screws.
- After hand-building a tier once, players can buy that server pre-assembled for 15% more.

**Boot check: one problem at a time, in this order**

| Problem | Message |
| --- | --- |
| Missing part | "No CPU installed" / "No RAM installed" / "No storage drive" / "No cooler" |
| Inside cable | "Motherboard isn't plugged in" |
| Watts | "Power supply too small: needs 280 W, has 200 W" |
| Outside power | "Not connected to power" |
| Network (server) | "No network connection" |
| Working but limited | "Online: RAM is limiting this server to 4 players" |

## 5. Buying parts

- Parts sell in the walk-in store and later in the PC's locked **Shop** app.
- **Shopping crate:** the current game makes players place each item before buying another. A server needs eight parts, so parts go into one crate carried home in a single trip.
- **Build kits:** each tier has an "Add full kit" button that lists every part and the total. Buying separately stays available.
- **Fit warnings:** before paying, show "Won't fit your motherboard" or "Also needs a 450 W power supply".
- **Parts shelf:** loose and removed parts live on a shelf on the plot. Spares sell back for 50%.

---

## 6. Pacing up to the first rebirth

Simulated with the real hosting formula and an efficient player. Real players will take longer.

| | Now | Proposed |
| --- | --- | --- |
| All nine updates | $8,525 | $71,260 |
| Update costs | 45, 110, 220, 380, 620, 950, 1,400, 2,000, 2,800 | 60, 300, 800, 1,600, 3,500, 6,000, 11,000, 18,000, 30,000 |
| Update build time | Instant | 30 s rising to 5 min, before CPU speed |
| Parts to buy | None | $140,950 |
| Rebirth cost | 10,000 | 150,000 |
| **Rebirth reached** | **about 7 min** | **about 48 min** |

| Milestone | Simulated time |
| --- | --- |
| First update, first RAM stick | 2–3 min |
| First hand-built server | 10 min |
| First GPU and CPU | 11–13 min |
| Pro server | 24 min |
| Elite server | 39 min |
| Rebirth | 48 min |

Servers alone cannot carry income: once slots exceed demand, extra servers earn nothing. The GPU and updates must rise with them. Rebirth resets parts along with everything else, matching the current rebirth.

---

## 7. Technical plan

**Risks in the current code**
1. **Saves:** `SaveData.Read` rejects any version other than `1`, and a rejected profile is kicked on join. Add a migration *before* raising `VERSION`, and test it with an existing save.
2. **Installed parts would appear in the player's hands:** `StoreService.carryNextItem` carries any owned item without a placed model. Items need an explicit location: carried, crate, shelf, installed, or placed.
3. **Slots are fixed:** `WiringService` reads `SlotCapacity` once at registration. It needs a way to update capacity and the "booted" state when parts change.
4. **Free-form upgrade remote:** the server still accepts `UpgradeGame`, which has no button. It adds income per player for $35+ and bypasses this economy. Remove it first.

**New code**
- `src/shared/PartsCatalog.luau`: part types, tiers, stats, prices.
- `src/shared/BuildRules.luau`: slots, fit rules, watts, boot check. Pure functions used by client previews and the server.
- `src/server/BuildService.luau`: install, remove, power, crate, and shelf.
- `src/client/BuildController.luau`: Lean in, ghosts, seating, touch controls.
- Remotes: `InstallPart`, `RemovePart`, `SetMachinePower`, `BuildStateUpdated`.

**Server decides everything:** ownership, distance, slot, fit, and power state. The client sends only a machine ID, part ID, and slot ID.

**Save format v2:** each item gains a location, and an installed part stores its machine and slot IDs. Restore order: machines, parts, capacity, then cables.

**Studio contract (proposed, for the Builder)**

| Item | Name / attribute |
| --- | --- |
| Part models | `ServerStorage.PartTemplates.<itemId>`, pivot on the contact face |
| Slots | `Attachment` tagged `PartSlot`, with `SlotId` and `SlotType` |
| Lean-in camera | `Attachment` named `LeanInView`, facing the open side |
| Moving pieces | `SidePanel`, `PowerButton`, `StatusLight`, `CpuLever` |
| Plot | `StarterPlot.PartsShelf`, and the same in `OfficePlot` |

## 8. Build order

1. **Foundation:** remove `UpgradeGame`, save v2 with migration, item locations, live capacity.
2. **One server, simple version:** Basic parts, crate, ghost slots, one-click fit, boot check. Gray-box models are fine. **Playtest before continuing.**
3. **Precision pass:** Lean in, turning, lever, paste, clips, inside cables, sounds, touch.
4. **Dev PC upgrades:** RAM, CPU, GPU, timed updates.
5. **Pro and Elite tiers plus new pacing:** new update and rebirth prices ship *together with* the parts, never before them.
6. **Time savers:** Quick Fit, pre-assembled servers, selling spares.

**Later, not in this plan:** racks, heat and fans, breaker limits, broken parts, delivery van.

## 9. Decisions to confirm

- Rebirth moves from 10,000 to 150,000 coins, targeting about 45–60 minutes.
- Servers do not use GPUs. This is realistic and keeps us distinct from *Build an AI*.
- Parts never break.

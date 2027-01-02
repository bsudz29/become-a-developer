# PC & Server Building Plan

**Status:** Planned. Fundamentals first: prices are placeholders, and balancing waits until most features are done.

**Goal:** Players build the dev PC and game servers part by part, with building at least as detailed as *Build an AI*.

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

## 3. Parts and placeholder prices

**Out of date:** These are the original numbers. Current ones are in `PartsCatalog.luau`; see [Balancing](how-it-works.md#balancing).

Prices only need to be affordable enough to test with. They will change in the balancing pass (section 6).

### Servers

| Part | Basic | Pro | Elite |
| --- | --- | --- | --- |
| Chassis | $15 | $60 | $250 |
| Motherboard | $18 (2 RAM slots) | $90 (4) | $350 (4) |
| CPU | $26 (8 players) | $150 (16) | $600 (32) |
| Cooler | $8 | $40 | $150 |
| RAM, 2 sticks | 2 × $12 (4 players each) | 2 × $60 (8 each) | 2 × $250 (16 each) |
| Storage | $11 | $50 | $200 |
| Power supply | $18 (200 W) | $90 (450 W) | $350 (900 W) |
| **Total** | **$120, 8 slots** | **$600, 16 slots** | **$2,400, 32 slots** |
| Draw | 120 W | 280 W | 620 W |

CPU, motherboard, and RAM must be the same tier. Other parts can be mixed if the watts are covered. The existing 4-slot starter server stays as a sealed, pre-assembled unit.

### Dev PC (starts with old parts, 4 GB RAM, potato power)

| Upgrade | Basic | Pro | Elite |
| --- | --- | --- | --- |
| RAM (highest update) | 8 GB, $15 (v4) | 16 GB, $110 (v7) | 32 GB, $600 (v10) |
| CPU + cooler (build speed) | $180 (1.5×) | $500 (2×) | Office tier, later |
| GPU (total extra demand) | $160 (+4) | $600 (+12) | $2,000 (+26) |

Updates are instant today, so CPU speed needs a build time to act on. Use a short flat 10 seconds until balancing.

The first PC keeps its motherboard and accepts every part in this table. The potato carries only the original parts: fitting a CPU or GPU upgrade asks for wall power first.

---

## 4. Building, step by step

**Controls:** click/tap = pick up, fit, take out. `F` / button = Build. `Esc` / Done = leave. Everything must work on touch with no hover-only information.

**Decision: one click per part, like Build an AI.** Screws, turning, levers, paste, inside cables, and a side panel were dropped because building many servers would get tedious.

| # | Step | Player action | Feedback |
| --- | --- | --- | --- |
| 1 | Place case | Place it like current hardware, then press `F` | Camera moves to the open side |
| 2 | Fit parts | Click the green ghost | Part snaps in with a sound, and the next part is selected |
| 3 | Outside cables | Existing Power and Ethernet wiring | Existing plug feedback |
| 4 | Power on | Press Turn on | Status light turns green |

**Fitting rules**
- Ghosts show only where the part fits.
- **Parts never break or get lost.**
- Order is free wherever it makes sense. Hard rules: motherboard before CPU, RAM, storage, and GPU; CPU before cooler.
- Parts only come out while the machine is off.
- After hand-building a tier once, players can buy that server pre-assembled for 15% more.

**Boot check: one problem at a time, in this order**

| Problem | Message |
| --- | --- |
| Missing part | "No CPU installed" / "No RAM installed" / "No storage drive" / "No cooler" |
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

## 6. Balancing: deferred

**First pass done:** see [Balancing](how-it-works.md#balancing).

**Decision:** Keep the rebirth at **10,000** coins and keep the current update costs. Balance everything in one pass, alongside the tutorial, after most features are done.

Starting data for that pass, simulated with the real hosting formula and an efficient player: before any parts exist, rebirth is reached in about 7 minutes. Servers alone cannot carry income, because extra slots earn nothing once they exceed demand.

---

## 7. Technical plan

**Risks in the current code**
1. **Saves:** `SaveData.Read` rejects any version other than `1`, and a rejected profile is kicked on join. Add a migration *before* raising `VERSION`, and test it with an existing save.
2. **Installed parts would appear in the player's hands:** `StoreService.carryNextItem` carries any owned item without a placed model. Items need an explicit location: carried, crate, shelf, installed, or placed.
3. **Slots are fixed:** `WiringService` reads `SlotCapacity` once at registration. It needs a way to update capacity and the "booted" state when parts change.
4. **Free-form upgrade remote:** the server still accepts `UpgradeGame`, which has no button. It adds income per player for $35+ and bypasses building. Remove it first.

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
| Part models | `ReplicatedStorage.PartTemplates.<itemId>`, pivot on the contact face |
| Slots | `Attachment` tagged `PartSlot`, with `SlotId` and `SlotType` |
| Lean-in camera | `Attachment` named `LeanInView`, facing the open side |
| Moving pieces | `PowerButton`, `StatusLight` |
| Plot | `StarterPlot.PartsShelf`, and the same in `OfficePlot` |

## 8. Build order

1. **Foundation:** remove `UpgradeGame`, save v2 with migration, item locations, live capacity.
2. **One server, simple version:** Basic parts, crate, ghost slots, one-click fit, boot check. Gray-box models are fine. **Playtest before continuing.**
3. ~~Precision pass~~ **Dropped:** building stays one click per part.
4. **Dev PC upgrades:** RAM, CPU, GPU, timed updates.
5. **Pro and Elite tiers:** new parts at placeholder prices.
6. **Time savers:** Pre-assembled servers, selling spares.

**Later, not in this plan:** racks, heat and fans, breaker limits, chaos events, delivery van.

**How chaos events should fit:** they knock out a *whole machine or the studio*, never an individual part. Examples: a tripped breaker, an overheated server shutting down, a storm outage. The player fixes it with a quick action such as resetting the breaker or cooling the server, and every installed part survives. `BuildService` should therefore keep a machine-level fault state, separate from its parts, that the boot check can report.

## 9. Confirmed decisions

- Rebirth stays at 10,000 coins. No rebalancing until most features are done.
- Servers do not use GPUs.
- Individual parts never break. Chaos events affect whole machines or the studio instead.

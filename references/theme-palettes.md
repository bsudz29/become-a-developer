# Roblox Game Theme Color Palettes

Reference color palettes for the 12 game themes, tuned so gameplay signifiers remain clearly readable against every theme's main platform, second platform, and ground surfaces.

> **Note:** An active uncommitted implementation by Claude also exists in the working tree at `src/shared/Themes.luau`. This file is a standalone reference sheet for comparison and tuning—it does not modify any scripts in `src/`.

## Reference Signifier Colors (Existing Repo)

From `src/shared/ObbyCourse.luau` and `src/shared/SimulatorWorld.luau`:

- **Red laser** (`LaserBar`, Neon): `RGB(224, 58, 58)`
- **Gold coins** (`Coin`): `RGB(245, 196, 48)`
- **Cyan speed pad** (`SpeedPad`, Neon): `RGB(64, 184, 218)`
- **Green finish** (`FinishPlat` / `SellPad`): `RGB(82, 162, 104)` / `RGB(82, 196, 104)`

All non-Classic palettes below keep weighted RGB perceptual distance (redmean) ≥ 145 between every main platform, second platform, and ground surface and all five signifier colors above.

---

## Palette Table

| Theme | Main Platform | Second Platform | Accent | Ground | Sky | Fog | Light | Time of Day (`ClockTime`) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Space** | `RGB(66, 86, 124)` | `RGB(158, 170, 192)` | `RGB(226, 236, 255)` | `RGB(28, 38, 66)` | `RGB(10, 16, 40)` | `RGB(26, 38, 72)` | `RGB(214, 228, 255)` | `2.0` (deep night) |
| **Candy** | `RGB(214, 152, 184)` | `RGB(200, 190, 224)` | `RGB(228, 118, 174)` | `RGB(128, 120, 178)` | `RGB(178, 200, 238)` | `RGB(220, 206, 234)` | `RGB(255, 244, 238)` | `11.5` (late morning) |
| **Lava** | `RGB(56, 48, 50)` | `RGB(82, 70, 68)` | `RGB(246, 124, 28)` | `RGB(34, 28, 30)` | `RGB(58, 28, 26)` | `RGB(98, 48, 36)` | `RGB(255, 196, 156)` | `18.6` (ember dusk) |
| **Haunted** | `RGB(84, 88, 96)` | `RGB(60, 64, 72)` | `RGB(182, 232, 206)` | `RGB(42, 48, 54)` | `RGB(24, 34, 44)` | `RGB(126, 142, 152)` | `RGB(192, 212, 224)` | `22.5` (moonlit night) |
| **Retro** | `RGB(68, 46, 88)` | `RGB(112, 70, 102)` | `RGB(232, 126, 72)` | `RGB(44, 34, 60)` | `RGB(192, 118, 92)` | `RGB(168, 118, 134)` | `RGB(255, 220, 184)` | `17.5` (arcade sunset) |
| **Classic** | `RGB(196, 128, 76)` | `RGB(132, 138, 146)` | `RGB(224, 182, 62)` | `RGB(98, 176, 78)` | `RGB(150, 196, 226)` | `RGB(180, 192, 206)` | `RGB(250, 244, 232)` | `14.0` (afternoon) |
| **Rainbow** | `RGB(128, 112, 210)` | `RGB(204, 124, 192)` | `RGB(242, 244, 250)` | `RGB(162, 172, 194)` | `RGB(166, 208, 246)` | `RGB(216, 228, 248)` | `RGB(255, 250, 242)` | `13.0` (bright midday) |
| **Gold** | `RGB(172, 128, 46)` | `RGB(48, 40, 34)` | `RGB(236, 218, 158)` | `RGB(66, 54, 42)` | `RGB(128, 102, 74)` | `RGB(168, 138, 102)` | `RGB(255, 232, 192)` | `16.8` (golden hour) |
| **Evil** | `RGB(42, 40, 48)` | `RGB(68, 62, 74)` | `RGB(144, 28, 44)` | `RGB(28, 26, 32)` | `RGB(46, 20, 28)` | `RGB(72, 34, 44)` | `RGB(220, 186, 192)` | `20.0` (twilight night) |
| **Chrome** | `RGB(176, 184, 196)` | `RGB(64, 70, 80)` | `RGB(226, 236, 248)` | `RGB(70, 76, 86)` | `RGB(152, 168, 192)` | `RGB(194, 204, 218)` | `RGB(236, 244, 255)` | `10.5` (cool morning) |
| **Toy** | `RGB(58, 102, 196)` | `RGB(228, 220, 202)` | `RGB(234, 128, 52)` | `RGB(174, 158, 132)` | `RGB(142, 196, 238)` | `RGB(204, 228, 246)` | `RGB(255, 248, 232)` | `12.5` (bright noon) |
| **Neon** | `RGB(28, 26, 44)` | `RGB(44, 38, 68)` | `RGB(186, 56, 238)` | `RGB(18, 16, 30)` | `RGB(14, 10, 32)` | `RGB(46, 22, 68)` | `RGB(210, 196, 255)` | `0.5` (midnight) |

---

## Readability Notes

- **Classic** matches the existing game colors: `MidPlat` `RGB(196, 128, 76)`, `SpawnPlat` `RGB(132, 138, 146)`, `MovingPlat`/`ArchTop`/`CrownIsland` `RGB(224, 182, 62)` (`src/shared/ObbyCourse.luau`); `Meadow` `RGB(98, 176, 78)` (`src/shared/SimulatorWorld.luau`); sky, ambient, and light (`src/client/StagePictures.luau`). Two existing overlaps to be aware of: `Accent` is close to gold coins, and `Ground` is close to the green finish (`SellPad` mitigates this with a dark green border `RGB(44, 96, 60)`).
- **Space:** Deep slate-blue hull paired with lighter brushed aluminum keeps both the green finish and cyan speed pad readable.
- **Candy:** Accent is shifted toward berry-pink rather than true red (paired with white `RGB(246, 242, 248)` for peppermint stripes), and frosting surfaces are slightly cooler/darker so red lasers and gold coins pop.
- **Lava:** Keep `RGB(246, 124, 28)` to **thin recessed seams**; leave broad tops dark basalt so Neon red lasers and bright yellow-gold coins read immediately.
- **Haunted:** Lantern glow `RGB(182, 232, 206)` is kept very pale and desaturated so the saturated green finish pad still pops sharply.
- **Retro:** Warm plum/mauve arcade surfaces with tangerine-coral trim keep red, gold, cyan, and green signifiers distinct.
- **Rainbow:** Softened matte/plastic platform cycle (avoiding Neon) keeps all four signifiers readable across every band:
  1. Soft Coral `RGB(212, 124, 136)`
  2. Soft Peach `RGB(222, 154, 116)`
  3. Soft Butter `RGB(212, 196, 128)`
  4. Soft Sage `RGB(144, 188, 146)`
  5. Soft Periwinkle `RGB(128, 148, 214)`
  6. Soft Lavender `RGB(174, 128, 206)`
- **Gold:** Darker burnished bronze-gold platforms with dark espresso trim keep bright `RGB(245, 196, 48)` coins distinct; keep pale champagne `RGB(236, 218, 158)` to thin bevels/trim.
- **Evil:** Crimson accent `RGB(144, 28, 44)` is much darker and cooler than the Neon scarlet laser `RGB(224, 58, 58)`.
- **Chrome:** Neutral brushed silver and deep charcoal steel maximize contrast for all four saturated signifiers.
- **Toy:** Royal cobalt-blue replaces sky cyan, tangerine replaces pure red/yellow, and a neutral playmat floor keeps the green finish distinct.
- **Neon:** Anchor broad trim in electric violet `RGB(186, 56, 238)` with secondary hot pink `RGB(236, 56, 164)`. Keep cyan strictly to **hairline edge strips** so the wide glowing cyan speed pad reads unmistakably.
- **Dark themes (Space, Lava, Haunted, Evil, Neon):** Pair with soft `Ambient` / `OutdoorAmbient` fill (not pitch black) so platform edges stay clearly readable against dark skies.

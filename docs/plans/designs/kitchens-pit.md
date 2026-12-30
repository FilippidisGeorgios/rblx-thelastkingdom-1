<!-- Written 2026-12-30. The kitchens' way down (docs/plans/PartTwo.md, item 20). -->

# REPORT: A. the Kitchens' pit. B. how many of the dead

Root of every path below: `` (HEAD `453b0bb`).
- I changed nothing in the repository.
- Place facts come from the saved ForgottenLands file: its parts, and its smooth terrain decoded cell by cell.
- Counts were worked out from the configs with node.
- No Luau spec was run, and nothing here has been seen in Studio.

**In short**
- The "tomb" is the open stair to the cellar deed. It can become a roofed cellar-house. Scripts need only one part of it (`Stair.Top`).
- The earth under the whole area is solid down to y -48. The great cistern fits right under the kitchen hall, reached by a second opening at the foot of this stair.
- Part B is already committed (`44be452`, made while I worked). Before it, a run sent 155 dead for one player and 302 for four. Now it sends 57 and 58.
- The new totals are right: 7 to 10 in every area from 1 to 8. What is left is a flat step (parties of 1 to 4 meet the same), empty minutes in areas 1 and 2, and some stale texts and dead code. All are listed below.

---

# A. THE PIT

## A1. What stands there
`Workspace.Gameplay.Battleground.Decorations.Area3.Cellar.Stair`. It is built by `tools\BuildCellar.luau` 243-300 and 346-347. `tools\DressVault.luau` (757, 872-876) and `tools\DressDoors.luau` (172) dress it. The ground is y 2 and the party walks toward -z.

| Part | n | Size | Middle | Look |
|---|---|---|---|---|
| Step | 24 | 8 x (16.5 down to 1.2) x 1 | x -85, z -662.5 to -685.5, each 0.667 lower | Slate 84,82,78, no collision |
| Nosing | 24 | 8 x 0.14 x 0.22 | front edge of each step | Slate 80,77,73 |
| Ramp | 1 | 8 x 0.6 x 28.84, 33.7° | -85, -6.4, -673.7 | invisible; this is what is walked on |
| LandingFloor | 1 | 8 x 1 x 6 | -85, -14.5, -689 | Slate, collides |
| TrenchWall | 30 | 3 x 18.6 x 2 | x -90.5 and -79.5, y -15 to 3.6, z -663 to -691 | Slate 80,77,73, collides |
| Coping | 2 | 3.6 x 0.5 x 31.5 | x -90.5 and -79.5, y 3.75, z -676.25 | dark Slate 68,66,63; top 2 above the ground |
| HeadStone | 1 | 10.8 x 0.8 x 1 | -85, 2.6, -661 | dark Slate, collides: a sill to step over |
| Top | 1 | 2 x 2 x 2 | -85, 3, -659 | invisible marker |
| Two torches | 6 | meshes 73227220868511, 124056834774004, 98139660416897 | x -88.07 and -81.93, y -8.6, z -690 | light range 24 each |
| LanternPost | 6 | meshes 82906127998604, 77365338170948, 138730202231259, 93360379310105 | -78, 2 to 12, -660 | light range 26 |

**At its foot, `Cellar.Door` (z -693):**
- `WallW` 10.5 x 12 x 2 and `WallE` 18.5 x 12 x 2, tops at y -3; a dark `Lintel` 5 x 3.5 x 2.
- Two leaves 2.5 x 7.5 x 0.8 at x -86.25 and -83.75; lock mesh 124599346820561, key 133129606850395.

**Behind the door** (floor y -14; the builder's header says -12, its line 37 is right):
- Larder: x -96..-66, z -706..-694, ceiling slab y -6.3..-3, with `Chest`.
- Low passage: 5 wide, 4.3 high.
- Small vault under the Dairy: x -44..-26, z -716..-700, with `Hoard`, a dais and three `Burrows`. Its `Pool` is a flat SmoothPlastic plate 12.5 x 0.65 x 15, not water.

**The cut in the earth:**
- Trench: x -92..-76, z -692..-660, from y -16 to the sky (16 x 32). The rooms are cut at y -20..-4 inside x -104..-20, z -720..-688.
- Every ground cell round the trench is full earth.
- Smooth terrain reaches 2 studs into a hole and sags at its edge. So a groove about 2 wide and 1 to 1.5 deep runs along both walls and before the HeadStone, with three grass tufts half sunk in it. A raw straight face of earth (y -3..2) shows above the door.

**Around it:**
- The Kitchen Hall (x -105..-65, z -654..-625) is timber, daub and thatch. Its back wall (z about -649) faces the pit and has no door or window at ground level.
- Cook's House x -121..-99, z -698..-680. Dairy x -40..-20, z -711..-689. A wagon x -70..-55, z -668..-653.
- Nothing else stands in x -98..-70, z -694..-652. The strip x -128..-92, z -680..-652 is free ground.

## A2. What it is for, and which names must stay
It is the way to the optional deed `cellar`: find the key in one of five spots in the yard, open the door, take the larder chest, crawl, lift the hoard, and 2 crawlers dig up. The gate never waits for it (`configs\Trials.luau` 76-96).

`scripts\Server\World\Trial\Cellar.luau` finds things by name anywhere under `Cellar`:
- `Top`: the spoken line within 34 studs (317-320).
- `Door` with `LeafW`, `LeafE`, `Lock` (240, 344, 389); `KeyTurn` through `Trial\Fixture`.
- `Chest`, `Hoard`, and `Burrows` with each child's `Pit` and `Rubble` (172-179, 354).
- `Zone` is found by its tag `TLK_LightZone` (profile `Cellar`, `configs\LightZones.luau` 84).

**So in `Stair` only `Top` is needed.** Steps, walls, copings, head stone, torches and lantern may all go, as long as something can be walked on. DressVault expects the folders `Stair`, `Larder`, `Cistern` and `Crawl` by name. No spec and no client script names the cellar.

**Trap:** a rerun of BuildCellar pastes back `ServerStorage.CellarTerrainBackup` (x -100..-20, y -16..0, z -720..-656), deletes `Cellar` and builds the tomb again. After that DressVault and DressDoors must be run again. Safest is a small new tool that replaces only `Stair`, with BuildCellar's own lines changed too.

## A3. Why it looks like the tomb of Vergina
- An open, roofless, dead straight walled way going down to a façade is exactly the entrance passage of a Macedonian tomb.
- The façade is symmetrical: two piers, a dark lintel, a double door, one torch each side.
- The walls stand 1.6 above the ground with a wide dark cap on both long sides, and a slab lies across the head. That is a kerb round a grave.
- One flat grey stone without joints, 24 identical steps, and cut earth with no spoil, mud or wear.
- It belongs to no building: 11 studs of bare ground, then a blind wall. The hole is almost as big as the hall.

## A4. Corrected design: a covered cellar stair, a drain, a rubbish heap
A real kitchen yard has cellar steps under a small roof against the weather, a gutter from the kitchen, and a midden.

**1. Make the hole smaller** (whole cells, no paste needed):
```lua
Terrain:FillBlock(CFrame.new(-78, -8, -674), Vector3.new(4, 16, 28), Enum.Material.Ground)  -- x -80..-76, z -688..-660
Terrain:FillBlock(CFrame.new(-86, -8, -662), Vector3.new(12, 16, 4), Enum.Material.Ground)  -- x -92..-80, z -664..-660
Terrain:FillBlock(CFrame.new(-84, -2, -690), Vector3.new(16, 4, 4), Enum.Material.Ground)   -- earth again over the door wall, only y -4..0
```
- The hole left is x -92..-80, z -688..-664 (12 x 24).
- Do not fill z -692..-688 below y -4: that is the larder's own margin, and the earth would come through the door wall.
- In BuildCellar, line 256 becomes `carve(-92, -80, FLOOR - 0.6, GROUND + 6, -664, -688, 0)`.

**2. Walls.** West x -92..-88.5, east x -82.5..-80, both z -664..-692, from y -15 to an uneven 2.6-2.9. They hide the earth's edge, which reaches x -90 and x -82. Use uneven rubble in the Dairy's `Masonry` colours (111-128). No caps.

**3. Stair.**
- 6 wide (x -88.5..-82.5, half a stud off the door's middle, so not symmetrical). 20 steps, 0.8 down and 1.0 deep, from z -666 (y 2) to z -686 (y -14), 38.7°.
- Treads: the worn mesh `Step_Stone` 119720135541448 (4 x 0.95 x 1.89, already used 57 times in the Keep) at about 6.2 x 0.9 x 1.5, each turned a degree and moved a little; dark solid stone under them. Invisible ramp 6 x 0.6 x 25.6. `LandingFloor` stays.
- Instead of the HeadStone: one threshold stone level with the earth, x -89..-82, z -666..-662, top y 2.05.

**4. Over the landing.** Slab x -92..-80, y -6.3..-3, z -692..-685.5 (7.7 clear; it hides the earth hanging to y -6). On it an end wall z -687.5..-685.5, y -3..2.9. The door is then at the end of a short dark vault, not in a façade.

**5. Roof.**
- `openShed(f, at(-85.5, -675, "W"), 22, 7.4, 7.5, { kind = "thatch", pitch = 48, overhang = 1.5, gableOver = 0.8 })` from `tools\BuildWards.luau` 1325. Its posts fall on the walls (x -89.2, -81.8). The helpers there are local functions, so copy them.
- Close the sides with wattle (`hurdles`, 2218) up to y about 6.5, board the south gable, leave the mouth open to the hall.
- One torch only, at the door. Hang the lantern under the first tie beam, or leave its post by the mouth.

**6. Earth.**
- Bank the grooves (x -95..-91.5 and x -80.5..-77) with `Spoil_1` 104950236289218, `Spoil_2` 137088571751213, `Mound_1..3` 81846370513513 / 82585368928610 / 127484145382819 and `Clod` 72759813123777. All are in `ServerStorage.Assets.Retired.Area4`.
- A trodden mud path x -88..-80, z -664..-652. A plank back door in the hall's bay x -87.6..-82.4 ties the stair to the kitchen.

**7. Drain and heap.**
- An open stone gutter, 1.2 wide and 0.5 deep, edged with `Kerb` 119960956418066, from the hall wall at (-97, -650) to a rubbish heap at x -101..-93, z -672..-658: spoil, straw, broken jars, kitchen bones, a spade.
- Keep x -112..-103 free (the cook's path). Casks and a bucket go between the wagon and the mouth.

**Smallest first step, if time is short:** delete both `Coping` and the `HeadStone`, and lower the TrenchWall tops from 3.6 to at most 2.0 (BuildCellar 279-288).

## A5. What is under it, and the way down to the great cistern
- Solid earth lies under all of area 3 (x -168..168, z -728..-476) from the surface to y -48, and nothing below that. Under the cellar's lowest cut (y -20) there are 28 studs left. Keep every cut above y -44.
- There is no other room. The nearest is area 4's Catacombs (z below -737, y about -70). Its light-zone box begins at z -730, so stay north of that.

**Best place, literally below the kitchens:** cut x -104..-16, y -36..-8, z -656..-576 (88 x 80).
- I checked x -108..-12, y -40..0, z -656..-572: 5,040 of 5,040 cells are full earth, and no part lies below ground there.
- Floor y -32. Real terrain water in the cells y -32..-28. Ceiling slab y -14..-9.9, so 14 clear over the water and 12 of earth above.
- The boarded well at (-25, 2, -590) stands over it and can be its light shaft.

**Way down:**
- A second opening in the landing's west wall: x -92, z -691..-687, y -14..-7.
- Then a flight at x -100..-94, from z -686 (y -14) to z -662 (y -32): 18 down in 24. An arch at z -656 leads in.
- The earth there is whole (360 of 360 cells north of z -688).
- One landing, two doors: the larder with its key, and the drowned stair.

**Second choice:** under the garden, x -20..84, z -716..-636, y -44..0 (5,720 of 5,720 cells full), through the small vault's east wall. The dais and the hoard stand against that wall and must move first.

Give the cistern its own light profile with the new `Fog` field. The `Cellar` profile has none.

*Found by the way:* two stray skulls hang in the void at (-18, -69.8, -717) (`Area4.Catacombs.Bones.Skull`).

---

# B. HOW MANY OF THE DEAD

## B1. Before (`8352a55`)
Each group = `max(1, round(count x party x (1 + 0.4 x Danger/100) x depth))`; `flat` groups had no depth.
- Party 1 / 1.4 / 2.0 / 2.5 for 1 / 2 / 4 / 6 players. Depth 1, 1.15, 1.3, 1.55, 2.1, 2.4, 2.6, 2.85, 3. Hard is 25 Danger, so x1.10. Six players are always Hard.
- Example, first surge of area 5 for four on Normal: 3 x 2.0 x 2.1 = 12.6, so 13 shamblers; 1 x 4.2, so 4 runners; 17 together.

| Area | 1 N | 2 N | 4 N | 1 H | 2 H | 4 H | 6 H | Kinds (1 N / 4 N) |
|---|---|---|---|---|---|---|---|---|
| 1 | 15 (4/5/6) | 22 | 30 (8/10/12) | 15 | 23 | 33 | 42 | shamblers |
| 2 | 30 (6/6/8/10) | 41 | 60 (12/14/16/18) | 33 | 45 | 67 | 82 | 17 shambler + 13 runner / 35 + 25 |
| 3 supper | 22 (7/7/8) | 28 | 41 (13/13/15) | 22 | 32 | 47 | 57 | 15 sh + 6 run + 1 heavy / 29 + 10 + 2 |
| 3 deed | 4 | 5 | 8 | 4 | 6 | 9 | 11 | crawlers |
| 4 | 6 | 9 | 10 | 7 | 10 | 10 | 10 | crawlers (cap: ten niches) + the Doctor |
| 5 | 29 (8/8/8/5) | 43 | 60 (17/16/17/10) | 34 | 46 | 67 | 85 | 14 sh + 8 run + 4 spear + 2 archer + 1 heavy / 29 + 17 + 8 + 4 + 2 |
| 6 | 15 (5/5/5) | 21 | 30 | 15 | 21 | 33 | 39 | 3 shambler : 1 runner, + the Huntsman |
| 7 | 20 (8/6/6) | 27 | 36 (16/10/10) | 21 | 28 | 41 | 49 | 11 sh + 6 run + 3 spear / 21 + 10 + 5 |
| 8 | 16 (9/7) | 21 | 31 (17/14) | 16 | 23 | 33 | 43 | 9 sh + 3 run + 1 knight + 3 spear / 17 + 6 + 2 + 6 |
| 9 guard | 2 | 3 | 4 | 2 | 3 | 4 | 6 | spearmen + the King |
| **Run, without the deed** | **155** | **215** | **302** | **165** | **231** | **335** | **413** | |

- At once: areas 1-3, the biggest wave or course. Areas 5 and 7, worst case nearly all, because surges do not wait for each other.
- No trickle or endless spawner is live: `pressure = {}` in every trial. The old encounters `area_3` to `area_8` were never used (`ownsWaves`).

## B2. Now (`44be452`), checked
`Scaling.many` = `floor(count + (full - count) x (players - 1)/7 + 0.5)`. It is the same on Normal and Hard, with no depth and no Danger. My own sum over the committed configs:

| Area | Lines | Groups, `count`→`full` | 1-4 players | 5-8 | Most at once |
|---|---|---|---|---|---|
| 1 | `configs\Encounters.luau` 59-71 | sh 2→3; sh 1→2 + 1; sh 2 + 1→2 | 7 (2/2/3) | 10 (3/3/4) | 3 / 4 |
| 2 | same, 82-95 | sh 2→3; sh 1 + run 1→2; run 1→2; sh 1 + run 1 | 7 (2/2/1/2) | 10 (3/3/2/2) | 2 / 3 |
| 3 | `configs\Works.luau` 50-65 | sh 1→2 + 1; sh 1 + run 1→2; run 1 + heavy 1 | 6 (2/2/2), with the deed 8 | 8, with the deed 10 | 4 / 5 |
| 3 deed | `configs\Trials.luau` 92 | crawlers 2 | 2 | 2 | 2 |
| 4 | `configs\Catacombs.luau` 136 | crawlers 7→10 | 7, 7, 8, 8 | 9, 9, 10, 10 | all, each in its niche, + the Doctor |
| 5 | Works 90-102 | sh 1→2 + run 1; spear 1→2 + sh 1; run 2→3; heavy 1 | 7 (2/2/2/1) | 10 (3/3/3/1) | worst case all |
| 6 | `configs\Forest.luau` 66 | 2→3; 2→3; 3→4 | 7 (2/2/3) | 10 | 3 / 4 a fire, + the Huntsman |
| 7 | Works 121-123 | sh 3→4; run 1→2 + spear 1; run 1 + sh 1→2 | 7 (3/2/2) | 10 (4/3/3) | all, within 21 s |
| 8 | Works 143, 147 | sh 2→3 + run 1; knight 1 + spear 1→2 + sh 2→3 | 7 (3/4) | 10 (4/6) | worst case all |
| 9 | Trials 317-323 | spear 2→3 | 2 | 3 | + the King |

- Whole run: 57 for 1-2 players, 58 for 3-4, 80 for 5-6, 81 for 7-8, plus the deed's 2. In areas 1 and 2, whoever is left from the area behind may still follow.
- `scripts\Tests\Dead.spec.luau` agrees with this on paper. Two things I looked for are fine: `Trial\Forest.luau` raises `litCount` before `rise()`, so no nil index; `AreaWaveService` returns quietly when an encounter is missing.

## B3. Suggested: let 3-4 players feel it too (only `full` values change)
Now 1, 2, 3 and 4 players meet exactly the same, then it jumps by 3 at five players. Splitting the growth 2 + 1 gives 7, 7, 8, 8, 9, 9, 10, 10, as area 4 has already. Dead.spec still holds by my calculation.
- Encounters 59 `full = 4`, 71 drop `full`. Encounters 82 `full = 4`, 90 drop `full`.
- Works 50 `full = 3`, 58 drop `full` (area 3 with the deed: 8, 8, 9, 9, 9, 9, 10, 10).
- Works 94 drop the spearman's `full`, 98 `full = 4`.
- Forest 66: `Rise = { { count = 2 }, { count = 2, full = 3 }, { count = 3, full = 5 } },`
- Works 121 `full = 5`, 123 drop `full`.
- Works 147 drop the spearman's `full`, shamblers `full = 4`.

## B4. What each task needs, and what becomes empty
- **Areas 1, 2:** the ropes and the winch never look at the dead, and clearing opens nothing. With 7 and a 2-second rest between waves they may all be down before the work is half done. **Suggest longer rests:** 8 s in area 1, 15 s in area 2. `WaveService.luau` 64 already reads `restBetweenWaves`; `chamber()` in Encounters needs a third argument.
- **Area 3, supper and deed:** these two do finish by killing, so each needs at least one body. They have it. With courses of 2, `Patience` (40 s with 2 or fewer left) always sends the next course after 40 s.
- **Area 5:** one body within 9 studs stops the ram, so the surges are its excitement. None is needed to finish.
- **Area 7:** 32 seconds until the gate is up, and the dead are the only threat. This will feel thinnest for four players, so do B3 here first.
- **Areas 4, 6, 8, 9:** the levers, fires, shots and the King carry it.

## B5. To decide or correct
1. **The fight per head falls steeply with a party.** The health of all the dead in a run was 13,956 for one and 32,684 for four (Normal). It is now 5,724 and 6,922. If four feel idle in a test, do B3 first. Only then raise `PlayerCount.EnemyHealthMult` for 2 / 3 / 4 from 1.1 / 1.15 / 1.2 to about 1.2 / 1.35 / 1.5 (`configs\Difficulty.luau` 37-39).
2. **Area 9** sends 2-3 besides the King. That fits "the rest is the main boss". If 7-10 is wanted there, call the guard again in a later phase.
3. **XP:** for a lone player the kills of a run paid 328, now 132, about -200 of some 2,300 for a won run. To keep it, set `Kill.Standard` 2 → 6 (`configs\Experience.luau` 58) and use smaller example kills in RunXp.spec, or its 4,000 limit breaks. `configs\Profile.luau` 59, "slaying" 0.05 → 0.15 a kill.
4. **On Hard the Doctor's Chase is 15.8 x 1.025 = 16.2**, just over a walk (16). `scripts\Tests\Catacombs.spec.luau` 213 promises the opposite, but tests only the base number. 15.6 would keep the promise on plain Hard. At Danger 100 he is 17.4 anyway.
5. **`scripts\Client\UI\DepartureUI.luau` 680** says "tougher and strike harder". Damage does not grow. Better: "Hard: the dead are tougher. What hunts you is quicker."
6. **Stale texts:** `Trial\Cellar.luau` 25 and 36; `docs\systems\Works.md` 33; `docs\systems\Multiplayer.md` 32; `docs\plans\WhereWeStopped.md` 60 (not ticked).
7. **Dead data:** `EnemyDamageMult` in Difficulty.Areas is read by no script. `configs\RetiredTrials.luau` 110 names encounter `area_6`, which no longer exists; it matters only if that trial comes back.

## B6. Every archer that is still named
**Done in `44be452`:** Audio, Difficulty, Encounters, Enemies (entry), Items, Loot, Works, ZombieAnims, ZombieMotion, BareHands.spec, CheckSync, Bestiary 168 and 238, ZombieLooks 23.

**Still wrong, to correct:**
- **"The King keeps his bow"** (`docs\systems\Encounters.md` 55, Dead.spec 121) is not true: he has had a sword and no bow since 2026-11-14. His `Ranged` block and `AttackRange = 80` in `configs\Enemies.luau` (349, 361-369) never act, because `King.luau` sets `ranged = false` in each phase (365, 552, 726) and line 505 is `nil and ...`. Remove the block, that dead branch and the King's exception in Dead.spec.
- Comments: Enemies 45, 74, 98, 367; `configs\Weapons.luau` 29.
- Docs: Bestiary 269, 312, 422; Animation 102, 130, 206, 223, 247; Trials 149, 156, 177, 192; AreaPlan 196; Arsenal 161; Spoils 51 and 80; Realism 32; `docs\Todo.md` 45-49.

**Must stay:**
- **The model `ServerStorage.Assets.Undead.undead_archer`.** The lobby's guards and `living_archer` take their bow or body from it (`tools\PackLobbyFolk.luau` 32, `tools\zombie\Cast.luau` 601-697, `Outfit.luau` 250 and 305, `Pictures.luau`, `BuildUndead.luau` 1419 and 1611, `LoadAlbum.luau` 427, `LoadOpening.luau` 201).
- **Living archers:** `configs\LobbyPeople.luau` 62-74, `configs\AlbumFilm.luau` 770-905, `cured_villager_bow` (Enemies 512), BowMotion, FolkMotion, ZombieAnimController 149 and 817, WeaponPose 52, BareHands.spec 100.
- **General ranged code and specs:** EnemyBrain, EnemyAIService 899, ProjectileService, RangedCombatService 6, EnemyBrain.spec, BowMotion.spec. `Trial\Doctor.luau` 12 and 208 means the player who shoots.
- **Only a name:** `face == "archer"` in King.luau, his second phase.
- **Retired data:** RetiredTrials 97, 191, 192, 415; Trial Board and Siege headers.

**Your call:** `tools\film\shots.py` 143 and `figures.py` 20 still put `dead_archer` in the advert film's crowd. That is fine without a bow; if a bow shows, take him out.

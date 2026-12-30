# The Catacombs: area 4, tunnels dug in the earth, and a blind Doctor who hears

First built 2026-10-31; **dug again on 2026-12-27 (0.65.0)** after the developer had walked it: 30 to 40 minutes of going round without finding
anything, walls that looked like blocks with a picture on them, square crawl holes, too much light, too many dead. The first version (396 cells, seven pockets,
an axe, a key, nine pages) is in git before `0f496c6`. Everything here is data (`configs/Catacombs`, `configs/CatacombsMaze`) and a few small
rule modules with tests; the earth is dug by `tools/BuildTombs.luau`.

**Words.** *Cell* = one square of the floor plan, 16 studs. *Passage* = a tunnel in the earth, 9 wide and 9 high. *Hall* = a large room. *Small room* =
behind a round hole in a wall, for one crouched body: a chest, and a place to hide. *The Doctor* = the big blind dead one. *Noise* = anything
that can be heard.

## 1. What the developer decided (2026-12-27), and how it stands

| Asked for | How it is |
|---|---|
| Real sand and earth, no blocks with a picture | the passages are Roblox terrain, dug voxel by voxel, uneven, with drifts of sand; arches, pillars and stairs are modelled stone |
| The see-through squares on the floor out | gone |
| Smaller and easy to understand | 62 cells instead of 396; two loops round a hall in the middle, no long dead ends |
| A meeting place in the middle with a map on a pillar | **The hall**, first thing after the way down; a small "Map" with an arrow; `E` opens it on the screen: rough shapes and names, no players, no road drawn |
| A small round hole and a tiny room instead of the squares | five small rooms (`pocket1` to `5`): a ring of stones, a room of one cell, a chest |
| Nothing to crawl through from one passage to the next | `CatacombsMaze.Low` is empty |
| 60% fewer dead | about seven crawlers for one player |
| Less light | the lantern reaches **9.4 studs, two fifths** of the 23.6 it did (2026-12-30, the developer's word); see "2b. The dark" |
| STAY QUIET smaller | one plank by the mouth |
| Nobody crosses the yard above the ground | the whole yard is a burial hill from wall to wall, with two hollows: the way in and the way out |
| He kills at a touch, small reach, a good end | see 3 |
| He never dies | arrows and blades only tell him where to go, the test bow too |

## 2. The way through (meant for about ten minutes; nobody has timed it yet)

1. **The hollow and the table.** A lantern each (hold), a page of four lines ("He is blind. He hears.").
2. **The deep stair**, 72 down.
3. **The hall**: the map, four ways out.
4. **Three levers, in any order:** *The bones*, *His room*, *The cells*. Each pull is loud (112).
5. **The third lever opens the gate**, and he hunts for 45 seconds: a last run through *The gate*, the road and up the stair.
6. **Three ropes** ring bells far off: a way to send him somewhere else. **Five small rooms** to hide in. **Four short pages** (a deed, not needed).

One player can do all of it; more are only faster.

## 2b. The dark (2026-12-30)

- **Your own lantern** reaches 9.4 studs: both walls of a passage, and nothing of the next one. Of its own iron only the four corner posts throw a shadow (their stripes walk
  along the walls); the plate and the pot under the flame would have kept the light from the floor.
- **Sight ends at 20 studs**, black, on every machine (`configs/LightZones` `Fog`, `LightZoneController`). A weak machine draws lamps without shadows and saw far down a passage
  that was black for the others.
- **Flames far off are points of light** (`GlintController`): candles from 90 studs, a friend's lantern from 60, the Doctor's glass eyes from 44, when nothing stands between.
- **Many lanterns do not light it all** (`Shared/LanternLight`): each of the others gives half its light and three quarters of its reach, and those that stand together share 0.9 of one
  lantern. Reckoned for eight players in one place: 1.1 to 1.2 times the light of one alone (it was 7.3 times).
- Whoever has fallen and looks over a friend's shoulder sees the friend's dark by the friend's lantern.
- **He is seen before he touches you:** a faint light before his mask (`Domain/HunterGlow`), and your flame never shrinks under 6.5 studs.
- *Reckoned and read, not yet seen in Studio* (all four picture qualities; two and more players).

## 3. The Doctor

- **He hears** (`Domain/Hearing`, along the passages; earth stops it): a walking step 26 studs, a running one 52, **a crouched one 5, measured straight**. A body
  that stands still makes no sound at all.
- He goes to the loudest thing he heard in the last 8 seconds, stands and listens there for 5, then goes on his round. His steps are heard from far, a
  heart beats faster as he comes near, and the lantern gutters at his feet. Far down a passage his two glass eyes are seen first: time to stand still.
- **To be caught he has to touch you** (2.4 studs, middle to middle): standing against the wall of a passage he goes past. It should be hard to be caught, because it
  is the end at once.
- **17% quicker** since 2026-12-30 (the developer: "15 to 20%"): 8.2 on his round, 12.3 toward a noise, 15.6 after somebody, 17 in the hunt after the last lever. You walk
  at 16, run at 24, creep at 8.
- **Broader, not longer-armed:** trunk 18%, limbs 17%, hands 15%, head 8% wider and deeper (`configs/Enemies.plague_doctor.Broad`, `Domain/Broad`; his length and his
  reach are what they were). It is done to his master body when the server starts, so nothing in the saved place is changed and nothing is uploaded.
- **He comes and he goes** (`Doctor.Pull`, `Domain/DoctorBrain`). The longer nobody has been near him, the surer his next stop is two or three cells from somebody (15% at
  once, 90% after 70 seconds alone). When he has been about them for 32 seconds without a catch he goes as far away as there is. So nobody walks for minutes without
  hearing him, and nobody has him at the heels without a breath between. (Until now he was meant to stroll toward players and never did: the number for it did not exist.)
- **The end:** his hands come up and are on you, the picture goes to his face and to black. Then he stands there for 2.6 seconds and goes home, so nobody gets up under him.

## 3b. Wood and stone (2026-12-30, "the logic of how the wood was put there does not stand")

- **The five holes** are dug narrower: a throat 5.2 wide and 5.4 high where one bends, a small room behind it, firm earth beside the mouth. What holds the throat up
  stands INSIDE it and in the earth on both sides: miners' timber (two frames, three boards on their caps) in holes 1 to 3, a mason's arch beside the built halls in 4 and 5.
- **The miners' timber of the ways** holds a roof now: six rows of three frames, four studs apart, with old coffin boards from cap to cap. No frame stands alone.
- **Everything stands on the ground.** The earth rises to the walls over its last studs; what was set by one point of it hung in the air in front. Builder's rule: `seat()`.
- **A bell's rope** hangs over an arm and goes on into the wall (it rings a bell far away). A doorway of a hall never has a foot in the mouth of a hole.
- **Checked without Studio:** `node tools/luau/checks/tombs.js` digs and builds it all offline on the saved earth and measures it: feet on the ground, ends of beams in the earth,
  8.1 studs free under the timber (his hat is at 7.3), every lever, bell, paper and chest reached, the chests only bent down and never by the Doctor.
  `tools/luau/checks/tombs_look.js` takes photographs of it.

## 4. Built where

| What | File |
|---|---|
| Numbers, words, the names on the map | `configs/Catacombs.luau` |
| The plan | `tools/catacombs_plan.js` writes `configs/CatacombsMaze.luau` |
| His mind, his ears, the plan as a graph | `Domain/DoctorBrain`, `Domain/Hearing`, `Shared/World/CatacombMaze` (`Tests/Catacombs.spec`) |
| His body in the world, the errand | `Server/World/Trial/Doctor`, `Trial/Catacombs` |
| The map on the screen | `Client/UI/MapUi` |
| Heart, rumble, the lantern's fear | `Client/Controllers/DreadController` |
| The dark, the others' lanterns, flames far off | `Client/Controllers/LightZoneController`, `LanternShadeController`, `GlintController`; `Shared/LanternLight`, `Shared/LightZone` |
| The earth, the hill, the stones | `tools/BuildTombs.luau` ("earth", then "things"); the models `ServerStorage.Assets.TombKit`; its check `tools/luau/checks/tombs.js` |

## 5. What was learned

- The last step of each stair must stand in the doorway at its foot (turns 2.75 and 3.25).
- A roughness picture made for one quality reads black on another: look at every material on Medium too, it is what most players have.
- With streaming, a body set down far away waits for the ground: `RequestStreamAroundAsync` first.
- Below the ground no light on a body but the lantern's. "Below the ground" for a light is `Catacombs.isDark`: the passages and both stairs from the second step down.
- Not yet: a person who has not seen it before, walking it without help. That is the test that counts.

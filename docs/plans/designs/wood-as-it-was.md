<!-- The King's Wood as it was on 2026-12-30 at 02:05: what is there, measured. -->

# THE KING'S WOOD (area 6) AND ITS HUNTSMAN: what is there today

I read the working tree as it stood at 02:05 on 2026-12-30, and the saved place. `configs/Forest`, `Trial/Forest` and `Trial/Huntsman` were edited by someone else at 01:59; I report the new state. I changed nothing in the repository.

- Coordinates are (x, z), with y where it matters, in studs. The party walks toward -z.
- "Calculated" means I copied the Huntsman's own numbers into a small script and ran 400 walks per way of playing. It has not been seen in play. In it he walks in straight lines, and the player's body never steps aside.
- W = `Workspace.Gameplay.Battleground.Decorations`. S = `ServerStorage.Assets`.

## In short
1. For someone who knows the way, the wood lasts about two minutes. In that time he is before your eyes and inside your lantern's light for **0.3 to 2.3 seconds in all**.
2. The reason is that **a look stops him from 42 studs, but the lantern shows only 23.6**. Between the two he is frozen and invisible. He also walks 8.5 to 13 while you walk 16, so he trails behind in the dark.
3. He is either nowhere or suddenly on you. There is no visible approach.
4. **There is a bug (from the code): a fire can lock him for the rest of the run** (section 5, item 1).
5. Nothing else in the wood does anything. It has no light, flame or sound of its own, and nothing hangs or moves.
6. The base is good: the rule, the dark, his body, the heart, the catch scene and the shape of the Hollow.

## 1. What a player lives through
One newcomer alone, walking. Order: board, camp, orchard, Hollow, out (calculated times).

| Time | The player | The Huntsman | What frightens |
|---|---|---|---|
| 0:00 | Gate line (153,-1230). The camp fire (136,-1238) burns behind him | Not there | Banner "THE KING'S WOOD / Do not turn your back."; the light sinks in 2.6 s |
| 0:04-0:16 | Reads the board, back to the wood | Put at (-60,-1330) at 0:04, 189 away; stands breathing, wakes at 0:16 | Nothing |
| 0:16-0:30 | Bend, fork (70,-1342), camp | Comes at 15, then 8.5; about 70 away, in the dark | Nothing |
| 0:30-0:33 | Holds E at the camp fire | 67-88 away, gains about 24 | Horn, sounded from his own place; "It is catching. Watch the trees." |
| 0:33-0:38 | Turns back toward the fork | Met head-on near (75,-1385) | **First sight**, frozen in mid-step; "He only moves when you look away." |
| 0:38 | Already walking away | - | Two dead rise behind him. They see only 34 studs, so they usually never meet him |
| 0:38-0:51 | Fork, middle, orchard | 26 to 76 behind | Nothing |
| 0:51-0:54 | E at the orchard | 60-80 away | Horn |
| 0:54-1:15 | Breach, fallen trunk, 130 studs of mud | 28 to 73 behind | 20 s of nothing |
| 1:15-1:22 | E at the Hollow, then turns round | **7-11 studs in front of him at (-261,-1410), on the only way out** | The one great moment of the area, and it is chance |
| 1:22-2:02 | 641 studs back and out | 15 to 90 behind | Nothing. "Far off, a gate groans up." The run out is a walk |

**Other ways of playing:**
- **Straight to the orchard:** he passes 24 studs from the Huntsman, who stands idle in plain view. The line about him appears at about 0:14, from 41 studs, when only black can be seen.
- **Lingering at that fire:** in the calculation, whoever then looks into it for 1.5 s or more is mostly taken at about 0:25, before he has ever seen him.
- **Straight to the camp:** the first fire is lit while he still sleeps, 186 away.
- **With friends:** he goes for the nearest player only. One pair of eyes holds him for everybody, and three groups at three fires finish in under a minute.

**When he takes somebody:**
- It is a 1 s scene (view narrows to 42 degrees, black, a blow), then you are down.
- Alone: back to the lobby, or 100 gold (half life, you wake at the gate camp). With friends: a free lift, 3 s within 10 studs.
- He leaves for 24 s plus the walk back, so the lift is safe.

## 2. Geometry and light
**Size:**
- Inner wood: x -171 to 171, z -1246 to -1461.
- Breach in the west wall (x -188): z -1268 to -1306, crest y 12 against y 4 on both sides.
- Hollow (old moat): x -232 to -302, z -1236 to -1474, mud at y -2 to -4.
- Gate in (153,-1230), gate out (-153,-1480), both 46 wide.

**Paths (6.4 wide):**
- In: (153,-1246) (128,-1290) fork (70,-1342) middle (4,-1330) (-56,-1306) orchard (-96,-1282).
- Camp: fork (88,-1400) (96,-1430).
- Hollow: orchard (-140,-1288) (-176,-1287) (-205,-1287) (-236,-1290) (-262,-1340) (-266,-1436).
- Out: middle, junction (-30,-1392), (-96,-1440), (-153,-1462).
- Camp to junction by (30,-1446).

**Distances:** gate to camp fire 236; gate to orchard 323; orchard to Hollow fire 313; camp to way out 291.

**Watch-fires:** orchard (-96,-1268), camp (96,-1436), Hollow (-266,-1436). The clearings are 13 round each fire, 34 for the orchard, 24 for the camp.

**Trees:** 270, and each has an unseen trunk that collides and stops sight.
- 176 stand in the inner wood. Trunks are 1.1 to 3.6 thick (median 1.6), about 15 apart.
- Thickest: ancient oaks (36,-1300), (-40,-1440), (-216,-1420); beeches (-57,-1269), (-36,-1297), (-153,-1333).

**Sight:**
- He is 4.4 wide and 9 high with the antlers. From the places where players stand, within 45 studs, a trunk covers him wholly in 0-4% of directions and partly in 0-34%. **The dark hides him, not the trees.**
- Longest sight: gate, camp, breach, way out. Shortest: orchard, Hollow middle.
- No trunk thicker than 1.5 stands within 24 studs of any of the three fires.

**What does hide a body:**
- Three earth mounds at the camp, 14-16 wide and 14-20 high: (112,-1456), (120,-1428), (78,-1462).
- The hut (82,-1446) and the shed (-120,-1250). Both doors face away from the fire.
- The fallen trunk in the Hollow, from (-225,-1300) to (-267,-1306). It is 5 thick with its underside about 4 studs over the mud, so it sits at eye height across the way. A standing body has to go round its west end at (-269,-1306).

**Light:**
- Zone: Ambient (2,2,3), Brightness 0.05, haze 0.42.
- Lantern reach 23.6, shrinking toward 14 when he is at your feet.
- Three candles 20; burning fires 34 (safe within 16); gate camp 44, which reaches z -1282.

**Hanging things, graves, tents, chains:** none. The only bones are a skull and ribs at the board.

**The dead:** now 2+2+3 alone and 3+3+4 for eight. They rise at:
- orchard: (-117,-1292), (-80,-1300)
- camp: (99,-1413), (65,-1445)
- Hollow: (-257,-1388), (-268,-1298), (-257,-1293)

## 3. The Huntsman

| Thing | Number |
|---|---|
| Speed with 0/1/2/3 fires | 8.5 / 10 / 11.5 / 13 (up to 10% more with full Danger) |
| Farther than 90 studs / leaving after a catch | 15 / 18 |
| You | walk 16, run 24 for 6 s |
| A look holds him | within 42 studs, 50 degrees each side of the body, clear line; a 0.45 s glance away is forgiven |
| He takes you | at 3.1 studs unseen, at 1.9 even if watched |
| Stare | after 7 s (within 40) the lantern goes out for 0.75 s; he comes at 9, never nearer than 9 |
| Firelight | he stops 17 studs from a burning watch-fire |
| E at a fire | 3 s, then 5 s until it burns and is safe |
| How far you can turn with E held | 58 degrees each side, so 144 degrees behind stay blind |
| Heart / his step | from 55 studs / heard to 60 |
| After a catch | goes to the farthest of (30,-1270), (-130,-1400), (60,-1380), (-266,-1300) for 24 s |
| How he chooses where to stand | **He does not.** He walks the shortest way to the nearest player outside firelight and stops where a look catches him |

**When he feels like a machine**
- He always takes the shortest way. He never waits, peeks, circles or appears ahead of you.
- He always holds the same half-step. There is no other pose between two looks.
- A stare is safe for ever. From 40 studs he needs five lantern failures, 35 s or more.
- The server decides the freeze, so by the code he glides on for about a quarter of a second after you turn. The player sees him stop.
- He moans like any of the dead (`Audio.DeadVoices.the_huntsman = 0.7`), even while frozen. The horn gives away his place.
- When he finds no path he slides straight through trunks.

**When he is not there at all**
- The first 16 s, and usually until 0:33.
- Whenever you walk.
- When E goes down. The design page calls this "the whole tension of the place", yet he is 39 to 186 away and gains only 24 to 36 in the 3 s.
- Beside a burning fire, where nothing ever pushes you on.
- About 40 s after each catch, and on the last stretch.

**Where he is unfair:** whoever reads at the board for about 33 s is taken from behind, in the glow of the gate camp, without having seen him or the line. The plan says the rule is shown once before it can kill.

## 4. What can be used without new models
Code can clone all of this while the game runs, so Studio is not needed to place it.

**Antlers, hanging, light**
- `S.Forest.StagSkull` (3.8x4x3), `S.Undead.the_huntsman.StagSkullNew` (4.7x5.8x4), `S.Arms.Antler`
- `S.WorksKit.BellRope_Hemp` (3.2 long), `S.WorksKit.Gallows_Wood` + `Gallows_Iron` (frame with hook, 10.5 high), `S.WorksKit.BellPost_Wood` + `SupperBell_Bronze`, `S.TombKit.Bell`
- `S.Props.Lantern`, `W.Area1.LanternPost`
- `S.WorksKit.ToyHorse_Wood`: the nearest thing to a doll

**Things shaped like a man**
- `W.Area3.Garden.Scarecrow`: 8.4 high, as tall as he is, and players already know it from area 3
- `W.Area1.MusterYard.Dummy` (three)
- `S.TombKit.Skeleton`, `S.TombKit.Chair`
- Any body in `S.Undead`, including a second `dead_huntsman`

**Graves and camps**
- `S.Retired.Area4.NewGraves` (176 graves), `.Churchyard`, `.CoffinYard`
- `S.TombKit.Coffin_Wood`, `Shroud_Linen`, `Roots_1`, `Roots_2`
- `W.Area1.Camp.Tent` (three, one fallen), `W.Area8.Camp.Tent`, `W.Area8.Camp.CommandTent`
- `S.Retired.ForestOuter.Places.HuntsmansLodge` (six stag skulls), `.StagStones`, `.WoodcuttersHut`, `.WatchFire_stones`

**Mist, smoke, fire**
- `Workspace.Gameplay.Surroundings.Moat.Mist.MistSource` at (-268,-1250) and (-268,-1400), almost unseen now
- Built-in smoke, fire and spark textures

**Sounds already in configs**
- Branch 9120800171, creak 9120829478, knock on wood 9120950231, rope 9120805879
- Breath 9114463219 (slowed), wind 9125742262, step 9114523358

**Not in the places:** crows or any bird (body or sound), cages, dolls, webs, a long chain. The height of the boughs is not in the files. Hang things from a pole between two trunks instead:
- over the way out at (0,-1337): trunks (15,-1338) and (-8,-1337)
- over the orchard path at (65,-1341): (61,-1348) and (71,-1332)
- in the Hollow at (-262,-1337): (-253,-1338) and (-270,-1336)
- in the Hollow at (-265,-1416): (-257,-1417) and (-273,-1416)
- on the last stretch at (-76,-1426): (-70,-1434) and (-83,-1415)

### Twenty places

| # | Where | What the player is doing | What it could be |
|---|---|---|---|
| 1 | Bend (128,-1290) | Leaves the last warm light, looks back once | He stands against it: in the path (143,-1262), or behind the oak at (156,-1286) |
| 2 | Board (114.5,-1266) | Reads 5-15 s, back to the wood | A beech stands right behind the reader; he is behind it at (114,-1274). The broken lantern (109,-1264) flares for a breath |
| 3 | Tower window (111,31,-1248) | Looks up from the bend | One candle; it goes out as you look |
| 4 | Fork (70,-1342) | Stops and chooses, cannot watch both ways | He is on the other one: (42,-1327) or (64,-1365) |
| 5 | Ancient oak (36,-1300) | Passes 36 studs south, two or three times | Graves under it, one more each time |
| 6 | Middle (4,-1330) | Crosses it two or three times | First nothing, then a lantern in the path, then the lantern dead. He is at (17,-1340) or (-10,-1338) |
| 7 | (-60,-1303) | Hurries toward the orchard candle | He is behind the thickest beech, (-34,-1296) |
| 8 | Orchard fire (-96,-1268) | Holds E, looks at the flame | Scarecrow in a gap of the rows, (-88,-1250): unseen until the fire burns, turned at the next look |
| 9 | Shed (-120,-1250), door north | Goes round a blind corner | Three knocks from inside, a candle just blown out |
| 10 | Breach crest (-188,-1287) | Climbs without seeing down; looks up at it on the way back | He stands on the crest |
| 11 | Fallen trunk, west end (-269,-1306) | Goes round a blind corner, twice | Legs seen under the trunk at (-262,-1311), gone when you are round it. On the return he stands on top, (-246,6,-1303) |
| 12 | Sunk cart (-262,-1250) | Only the curious, dead end | Candle and toy horse |
| 13 | Hollow (-263,-1310) to (-266,-1430) | 120 studs of mud and reeds, 8 s, twice | Mist rises; steps that stop one step after yours |
| 14 | Hollow fire (-266,-1436) | Holds E, only way home at his back | When it burns he stands at (-265,-1417), at the edge of the light, on that way |
| 15 | Oak on the bank (-216,-1420) | At the Hollow fire, 50 studs below it | A lantern swinging in the dark |
| 16 | Camp fire (96,-1436) | Holds E between three mounds | He walks out from behind one; smoke from its top |
| 17 | Slate (86,-1450) behind the hut | Bends to read "I see his lantern from here. It has not moved in three nights." | A real lantern at (46,-1442), nearer at each look |
| 18 | High dark doors, y 16 to 30: (166,-1355), (-166,-1355), (-108,-1462) | At the fork, the orchard path, the last stretch | A light carried past, a figure with antlers. Try the first two in the haze |
| 19 | Junction (-30,-1392), ancient oak (-40,-1440) | Hurries to the open gate | Branches break, what hung falls on the path |
| 20 | (-96,-1440) to the gate (-153,-1480) | Last 79 studs, no cover | The chase that is missing today |

## 5. Mistakes found on the way
1. **Locked for good (from the code, and calculated).** `Huntsman.luau` line 204 refuses every step that ends within 17 studs of a burning fire, even one that leads out. If he is already inside when the fire begins to burn, he stands there for the rest of the run. Among players who wait for the fires, that is 2 to 31% of runs, mostly 16 to 31%.
2. The words carved on the board still say "four fires". The game asks for three.
3. A beech 2.8 thick stands 5 studs in front of the board, at (114,-1271).
4. The charcoal mounds were meant to be 4 high. `BuildForest.luau` measures from the top of the last one, so they appear to grow with each run of the tool. A beech now stands on one at y 16.
5. The light in his eyes, seen to 95 studs, is written in `Cast.luau` but is missing from the saved body.
6. The board says he never comes into firelight, but the gate camp's light does not count for him.
7. The design page differs from the place: there is no oak in the breach, and the paths are higher than the ground, not lower.

## 6. What I would do first (my opinion)
1. Mend item 1 above, silence his moan, and keep the line about him until he is really lit.
2. Let a look hold him only where he can be seen: about 25 studs, or lit by a fire. Stare into the dark and he comes to the edge of your light.
3. Freeze him on the player's own screen at once, with five or six different still poses.
4. Let him choose places from the table, ahead of you and not only behind.
5. When E goes down, have him 26 to 30 behind you, and let a branch break.
6. Make the whole wood keep his rule: the scarecrow, the lantern, the skulls and the graves change only when nobody looks. No words needed.
7. Let the fires sink after a while, and make the way out a chase.

`Forest.spec.luau` holds today's rules and must change with them: slower than 16, a stare never kills, never nearer than 9, what he covers in 3 s must be less than the look's reach.

## 7. How sure
- **From the files:** positions, sizes, numbers and rules.
- **Calculated:** times, shares of runs and distances.
- **Only Studio can tell:** how dark it looks, whether a light shows at 100 studs, bough heights, how the late freeze looks.

**Files**
- `configs\Forest.luau`
- `configs\Audio.luau`
- `scripts\Server\World\Trial\Huntsman.luau`
- `scripts\Server\World\Trial\Forest.luau`
- `scripts\Server\Domain\HuntsmanBrain.luau`
- `scripts\Client\Controllers\DreadController.luau`
- `scripts\Client\Controllers\ZombieAnimController.luau`
- `scripts\Tests\Forest.spec.luau`
- `tools\BuildForest.luau`
- `tools\zombie\Cast.luau`

**My working data, to reuse:**

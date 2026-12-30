# The Drowned Yards (areas 2 and 3 as one place)

The stables and the kitchens are gone. In their stead lies a black lake from wall to wall, with roofs in it. **It feels the water. Stay out of it.**
Decided in [NewMap.md](../plans/NewMap.md) §4; how a place with a hunter is made in general: [Hunters.md](Hunters.md).

## 1. What happens

1. The gate opens on a small dry court. Before you a dam of planks and stone; a stair goes up it. On top: the lake.
2. **The rule is shown.** A few leaps from the dam one of the dead stands on a raft beside a lantern. He waits until you look at him, comes, and steps into the water. He beats it with his arms. A wake comes, faster than a horse; something twice a man's height gets up over him, and he is gone. Then his raft goes down with its lantern: one sees the light under the water for a while. *"It feels the water."*
3. **Height 12.** Over roofs, walls and whatever floats to the first wheel, at the west wall. Whoever turns it stands with their back to the lake. It comes, goes round before the ledge, rears up: **let go and crouch**, or the wave washes you in.
4. **Height 7.** The lake sinks five studs while you look. Roofs are upper floors now, walls and wagons come up, planks lie ready. Under the west arch, over the garden, to the second wheel.
5. **No water.** Mud, wrecks, pools. In the last pool something stands up. **RUN**: 280 studs to the gate in the east. Whoever only walks is just quick enough if they start at once; whoever stands and looks is not. *"Follow the candles to the gate!"*: the little fleet (below) lies along the way, and its candles catch one after another before you.
6. The gate falls behind the last of you, and it is at the bars.

A child's little boat with a candle is always a few leaps ahead: it is the way. At the end it lies in the mud.

**The little fleet.** Fifteen more boats like it drift about the lake without a light (`Fleet`). Nobody says what they are. When the water goes they come down with it, and it turns out where they were drifting: along the way to the gate.

## 2. The files

| File | What it holds |
|---|---|
| `configs/Yards.luau` | every number and word: the lake, the floats, the wheels, the dead, the boat, the sounds |
| `configs/Trials.luau` `[2]` | the row: `clears = { 2, 3 }`, so both numbers are paid and gate 3 opens; `configs/Castle` says that 3 is joined to 2 and that 2 has no gate |
| `Trial/Yards` | what is done in the place; tells the Drowned One, 20 times a second, who swims, who is dry, who stands on what |
| `Trial/Drowned` | its body in the world: where it can swim and run, whom it takes |
| `Domain/DrownedBrain` | what it decides while there is water (pure) |
| `Domain/YardWays` | the ways over bare ground round what stands on it (pure) |
| `Trial/LakeWater` | the water of the terrain, let down in twenty small writes |
| `Shared/World/Lake`, `Floats`, `Ledge` | how high the water stands, how high a float lies, where a swimmer can get out: one answer for server and screen |
| `Shared/World/LakeFx` | rings, splashes, the wall of water, the wake and the low hill of water over its back. Drawn by each screen for itself |
| `Client/UI/UnderWater` | what your eyes and ears are like under the water: dim, a little blurred, dull |
| `Shared/Anim/DrownedMotion` | how it moves: ten states, worked out from its skeleton |
| `Controllers/YardsController`, `DrownedController`, `SwimController` | what is seen and heard of the place; of it; and your own body in the water |
| `tools/BuildYards.luau` | builds all of it in Studio: `loadstring(game.ServerStorage.TLK_Tools.BuildYards.Source)()("all")`, or one piece |

## 3. The numbers that make it fair

- In the water means: the middle of your body is lower than 0.8 over the surface, for a quarter of a second.
- It notices after 0.6 s and comes at 44. From 30 studs that is 1.6 s, from 60 2.7, from 120 3.5. Out of the water one is in half a second.
- Whoever pushes against anything that can be stood on (up to 6.3 over the water) is up on it; the key held for 0.12 s, or Space. No trick, no button.
- On land: when it has had the only one there was, or stands five seconds before somebody it cannot come to (in a house), it goes back into its pool, and there is a new start.
- After a blow of its own (a float, a wave) it turns away for 2.6 s and takes nobody. After it has had somebody it is gone for 20 s.
- A float bears you 6 s; at 4.5 it is struck from below. It mends when nobody has stood on it for 5 s.
- An arrow or a barrel in the water draws it off, from 160 studs at most: it comes to the very place (it has the barrel under), stays there 5.5 s, and does not fall for it again for 15.
- Alone everything can be done. More hands turn the wheel faster (each further pair counts 0.6).

## 4. What the server says and the screens draw

A state is an attribute, a moment is an event.

- Workspace `LakeFrom`, `LakeTo`, `LakeAt`, `LakeFor`: everybody works the height of this moment out of the four.
- A float: `On`, `Worn`, `WornAt`, `Under`, `Struck`, and `Lost` (it goes down for good, and its lantern goes out on the bed). Its deck is moved on each screen, so what you stand on is where you see it.
- `Things`: `LitAt`, the moment from which the fleet's candles catch.
- `SluiceN`: `Turned` at `TurnedAt`, `TurnRate`. `ReadyPlankN`: `Laid`. `Boat`: `Goal`. The hunter: `Do`, `DoAt`, `Hunts`. A drowning dead: `Thrash`.
- `LakeEvent`: `splash`, `strike`, `wave`, `wash` (only to whom it washes away), `run`.

## 5. How it is tried without Studio

`tools/luau/checks/` builds the whole place in memory with the real builder and plays in it:

| Command | What it asks | How long |
|---|---|---|
| `node tools/luau/checks/yards.js` | every way at both heights: each leap, each plank, each mark; `--looks=<folder> "ex,ey,ez,x,y,z,name"` draws it | 60 s |
| `node tools/luau/checks/yards_play.js [scene …]` | the real trial with the real hunter: swim, float, wheel, lure, showing, feed, run, walker, slow, hidden, fed, again | 30 s |
| `node tools/luau/checks/yards_climb.js 12` (or `7`) | the whole water: does everybody get out, and how far is it | 50 s |
| `node tools/luau/checks/yards_screen.js [scene …]` | the real client: what each thing does on the screen when the server says so (with `fleet`) | 5 s |
| `node tools/luau/checks/drowned_look.js <state> <file.png>` | how it moves, as a strip | 10 s |

Specs: `Drowned`, `DrownedMotion`, `YardWays`, `Floats`, `Ledge`, `Dead`, `PromptSight`.

In a running Studio (`tools/play`, docs/Pipelines.md §9): `_G.area(2)`; `_G.dev(2,"yards","state")`, `"open",1|2`, `"wake"`, `"feed"`. `god` on = nobody is there for the hunter.

## 6. What was learnt

- **Water in a running game.** `Terrain:WriteVoxelChannels` with `LiquidOccupancy` alone takes any height within 0.02 and costs 3 to 8 ms for a whole yard; twenty writes, half a second apart, look like one sinking. It refuses the key `Size` that `ReadVoxelChannels` hands out.
- **Nobody gets out of the water by themselves** in Roblox, and whoever looks down dives. Both are ours: `SwimController`.
- **A box is not a tower.** `GetPartBoundsInBox` takes a round tower for its box, and nobody could climb out beside one. Ask with rays.
- **A body's breast has its middle elsewhere.** The bodies of one skin have the origin of the breast to one side; measure from the middle between the shoulders, or everything hangs to the left.
- **Never blend two poses joint by joint** when a hand has to arrive somewhere: it whips round. Blend where the hand is, and let the arm follow.
- **Swimmers pass under a deck** whose top is more than 1.5 over the water: what must stop them has a solid skirt.

What only a running Studio showed (31 December 2026):

- **A prompt inside a hollow thing is seen by nobody.** The barrels stood there with a "Push" that no player could ever have pressed: their own staves were "a wall" before the mark. No spec found it, the offline Studio does not know the inside of a mesh. Now what stands between is one question for the screen and the check (`Shared/PromptSight`), and `_G.prompts()` in a running game (`tools/play/PlaySetup`) names every "E" that nobody can see. Run it in every area.
- **The colour of the water.** Clear water beside a torch is brown mud, because the light falls on it as on earth. `WaterTransparency` 0.7 with the colour (3, 7, 9) keeps it black away from the fires and lets a pale body be seen going by under a quay.
- **A swimmer lies down.** While somebody swims their HumanoidRootPart lies on its face, so where the eyes are must be said in the world's directions (`ViewController.afloat`); and whoever pushes ahead stays as deep as they fell, until `Humanoid:Move` has a part that goes up.
- **A ray stops at the lake.** Without `IgnoreWater` whatever looks for the ground finds the surface: a boat hung in the air where the water had been.
- **The hill of water** over its back is what one sees from a raft far off. From a quay above it, it was a black plate: it goes away when it is looked at from steeper than nine degrees, and there one sees the body itself.
- **What happens far away is small.** The first showing was played 50 studs from the dam, and was a man the height of a thumbnail. Now it is 30, and he has a lantern.
- **White spray before the eyes** hides the one thing that matters at a catch: a splash of one's own is drawn a little farther off and without its mist.
- **Studio's Edit keeps every module it has once required.** A builder that reads a config must require a fresh clone of it, or it builds yesterday's numbers.

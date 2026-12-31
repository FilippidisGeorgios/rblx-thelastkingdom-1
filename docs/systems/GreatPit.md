# The Great Pit (area 5)

The smithy, its ram and its mine are gone. In their stead there is a hole as wide as the castle, and in the middle of it a giant who holds a lamp. **His light turns you to stone. Hide.**
Decided in [NewMap.md](../plans/NewMap.md) §7; the first plan with its reasons: [designs/great-pit.md](../plans/designs/great-pit.md) (its numbers are older than these). How a place with a hunter is made in general: [Hunters.md](Hunters.md).

## 1. What happens

1. The gate opens on the rim. In the middle stands the Overseer, his back to you, his head as high as your feet; in both hands a mast, on its end a lamp of crystal. At the edge: a page, and a cart of black powder on rails.
2. **The rule is shown.** One of the dead comes up the road to you. The giant turns, the light runs along the wall and over the dead man, and he stands there grey, in the middle of a step, for good. *"His light turns you to stone. Hide."* Until then nobody living can be stone.
3. **Push the cart.** Walk against its back and it rolls; let go and it stands. The light comes round every eight seconds: step to the wall side of the cart, let it go by, push on.
4. **The bridge** (a quarter of the way) stands upright on the other side. Its winch is down a dark tunnel, with some of the dead. It comes down with a crash, and he looks.
5. **From here on he cheats**: the light goes past you, stops with a clank of the chain, and comes back.
6. **The gallery**: ten steps in the dark under a roof of boards; his light comes through the cracks.
7. **The crane**: the rails lead into a dead end; the lever hangs at the end of the crane's arm, fifteen studs out over the drop, before his face.
8. **The rock** lies on the rails. Cut the rope: an ore bucket swings down and knocks it over the edge. It falls for a long time.
9. **The bottom**, among his stone men. Light the fuse. Eight seconds.
10. **The blast.** His light burns red and goes round in half the time. Into the tunnel, into the miners' cart, cut the rope: a weight falls, and the cart is torn out under his arm and round the whole pit. **Duck**, four times. A leap over the edge.
11. **Silence.** Straw, snow, a wooden knight on a stone, a picture. Far down something red goes on walking.

One who hides needs a little under four minutes offline (225 s), two of them three (185 s); a person will need about twice that. Somebody who never hides gets through as well, after five minutes, and has been stone twenty-four times.

## 2. The files

| File | What it holds |
|---|---|
| `configs/Pit.luau` | every number and word: the ground, the road, the cart, he, his light, stone, the dead, the stations, the ride, the sounds |
| `configs/Trials.luau` `[5]`, `configs/LightZones` `Pit`, `configs/Caught.overseer` | the row, the light and mist of the place, how the hook is seen |
| `Shared/World/Track` | the road as one line: `at(s)`, `near(point)`, `sAt(degrees)`, `roll(state, now)`; also the line of the ride |
| `Shared/World/Lamp` | **where he stands, where his lamp hangs, which way it looks, what it lights, at any moment**: one answer for the server and every screen |
| `Shared/World/PitMoves` | the same for everything else that moves: winch, bridge, lever, points, bucket, rock, weight, beam, wagon |
| `Domain/OverseerBrain` | what he does next (pure) |
| `Trial/Pit`, `Trial/Overseer`, `Trial/Stone` | the work from gate to gate; his body and his light; who is stone, for how long, who breaks them out |
| `Shared/Anim/OverseerMotion` | how he stands, strides, turns, reaches, kneels, strikes; both hands always on the mast, no foot slides |
| `Shared/World/PitSight` | what a screen knows of the pit: the facts, the cart, the wagon, him |
| `Shared/World/LampFx`, `PitFx`, `StoneSkin`, `StoneShell` | the light with its standing planes; dust, chips, sparks, the blast; a body in stone; the rock that grows over your own eyes |
| `Controllers/OverseerController`, `PitController`, `StoneController`, `RideController` | he; what moves, and whoever pushes; being stone; the ride |
| `Shared/Util/Held` | is somebody stone, on the hook or in the cart: then they neither strike nor roll |
| `tools/BuildPit.luau` | builds all of it in Studio: `loadstring(game.ServerStorage.TLK_Tools.BuildPit.Source)()("all")`, or one piece: shelf, earth, road, timber, stations, things, ride, body |

## 3. The ground

An ellipse of 230 by 180 round (0, -1105), its floor 42 under the yard. One road winds down it, 805 studs with its tail, 13.5 wide: rails, and between them and the wall six studs to walk in. Places on it are told by **degrees** (0 east,
90 north, going on after 360) and by **s**, the studs from its beginning; to the side **+ is the pit, - is the wall**.

| Where | Degrees | s | y |
|---|---|---|---|
| the cart stands | 148 | 13 | 2 |
| the showing | 198-212 | 92-112 | -3 |
| the bridge (its winch in the tunnel at 241) | 253-262.5 | 177-193; the cart waits at 170 | -6.5 |
| the gallery | 395-414 | 377-403 | -17 |
| the crane's arm; the points | 440; 447.5 | 441; 452, the cart waits at 446 | -20 |
| the miners' ladder up to the yard | 541 | 568 | -27 |
| the rock | 621 | 660; the cart waits at 650 | -33 |
| the bottom, the fallen tunnel | 720 | 766; the cart ends at 759 | -40 |

Shelter is never farther than thirty studs: the cart, screens of boards on the edge, pockets in the wall, three tunnels, and the dead he has turned to stone. In 270 of 541 places along the road the light never falls; of a hundred studs, 63 lie open to it.
Nobody climbs from one round to the next (`Slope` 48 in the pit); whoever slides down is alive, and has made a noise.

## 4. His light

A standing fan, 38 degrees wide, 118 studs far, from a lamp that hangs 14 studs before him and always 9 over the cart: he knows how deep you are.

| State | What he does | Time |
|---|---|---|
| Still | before the showing | |
| Round | turns: 8 s a round to the bridge, 7 to the crane, 6.2 after it. Once in three or four rounds he cheats | |
| Point | a noise: the lamp swings there and stays | 3.8 s |
| Fetch | somebody is stone: he comes, the lamp over the ledge | 4.6 to 7 s |
| Take | the hook lifts the stone out over the drop, before his face | 2.4 s |
| Search | the one he came for is gone: he looks along the ledge | 6 s |
| Back | to his heap | 3 s |
| Kneel, Ride, Gone | after the blast: at the mouth of the tunnel; the twenty seconds of the ride; he walks on | |

**Stone.** 0.42 s in the light (0.26 in the red one). The picture greys, rock grows in from its rim, the legs are heavy; in the dark it goes twice as fast as it came. As stone: **E, again and again**, twenty times: three to four seconds. A friend holds E for 2.5. Then
1.6 s in which the light does nothing. If he is there first he has you; you wake at the last station, for nothing. What he takes he keeps: a statue of whoever was taken stands at his feet from then on.
**The dead turn to stone too, and stay**: a shelter you can make yourself.

## 5. What the server says and the screens draw

The server moves neither the giant nor the lamp nor the cart. It writes a state and its time; everybody works out this moment from them, and the server judges by the same arithmetic.

- `Decorations.Area5.Pit`: `CartS CartU CartV CartTo CartT` (the cart), `Winch WinchAt WinchRate`, `BridgeAt LeverAt RopeAt LitAt BlastAt RideAt`, `Stretch`, `ShownAt` (from when his light counts for the living).
- The model `Overseer` in Workspace: the state of `Lamp.write`, `Hunts`.
- A character: `Stone` (since when), `Cracks`, `StoneSafe`, `Caught = "overseer"`, `Rides` (seat), `ScenePose = "ride"`. One of the dead: `Stone`, `Frozen`.
- `PitEvent`: `shatter`, `blast`, `blow` (only to whom it strikes). `RequestPit`: `push` (on, off), `press`.
- A mover has an attribute `Home`: where it stood when it was built. Whoever joins late finds the rock where it lies now, and a new run finds it on the rails.

## 6. How it is tried without Studio

| Command | What it asks | How long |
|---|---|---|
| `node tools/luau/checks/pit.js [road ride dark ways count]` | the place itself: the road, what the ride passes under, where the light never falls, who can climb what | 60 s |
| `node tools/luau/checks/pit_play.js [scene …]` | the real trial with somebody who plays it: showing, stone, friend, taken, stations, ride, alone, blind, two, again | 3 min in all |
| `node tools/luau/checks/pit_screen.js [scene …]` | the real client: him, moves, push, stone, others, taken, ride, blast | 45 s |
| `node tools/luau/checks/overseer_look.js <out.png> "Round 4; Fetch 6 @325; Take 2.4" [view=…]` | how he moves, as a strip, with the numbers of hands and feet | 10 s |

Specs: `Track`, `Lamp`, `Overseer`, `PitMoves`, and `Chapel` (every page of the Journal can be found somewhere).

In a running Studio (`tools/play`, docs/Pipelines.md §9): `_G.area(5)`; `_G.dev(5,"pit","state")`, `"open","bridge"|"crane"|"rock"|"fuse"|"blast"`, `"cart", s`, `"wake"` (his light in earnest at once), `"stone"`, `"board", player`, `"go"`.

## 7. What was learnt

- **One arithmetic for a light that kills.** If the server asked its own rays and the screen drew its own lamp, somebody would be stone in the dark. `Lamp.pose` is asked by both, with the same clock.
- **Terrain near an edge sinks.** Roblox puts the skin at the middle of the last filled voxel plus four times its occupancy; along the outer third of the road the ground was 1.5 studs too low until each voxel got the depth of the exact plane, not of the smoothed one.
- **He must be led by the lamp, not by his feet**: the mast is 54 long and he 30 high, so hands, breast and feet are found from where the lamp has to be.
- **Never blend two whole poses**: when the state changes, the lamp and the feet are carried over from where they were, and the body follows them.
- **An Attachment's place in the world**, read and written back at every picture, collects errors. Keep the place it has on its part, and turn it there.

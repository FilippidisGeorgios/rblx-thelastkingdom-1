# The Great Pit (area 5): the design, with its numbers

Written 31 December 2026, before anything of it was built. The developer's own idea (big order, 28 December): *royal mines with an overseer, a mutated giant with a huge crystal lamp; the light turns
all the time, and whatever it falls on turns to marble; you hide behind wagons, pillars and rocks while it passes; push a wagon of powder from one end to the other and blow up the fallen way out,
hiding each time the light comes round.* How a place with a hunter is made: [Hunters.md](../../systems/Hunters.md). Numbers live in `configs/Pit.luau`; where this page and the code disagree the code is right.

**The rule:** *His light turns you to stone. Hide.*

## 1. What happens, minute by minute
1. The gate opens on a hole as wide as the castle. In the middle of it, his head as high as your feet, stands a giant with his back to you, a lamp on a mast in his hands. On the edge: a cart of black powder on rails, and a page.
2. **First showing** (harms nobody): one of the dead comes up the road to you. The giant begins to turn. The light runs along the wall, over the dead man: he greys and stands, in the middle of a step, for good. *His light turns you to stone. Hide.*
3. **Push the cart.** You walk against it and it rolls; let go and it stands. The light comes round every eight seconds: step to the wall side of the cart, let it pass, push on.
4. **The bridge** (a fifth of the way): the road is broken off, a drawbridge stands upright on the other side. Its winch is down a black tunnel with two of the dead in it. The bridge falls with a crash, and the light swings to the noise.
5. **He begins to cheat.** The light goes past you, stops, and comes back. You hear the chain clank before it does.
6. **The gallery:** thirty steps under a roof of boards. He cannot see you here; his light comes through the cracks and runs over the walls in stripes. Two of the dead are in the dark with you.
7. **The crane** (half way): the rails lead into a dead end. The lever that moves them hangs at the end of a crane's arm, over the drop, before his face. Out and back between two rounds of the light.
8. **The rock** (five sixths): a boulder on the rails. Cut the rope, and an ore bucket swings down and knocks it over the edge. It falls for a long time. Now he comes and looks: six seconds with his lamp along the ledge.
9. **The bottom**, among his stone men. The cart stands at the fallen tunnel. Light the fuse. Eight seconds.
10. **The blast.** His light burns red and goes round in half the time. Into the tunnel, into the miners' cart. He kneels down and his face fills the mouth of the tunnel. Cut the rope: a weight falls, and the cart is torn out under his arm and
    round the whole pit, up the road you have come down, twenty seconds: he strikes at you twice, beams, the road falls away behind, a leap, cold air.
11. **Silence.** Snow. A wooden knight on a stone, and a picture. Far down, in the dust, something red goes on walking.

About six minutes without a death. Loud minute: 10. Quiet after it: 11.

## 2. The ground
- Middle (0, -1105). The rim is an ellipse of 230 (x) by 180 (z), its floor 42 deeper at y -40. Earth is solid to y -48. The walls' feet are at z -993.5 and -1220.5, the towers in the west and east reach x -153 and 146. The gate in is at (-153, -980),
  camp 4 behind it; the gate out at (153, -1230).
- **The road**: one spiral, 13.5 wide, from the north-west rim down to the east end of the floor: 579 degrees, **764 studs**, 3 to 9.6 % steep, level at the stations. Rails: their middle 5 studs from the inner edge, so that the cart has 6 studs of road on its wall side.
  Between two rounds the rock falls 26 studs at 71 degrees. Nobody climbs that (`MaxSlopeAngle` 48 in the pit); whoever slides down it is alive, on the round below, and has made a noise.
- Degrees are counted from the east over the north (0 E, 90 N, 180 W, 270 S), and go on after 360: the first round is 141 to 501, the second 501 to 720.

| Where | Degrees | Studs along the road | y | What |
|---|---|---|---|---|
| top yard | 141-160 | 0-36 | 2 | cart, page, the powder store (the old oil store) |
| the showing | 186-200 | 75-95 | -2 | one of the dead comes up the road |
| **A, the bridge** | 250-264 | 171-195 | -6.5 | gap of 16; its adit at 241 |
| he begins to cheat | from 270 | from 205 | -7 | |
| the gallery | 387-407 | 366-393 | -17 | boards on the pit's side, a roof |
| **B, the crane** | 434-446 | 431-449 | -20 | points and dead end; the arm at 440, 14 studs out; adit at 426 |
| ladder | 541 | 568 | -27 | up to the top yard, once B is done: the short way back |
| **C, the rock** | 618 | 655 | -33 | under the bridge of A; adit at 606 |
| bottom | 704-720 | 751-764 | -40 | straight on into the fallen tunnel (north), 36 deep |

- **Shelter at least every 30 studs**: the wall side of the cart; screens of boards on the inner edge (8 long, 6.6 high); pockets in the wall (7 wide, 8 deep, with a wing round the corner); the three adits; the stone dead.
- Nothing green, no ring of stones, no straight way in. Rock, earth, old timber, rusted iron, rope. The dark of the pit is a light zone of its own, `Pit`, with a mist from 40 to 260.

## 3. The Overseer
- One body of the shelf, `dead_gravedigger` (bald, broad, a leather apron to the shins), made 4.1 times as big: **30 studs**. Crystals have grown out of his back, his shoulder and the side of his skull. His eyes are two small pale lights.
- He stands on a heap in the middle (his feet at y -34, his eyes at -7: level with the road at the bridge). In both hands a mast of 50 studs; from its end, on a chain, an iron cage with a crystal as long as a child, and under it a hook.
- He never sees with his eyes. **He sees what his light sees.** If you see the crystal, it sees you.
- He cannot be hurt, killed or stopped.

## 4. The light
- A standing fan: 32 degrees wide, from 64 degrees down to 40 up, 118 studs far. The lamp hangs 14 studs before him and as high over the road as `cart + 9` (from y 3 down to -28): **he knows how deep you are**.
- Drawn: three `SpotLight`s one above the other (range 120, with shadows), nine standing `Beam`s, a hum like a wet finger on glass that swells as it comes. Tried in Studio on 31 December: it looks like a lighthouse, and a crate throws a black shadow.

| State | What he does | Time |
|---|---|---|
| Still | stands, back to the gate, before the showing | |
| Round | turns; 8 s a round to the bridge, 7 to the crane, 6.2 after it. From the bridge on, once in three or four rounds: 0.8 s stop with a clank of the chain, 70 degrees back, stop, on again | |
| Point | a noise (winch, bridge, points, a fall): the light swings there in 0.8 s and stays 3 s | 3.8 s |
| Fetch | somebody is stone: he stops, turns, walks (10 studs a second, strides of 9), the lamp comes over the ledge | 5 to 6.5 s |
| Take | the hook lifts the stone out over the drop, before his face | 2.4 s |
| Search | the one he came for is gone: the lamp goes along the ledge, 18 studs to either side, and looks behind the screens. Only pockets, adits and the far side of the cart are dark | 6 s |
| Back | to his heap | 3 s |
| Red | after the blast: 3.6 s a round, stone after 0.28 s | |

## 5. Stone
- In the light the picture greys from the edges and you slow; it goes back twice as fast in the dark. After **half a second** you are stone: no step, no blow, no sound but your heart.
- **Break free**: press E (tap, or X) again and again: 20 presses, about four seconds. Cracks run over the picture, one for each press. A friend holds E for 2.5 s. Then the light does nothing to you for 1.6 s: run.
- He comes in 5 to 6.5 s. If you are still stone he has you. Alone you wake at the last station, at once and for nothing.
- What he takes he keeps: a statue of whoever was taken stands from then on at his feet, looking up. Only of your own party, six at most.
- **The dead turn to stone too**, and stay: a shelter you have made yourself. They are in the dark places and come out for you, so you can lead them into the light.

## 6. The work
- **The cart** (5 wide, 6.6 high, 9.4 long: barrels under a cloth). It rolls while somebody walks against its back: 9.5 studs a second for one, 11 for two, 12.5 for more. No key. It stops at a chock where the road is not ready.
- **Bridge**: hold E at the winch, 5 s in all (more hands, faster); the light points at the mouth of the tunnel for as long as you turn. **Points**: hold E 2.2 s at the end of the arm. **Rope**: hold E 0.8 s, or a blow.
- **Fuse**: hold E 1.5 s, then 8 s. Whoever is within 15 studs is thrown down (never killed).
- **The miners' cart**: step in; when all the living are in, or 12 s after the first, E at the rope (or 20 s after the first by itself).

## 7. The ride (20 s)
Out of the tunnel under his arm, back up the road: 720 → 352 degrees (430 studs), then a timber ramp to the south-east rim (66 studs), 24 more to a heap of straw by the gate out. 14 studs a second at first, 34 at the most.

| Second | What |
|---|---|
| 0-1.4 | the rope is cut; stones fall; a jerk |
| 1.6 | out under his arm: **duck** |
| 5.5 | he has stood up and strikes from the left: the mast goes over your heads, **duck** |
| 9 | the ore bucket swings back: **duck** |
| 11-13 | through the gallery, boards burst |
| 14 | the arm of the crane: **duck** |
| 17 | the ramp; the road behind falls into the pit |
| 18.8 | a gap of 14 studs: a leap |
| 20 | straw, snow, silence |

Whoever does not duck gets a blow (12 of 100) and a shaken view, never a death. All who are alive ride: whoever did not reach the cart is in it when it leaves.

## 8. The dead: seven (eight for four, ten for eight)
One for the showing, two in the bridge's adit, two in the gallery, two at the rock. All `undead_shambler`, `undead_runner` for one of the gallery. Six to eight miners of stone stand about besides (never alive).

## 9. Words
| | |
|---|---|
| line at the top | Push the cart of powder down to the fallen tunnel → The bridge is up. The winch is in the tunnel → The lever hangs at the end of the crane → Cut the rope over the rock → Light the fuse → GET AWAY FROM IT! → Into the tunnel! → Get in the cart! |
| notes | His light turns you to stone. Hide. · Press E again and again! · (name) is stone. Break them free! · He has heard it. · He is coming. · Duck! |
| the page | *To whoever comes down:* The way out is under the fallen stones. / Bring the powder. Push it. / When his light comes, get behind something. — *the last miner* |
| board at the rim | HE SEES WHAT HIS LIGHT SEES |

## 10. Who knows what
The server never moves the cart, the lamp or the giant in the world: it writes a state and its server time as attributes, and `Shared/World/Lamp` and `Shared/World/Track` give every screen and the server the same answer. The cart and the stone dead are boxes in the server's reckoning of the light.

| File | What it holds |
|---|---|
| `configs/Pit.luau` | every number and word |
| `Shared/World/Track.luau` | the road: `at(s)`, `near(point)`, `roll(state, now)`; also the ride |
| `Shared/World/Lamp.luau` | where he stands, where the lamp hangs, which way it looks, what it lights, at a given time |
| `Domain/OverseerBrain.luau` | what he does next (pure) |
| `Trial/Pit.luau`, `Trial/Overseer.luau`, `Trial/Stone.luau` | the work; the body and its light; who is stone |
| `Shared/Anim/OverseerMotion.luau` | how he stands, turns, strides, reaches, kneels, strikes |
| `Controllers/PitController`, `OverseerController`, `StoneController` | cart and ride; the giant and his light; being stone |
| `tools/BuildPit.luau` | shelf, earth, road, stations, things, body |
| `scripts/Tests/Track, Lamp, Overseer.spec`, `tools/luau/checks/pit*.js` | the proof |

## 11. Never unfair
- Nobody can be stone before the showing is over. He stands with his back to the gate until somebody is at the cart.
- The light is seen and heard three seconds before it comes, and it never comes twice within 1.8 s. The look back is told by a sound half a second before.
- Nobody dies of a fall, of the blast or on the ride. Death is only his.
- Camp 4 and the last 40 studs before the gate out are farther than his light reaches.
- One player can do all of it.

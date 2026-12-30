# The Pest House (area 1): the plan

The first place every player sees. It must win them in the first forty seconds and teach the whole game in one gesture: *a hunter has a rule, and you can hold him with it.* Lengths in studs. The law of such places, and every
module that is there to be used: [Hunters.md](../../systems/Hunters.md). Where it stands in the whole: [NewMap.md](../NewMap.md) §5.

**The rule: "She fears fire. Do not let yours go out."**

## 1. What it feels like, minute by minute

| | What happens | What the player learns or feels |
|---|---|---|
| 0:00 | The arrival yard. An old man at a fire (he comes later, from the story). A torch stands lit in a ring beside the door of a long low house; a bundle of straw hangs on a pole over the door (that is how such houses were marked). E: *Take the torch* | light is a thing you carry |
| 0:20 | **The washing room.** Warm, a fire on the hearth, basins, folded linen, aprons on hooks. The page on a stand. One way on: a door in the west wall. When everybody is in (or 20 s after the first), the door behind falls shut | the last safe light |
| 0:35 | **The corridor**, 124 long and 10 wide, thirty candles on its walls. Fifteen seconds after they can move, the farthest candle goes out. Then the next, one every 0.45 s, towards them, each with a small breath of sound. Between the last lit candle and the dark she stands, veiled, still, tall as the door | dread: the dark has an edge and it walks |
| 0:50 | The dark stops at the edge of the torch. She stands there, 20 away. **The flame leans away from her.** They take a step: *she takes one back.* Another: another. Note: "She fears fire." She goes backwards before them to the end of the corridor and is gone round the corner, and the flame stands up straight | the gesture: I can push the dark |
| 1:10 | **The great ward.** Beds in rows behind curtains, somebody in some of them. Far at the north end an iron basket, cold: the first fever fire. Their torch is half burnt. They light it: warm light over half the ward, and in it the sleepers draw the blankets over themselves. It gives a new flame | fire is a place, not only a thing |
| 2:30 | **The linen room**: a maze of hanging sheets, wet and slow. Their own torch throws their shadow on the cloth beside them. One shadow is not theirs | terror by their own light |
| 4:00 | **The still room**: shelves of jars like walls, copper, a long table. The third fire stands at the far door, under a window | they feel they know how it goes |
| 4:45 | It is lit, and **the window bursts in**. Wind. Every torch out, the third fire out, dark. One candle burns 120 away, small as a star. She hums. **Run.** | the loud minute |
| 5:00 | The cold room, between covered biers, patches of moon through the holes in the roof (the moon does not hold her). They reach the candle, take its flame, put it in the last basket. It goes up like a shout; she is there, 9 behind them, and she shrieks and is burnt back into the dark | the climax |
| 5:15 | Quiet. Light over the whole room. Over the last door four small lamps, all lit. In the corner by the door a child's cot, and in it a **lamb of rag**, and beside it a framed picture. Touch it: "Papa..." | the first piece of the story |
| 5:30 | The last door opens to the gate and the camp | breath |

## 2. The numbers

**The torch** (in the LEFT hand, as the lantern is; the sword stays in the right; while it is held the shield hangs on the back, as with the lantern): full = 25 s. It burns 1 a second standing or walking, 3 a second running (faster than 17 a second: "the wind eats it"),
0 for the first 10 s after it was first taken. Light 18 wide and warm while more than a third is left, then it shrinks evenly to 9; in the last 5 s it gutters. Ring that holds her: **9**. Lit again (E, 0.6 s) at: the ring beside the front door, the hearth, a burning candle, a burning fever fire,
a friend's burning torch (E on the friend). A burnt-out stick stays in the hand, smoking. On Hard 20 s.

**A fever fire**: an iron basket on a stand with juniper and rosemary in it. E 1.4 s with a burning torch. Burns for good (but the third, once). Light 34 wide, ring that holds her **22**. They light four lamps over the last door, one each.

**The Nurse.** Stands 8.4 high, thin, a grey dress to the floor, apron, veil over head and face; no feet, no steps: she glides, the hem stands still. She is never in a ring of light and never goes through one; when a ring comes over her she goes back at up to 14, by the way that leads into the dark; where there is none she shrieks and is not there any more, for 10 s.

| State | When | Speed |
|---|---|---|
| `Far` | nobody has been in the dark: she goes from dark room to dark room, not nearer than 34, candles going out before her | 7 |
| `Edge` | a torch is lit near her: she stands at the edge of its ring, 11 to 20 off, before or beside them, sometimes behind, for 3 to 7 s, then goes away for 8 to 16 s | 9, back at up to 14 |
| `Come` | somebody has been in the dark (no ring over them) for 4 s | 9, growing in 2 s to 17, on Hard 18.7 |
| `Take` | flat distance 2.6 and no ring over them: `Catch.take(..., "nurse")` | |
| `Gone` | 12 s after a catch, 10 s after she was burnt back, 8 s after a fever fire was lit | not there |

She takes nobody before the gesture in the corridor has been made (she only comes near, and the candle by the door is lit for whoever has lost everything). She hums, very low: louder with her nearness. The heart: attribute `Hunts = 55`.

**The flame is the compass**: every flame within 60 of her (held, basket, candle) leans AWAY from her: 0 degrees at 60, 55 degrees at 12, trembling under 20. Drawn by each screen for itself. This is the best idea of the place: it must be plainly visible in the first person, and it is never explained in words.

**Candles**: 30 in the corridor, about 24 in the other rooms, never lights of their own (a small glowing flame each and `TLK_Glint`; in the corridor five soft lights shared among them). One within 10 of her goes out and stays out until somebody holds a torch to it (E 0.4 s). A burning candle holds nobody off.

**The sleepers** (7, the common dead, the count is a law): in beds of the ward (3), under sheets in the linen room (1), behind the shelves (1), on biers (2). One rises when a living person is within 14 and it has been dark round it for 2 s. In the light they stop, put their arms before their faces and stand so (they do not strike); in the dark they come. They can be
killed as ever.

**Friends.** Every ring counts for everybody inside it. Nobody waits for anybody: one can do all of it.

**Death.** Alone they wake free at the last camp (here: the yard before the door, at its fire) with a new torch. What is lit stays lit.

**One who only stands** by a fever fire is safe. That is allowed: their own hands must carry the next flame.

## 3. The ground

Area 1 is x -171 to 171, z 20 to -230, ground y 2. Its gate out is the arch at (153, -230), 46 wide; the cross wall's inner face is at about z -223. **Stays:** the whole yard south of z -84 with the arrival pad (x -35 to 35, z -82 to -10) and all that stands there.
**Goes** to `ServerStorage.Assets.Retired.Area1` (never destroyed): Barricade, Ruin, Woodshed, LastStand, WatchPlatform, Barracks, BurntStore, Camp, SergeantsHouse, MusterYard, and whatever small thing, wall torch, lantern post or grass lies north of z -84.

```
z -88   +----------------------- 194 --------------------+   (the recess: open yard, x 26 to 168, z -84 to -110)
        | closets (shut) | closets |  WASHING ROOM  [DOOR at 0,-88]
z -98   |----------------+---------|  x -26..26           |
        |  CORRIDOR 124 x 10, z -98..-108   <- door -26   |
z -110  +--[door -159]---+---------+----------------------+---------------------------+  z -112
        | GREAT WARD     | LINEN ROOM      | STILL ROOM    |[window] COLD ROOM         |
        | x -168..-74    | x -72..2        | x 4..62       | x 64..168                 |
        | in  (-159,-112)| in  (-74,-122)  | in  (2,-208)  | in  (62,-122)             |
        | F1  (-121,-206)| F2  (-35,-166)  | F3  (52,-128) | candle and F4 (150,-203)  |
        | out (-74,-122) | out (2,-208)    | out (62,-122) | LAST DOOR (153,-220)      |
z -220  +----------------+-----------------+---------------+---------------------------+
```

- Doors 6 wide and 8 high, without leaves (only the front door and the last door have them). Rooms 11 to 12 high under heavy beams; the ward and the cold room open to the roof, 17 at the ridge, with two or three holes in the cold room's.
- So the way goes: west along the corridor, north through the ward to its far end and BACK to its south-east corner, across the sheets to the north-east, down through the shelves to the south-east, then the long diagonal of the cold room: 120 from the third fire to the fourth.
- From outside: a long low plaster house with a steep thatch or shingle roof, windows boarded, moss-free, two storeys nowhere. Its height stays under the curtain wall (62) and it shuts the yard from wall to wall, so that there is nothing else to do than to go in.
- Built like the houses of the castle (`tools/BuildWards.luau`: `frameWall`, `boards`, `roof`, `beam`, `prop`, its `MAT`). Beds: `Props.Bed`, `TombKit.Cot`; curtains, sheets and veils: `TombKit.Shroud_Linen` where it fits, else thin parts of `TLK_OldLinen` with a slight fold; jars, shelves, table, biers, chest, book, candle, torch: `TombKit`.
- Nothing green, no cross, no sign of any religion, no blood, nobody hanging, no body with wounds. Straw, linen, ash, iron, wood, steam.
- Under 2600 parts. Lights: the hearth, four baskets, five shared lights of the corridor, the held torches: no others.
- It is dark as the Catacombs are: a zone `TLK_LightZone` with a profile of its own (`PestHouse`: nothing of sky or ambient, fog 8 to 34 black), the held torch the only light that a body carries.

## 4. Words (all of them)

- Line: *Take the torch* · *Light the fever fires (0 of 4)* · at the end *Go on. The gate is open.*
- Page, title "Before you go in", sign "the last nurse": `- She fears fire.` `- A torch burns down. Light the four fever fires.` `- Do not run with a flame.`
- Notes: "She fears fire." (when she first goes back) · "The wind has taken every flame." · "Mine is out!" is for the friends to shout, not for the screen.
- Prompts: Take / Torch · Light / Fever fire · Take fire / Hearth, Candle, Fever fire · Take fire / the friend's name · Pick up / Lamb.

## 5. The files

New: `configs/PestHouse.luau` (every number and word above, `contains(p)`, `isDark(p)`, the plan of the rooms) · `Shared/World/PestPlan.luau` if the plan needs code (walkable cells, ways round rings; pure, both sides) · `Domain/NurseBrain.luau` (pure) · `Trial/Nurse.luau` (her body) · `Trial/PestHouse.luau` (the task `pesthouse`) ·
`World/TorchService.luau` or `Trial/Torch` grown (the held torch: how much is left, who gives whom fire; attributes `TorchLeft`, `TorchLit` on the character) · `Controllers/FlameController.luau` (leaning flames, guttering, candles, the wind; the held torch in one's own view) ·
`tools/BuildPestHouse.luau` · `scripts/Tests/PestHouse.spec.luau`, `Nurse.spec.luau` · `tools/luau/checks/pesthouse.js` · an entry `pest` in `tools/luau/theatre.js`' `AREAS` · `docs/systems/PestHouse.md`.

Shared files (rows and lines to add) are listed in Hunters.md §2.1, §3.8 and §5.4; also `World/BarricadeService` must not start when area 1 has a row, and the arrival scene (`World/IntroService`) must not miss anything that was taken away.

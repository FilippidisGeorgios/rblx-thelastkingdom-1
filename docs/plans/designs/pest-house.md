# The Pest House (area 1): the plan

The first place every player sees. It must win them in the first forty seconds and teach the whole game in one gesture: *a hunter has a rule, and you can hold him with it.* Lengths in studs. The law of such places, and every
module that is there to be used: [Hunters.md](../../systems/Hunters.md). Where it stands in the whole: [NewMap.md](../NewMap.md) §5.

**Built (31 December 2026).** What it became, file by file: [PestHouse.md](../../systems/PestHouse.md). The numbers below are the ones that are in the game (`configs/PestHouse.luau`); what playing it offline changed, and why, stands in §6.

**The rule: "She fears fire. Do not let yours go out."**

## 1. What it feels like, minute by minute

| | What happens | What the player learns or feels |
|---|---|---|
| 0:00 | The arrival yard. An old man at a fire (he comes later, from the story). A torch stands lit in a ring beside the door of a long low house; a bundle of straw hangs on a pole over the door (that is how such houses were marked). E: *Take the torch* | light is a thing you carry |
| 0:20 | **The washing room.** Warm, a fire on the hearth, basins, folded linen, aprons on hooks. The page on a stand. One way on: a door in the west wall. When nobody stands in the front door any more it falls shut; it opens again for whoever comes with a torch | the last safe light |
| 0:35 | **The corridor**, 122 long and 10 wide, thirty candles on its walls. When a torch is 5 studs inside, a breath later (1.6 s) the farthest pair goes out, alone for 1.1 s. Then the next, one every 0.45 s, towards them, each with a small breath of sound. Between the last lit candle and the dark she stands, veiled, still, tall as the door | dread: the dark has an edge and it walks |
| 0:50 | The dark stops at the edge of the torch's ring. She stands there, 20 away. **The flame leans away from her.** They take a step: *she takes one back.* Another: another. Note: "She fears fire." She goes backwards before them to the end of the corridor and is gone round the corner, and the flame stands up straight | the gesture: I can push the dark |
| 1:10 | **The great ward.** Beds in rows behind curtains, somebody in some of them. Far at the north end an iron basket, cold: the first fever fire. Their torch begins to burn down only now. They light it: warm light over half the ward, and in it those who lie awake draw the blankets over their heads. It gives a new flame | fire is a place, not only a thing |
| 2:30 | **The linen room**: a maze of hanging sheets, wet and slow. Their own torch throws their shadow on the cloth beside them. One shadow is not theirs | terror by their own light |
| 4:00 | **The still room**: shelves of jars like walls, copper, a long table. The third fire stands at the far door, under a window. That door is shut | they feel they know how it goes |
| 4:45 | It is lit, and 1.5 s later **the window bursts in**. Wind. Every torch out, the third fire out, dark, and the shut door flies open. One candle burns 130 away, small as a star. She hums. **Run.** | the loud minute |
| 5:00 | The cold room, between covered biers, patches of moon through the holes in the roof (the moon does not hold her). They reach the candle, take its flame, put it in the last basket. It goes up like a shout; she is there, 9 to 15 behind them, and she shrieks and is burnt back into the dark | the climax |
| 5:15 | Quiet. Light over the whole room. Over the last door four small lamps, all lit. In the corner by the door a child's cot, and in it a **lamb of rag**, and beside it a framed picture. Touch it: "Papa..." | the first piece of the story |
| 5:30 | The last door opens to the gate and the camp | breath |

## 2. The numbers

**The torch** (in the LEFT hand, as the lantern is; the sword stays in the right; while it is held the shield hangs on the back, as with the lantern): full = 25 s. It burns 1 a second standing or walking, 3 a second running (faster than 17 a second: "the wind eats it"),
0 until she has stepped back in the corridor, and always 0 in the yard and the washing room. Light 18 wide and warm while more than a third is left, then it shrinks evenly to 9; in the last 5 s it gutters: a dip every 1.4 s of real time, the last one is the end. Ring that holds her: **9**. Lit again (E, 0.6 s) at: the ring beside the front door, the hearth, a burning candle, a burning fever fire,
a friend's burning torch (E on the friend; it gives only as much as it has itself), the tub of torches by the hearth. A burnt-out stick stays in the hand, smoking. On Hard 20 s.

**A fever fire**: an iron basket on a stand with juniper and rosemary in it. E 1.4 s with a burning torch. Burns for good (the wind takes the third one's flame, but it counts, and it can be lit again). Light 34 wide, ring that holds her **22**. They light four lamps over the last door, one each.

**The Nurse.** Stands 8.4 high, thin, a grey dress to the floor, apron, veil over head and face; no feet, no steps: she glides, the hem stands still. She is never in a ring of light and never goes through one; when a ring comes over her she goes back at up to 14, by the way that leads into the dark; where there is none she shrieks and is not there any more, for 10 s.

| State | When | Speed |
|---|---|---|
| `Far` | nobody has been in the dark: she goes from dark room to dark room, not nearer than 34, candles going out before her | 7 |
| `Edge` | a torch is lit near her: she stands at the edge of its ring, 11 to 20 off, before or beside them, sometimes behind, for 3 to 7 s, then goes away for 8 to 16 s | 9, back at up to 14 |
| `Skip` | he is farther than 46 from her then, and nobody has her before his eyes | not there for 0.7 s, then 24 to 54 from him, behind something, never more than 90 to go |
| `Come` | somebody has been in the dark (no ring over them) for 4 s | 9, growing in 2 s to 17, on Hard 18.7 |
| `Run` | after the wind: 1.6 s she does not move, some 36 behind; then she keeps the pace of the way that is left, 9 behind at the star | up to 17, up to 30 while she is farther behind than she wants |
| `Take` | flat distance 2.6 and no ring over them: `Catch.take(..., "nurse")` | |
| `Gone` | 12 s after a catch, 10 s after any flame was lit over her, 8 s after a fever fire was lit | not there |

She takes nobody before the gesture in the corridor has been made (she only comes near, and the candle by the door is lit for whoever has lost everything). She hums, very low: louder with her nearness. The heart: attribute `Hunts = 55`.

**The flame is the compass**: every flame within 60 of her (held, basket, candle) leans AWAY from her: 0 degrees at 60, 55 degrees at 12, trembling under 20. Drawn by each screen for itself. This is the best idea of the place: it must be plainly visible in the first person, and it is never explained in words.

**Candles**: 30 in the corridor, about 24 in the other rooms, never lights of their own (a small glowing flame each and `TLK_Glint`; in the corridor five soft lights shared among them). One within 10 of her goes out and stays out until somebody holds a torch to it (E 0.4 s). A burning candle holds nobody off.

**The sleepers** (7, for eight players 10, the common dead, the count is a law): in beds of the ward (3), under sheets in the linen room (1), behind the shelves (1), on biers (2). One rises when a living person is within 14 and it has been dark round it for 2 s. In the light they stop, put their arms before their faces and stand so (they do not strike); in the dark they come. They can be
killed as ever.

**Friends.** Every ring counts for everybody inside it. Nobody waits for anybody: one can do all of it.

**Death.** Alone they wake free and at once: by the last fever fire that burns, or in the yard before the door, at its fire. A torch is in reach at both. What is lit stays lit. With friends as everywhere.

**One who only stands** by a fever fire is safe. That is allowed: their own hands must carry the next flame.

## 3. The ground

Area 1 is x -171 to 171, z 20 to -230, ground y 2. Its gate out is the arch at (153, -230), 46 wide; the cross wall's inner face is at about z -223. **Stays:** the whole yard south of z -84 with the arrival pad (x -35 to 35, z -82 to -10) and all that stands there.
**Goes** to `ServerStorage.Assets.Retired.Area1` (never destroyed): Barricade, Ruin, Woodshed, LastStand, WatchPlatform, Barracks, BurntStore, Camp, SergeantsHouse, MusterYard, and whatever small thing, wall torch, lantern post or grass lies north of z -84.

```
z -88   +----------------------- 176 --------------------+   (the recess: open yard, x 34 to 168, z -84 to -110)
        | closets (shut) | closets |  WASHING ROOM  [DOOR at 0,-88]
z -98   |----------------+---------|  x -18..34           |
        |  CORRIDOR 122 x 10, z -98..-108   <- door -18.8 |
z -110  +--[door -137]---+---------+----------------------+---------------------------+  z -110
        | GREAT WARD     | LINEN ROOM      | STILL ROOM    |[window] COLD ROOM         |
        | x -158..-75    | x -73..2        | x 4..62       | x 64..158                 |
        | in  (-137,-109)| in  (-74,-122)  | in  (3,-206)  | in  (63,-131), shut       |
        | F1  (-121,-206)| F2  (-35,-168)  | F3  (51,-117) | star (145.5,-199.5)       |
        | out (-74,-122) | out (3,-206)    | out (63,-131) | F4 (151,-203.5) in a nook |
z -220  +----------------+-----------------+---------------+--- LAST DOOR (153,-220) --+
```

- Doors 6 wide and 8 high, without leaves (only the front door and the last door have them). Rooms 11 to 12 high under heavy beams; the ward and the cold room open to the roof, 17 at the ridge, with two or three holes in the cold room's.
- So the way goes: west along the corridor, north through the ward to its far end and BACK to its south-east corner, across the sheets to the north-east, down through the shelves to the south-east, then the long diagonal of the cold room: 130 from the third fire to the candle.
- From outside: a long low plaster house with a steep thatch or shingle roof, windows boarded, moss-free, two storeys nowhere. Its height stays under the curtain wall (62) and it shuts the yard from wall to wall, so that there is nothing else to do than to go in.
- Built like the houses of the castle (`tools/BuildWards.luau`: `frameWall`, `boards`, `roof`, `beam`, `prop`, its `MAT`). Beds: `Props.Bed`, `TombKit.Cot`; curtains, sheets and veils: `TombKit.Shroud_Linen` where it fits, else thin parts of `TLK_OldLinen` with a slight fold; jars, shelves, table, biers, chest, book, candle, torch: `TombKit`.
- Nothing green, no cross, no sign of any religion, no blood, nobody hanging, no body with wounds. Straw, linen, ash, iron, wood, steam.
- Under 2600 parts (it has 2137). Lights (11): the hearth, the torch in its ring beside the front door, four baskets, five shared lights of the corridor; and the held torches. No others.
- It is dark as the Catacombs are: a zone `TLK_LightZone` with a profile of its own (`PestHouse`: nothing of sky or ambient, fog 8 to 34 black), the held torch the only light that a body carries. Two rooms have an air of their own: the corridor (`PestCorridor`, fog 60 to 170: one must see its end) and the cold room (`PestMoon`, a dark blue haze, fog 5 to 74).

## 4. Words (all of them)

- Line: *Take the torch* · *Light the fever fires (0 of 4)* · after the wind *Run to the last candle* · at the end *Go on. The gate is open.*
- Page, title "Before you go in", sign "the last nurse": `- She fears fire.` `- A torch burns down. Light the four fever fires.` `- Do not run with a flame.`
- Notes: "She fears fire." (when she first goes back) · "One candle still burns." (the wind) · "Your torch is out. Take fire from a candle." (at a cold basket, without a flame) · "The torch needs that hand." (a bow in it) · "Papa..." (the lamb).
- Prompts: Take / Torch · Light / Fever fire · Take fire / Hearth, Candle, Fever fire · Take fire / the friend's name · Pick up / Lamb.

## 5. The files

New: `configs/PestHouse.luau` (every number and word above, `contains(p)`, `isDark(p)`, the plan of the rooms) · `Shared/World/PestPlan.luau` if the plan needs code (walkable cells, ways round rings; pure, both sides) · `Domain/NurseBrain.luau` (pure) · `Trial/Nurse.luau` (her body) · `Trial/PestHouse.luau` (the task `pesthouse`) ·
`World/TorchService.luau` or `Trial/Torch` grown (the held torch: how much is left, who gives whom fire; attributes `TorchLeft`, `TorchLit` on the character) · `Controllers/FlameController.luau` (leaning flames, guttering, candles, the wind; the held torch in one's own view) ·
`tools/BuildPestHouse.luau` · `scripts/Tests/PestHouse.spec.luau`, `Nurse.spec.luau` · `tools/luau/checks/pesthouse.js` · an entry `pest` in `tools/luau/theatre.js`' `AREAS` · `docs/systems/PestHouse.md`.

Shared files (rows and lines to add) are listed in Hunters.md §2.1, §3.8 and §5.4; also `World/BarricadeService` must not start when area 1 has a row, and the arrival scene (`World/IntroService`) must not miss anything that was taken away.

## 6. What playing it changed

Four kinds of players and two friends went through it offline, from door to door ([PestHouse.md](../../systems/PestHouse.md) §5). Where a number had to give way:

| Decided first | Now | Why |
|---|---|---|
| the torch burns nothing for its first 10 s | it burns nothing until she has stepped back, nor ever in the yard and the washing room | whoever read the page came to her with half a flame, whoever stood still before her in fear lost it; the most important ten seconds must not be a race |
| the front door shuts after 20 s, or when all are in | it shuts when nobody stands in it, and opens for whoever comes with a torch | a friend who came late stood outside |
| she stands 11 to 20 off, wherever | in the corridor 20; if you only stand, one step nearer after 7 s, never nearer than 12.5; if you go back she follows at 3.4 | she must be seen whole, from the hem to the top of the door, at the edge of the light |
| the corridor in the house's own dark (fog 34) | its own profile, fog 60 to 170 | one could not see the candle at its far end go out |
| the cold room black, with patches of moon | a dark blue haze (`PestMoon`) | in pure black nobody saw that they were running, or from what |
| the third fire burns "once" | it counts for good; the wind takes only its flame | "3 of 4" and then "2 of 4" punished the right deed |
| the door from the still room to the cold room stands open | shut until the wind throws it open | one walked past the third fire, and the star was no surprise |
| the wind: she is 9 behind | about 36 at first, 1.6 s of grace, then she keeps the pace of the way that is left: 9 to 15 behind at the star | at a fixed speed she either had everybody or nobody |
| in the dark she comes from where she is | farther than 46 of way and unseen, she is not there for a breath and then 24 to 54 off | in so large a house four seconds of dark had no meaning |
| she goes from one dark place to the next, however far | to one from which it is no longer way to you than 90; what is farther she does not walk unseen: she is there a breath later and stands 3.5 s | near over a wall may be 200 studs to go, and one never met her |
| of the fires only: she goes through no light | so every burning fire makes another side of the house; when nobody is left on hers she goes over unseen | she stood behind the first fire for ten minutes while somebody who had lost his way walked about alone |
| she takes whoever she comes for | whoever touches her without fire, whatever she is doing | one ran through her in the second his flame was out |
| a friend's torch lights one like a candle does | it gives only as much as it has | two friends lit each other for ever and needed no fire |
| dips of the flame in the last 5 s of its own time | by real time, one in 1.4 s | who ran saw three flashes in half a second (more than [Fear.md](../../systems/Fear.md) allows) |
| who dies wakes in the yard | by the last fever fire that burns, else in the yard; after the wind by the third, which takes again by itself when nobody is left standing | the way back was longer than the way that was left; whoever did not know the way died on it up to seven times in a Hard run |
| a lamb of rag in the cot, a framed picture | the lamb is tucked in, one ear singed, NELL in chalk on the bed board; the rule in the same hand beside the front door, on boards, where everybody takes his torch; the picture is `song`; over the foot of the cot a small nailed-up window, the one his father stood under | the story was locked the same day ([Story.md](../../Story.md) §4); and the lamb had hung in the air over its blanket |
| one check `pesthouse.js`, an entry `pest` of the theatre | `pesthouse_house`, `_play`, `_screen`, `_film` (and what they share: `_stage`, `_eyes`, `_tape`, `_people`) | the house, the server, the screen and the picture ask different things; the film plays what the server really did, which the theatre cannot |

**Measured (31 December 2026):** one who reads and walks 4:53 to 5:05, no deaths, 16 to 18 s of flame left at the first fire, 12 to 18 at the second, 13 to 21 at the third, 11 s in the dark after the wind; in the hardest run 5:10 to 5:28, no deaths. One who runs 3:52 to 3:58 (0 to 1 deaths); who never reads 4:45 to 5:22 (0 to 1); who loses his way 6:06 to 10:42 (1 to 2); who stands about 9:33 (none); two friends 4:48 (none). They see her 10 to 27 times.

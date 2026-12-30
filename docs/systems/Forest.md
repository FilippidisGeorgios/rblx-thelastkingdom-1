# The King's Wood: area 6, a forest in the dark, a Huntsman who moves only when nobody looks

First built 2026-11-03. **Changed on 2026-12-27 (0.65.0):** the developer found that the Huntsman simply saw you and came to kill you ("there is nothing
interesting in it"), asked for a device of his own, for green trees and for less to walk. The older rules (he saw the lantern's light, the lantern could be
covered, pitch had to be found, four fires) are in git before `0f496c6`.

**Words.** *Inner wood* = the part inside the castle walls. *The Hollow* = the old moat beyond the broken west wall, dried to mud. *Watch-fire* = an iron fire
basket on a stone foot. *The Huntsman* = the figure of the wood.

## 1. Which area, and why

Area 6, in the place of the Great Hall (its models are kept in `ServerStorage.Assets.Retired.Area6`, its trial in `configs/RetiredTrials`). Fear and action take
turns: 4 the Catacombs (**he hears**: be still), 5 the ram, 6 the wood (**he must not be left unseen**: keep looking), 7 home, 8 the breach.

## 2. How big

The inner wood (342 by 215 studs) and the Hollow. A high bank of earth closes the Hollow on its far side and stands all round: the wood beyond is only
looked at. It was two and a half areas before, and half of it was walking.

## 3. The dark

A light zone (`configs/LightZones` `Forest`) puts out the flat light and brings a cold blue-grey MIST (`Fog`, from 6 to 70 studs), the same for every player whatever picture quality they chose. The
lantern is the light; a lit watch-fire is the only other.

**Why mist and not only dark** (30 December 2026, seen in Studio): until then the wood had the haze of an `Atmosphere`. That is lit by the sky: pale toward the moon, nothing on the other side. The
Huntsman stood twelve studs away and was black before black: two dots for eyes, and nobody fears (or can hold with their look) what they cannot see. `Lighting.Fog*` is alike all round: near trunks are
black, far ones grey, and he is a man with antlers at thirty studs. It needs the `Atmosphere` taken out, which `LightZoneController` does for as long as one is in the wood.

## 4. The Huntsman

The King's Master of the Hunt: tall, thin, hood and short cape over a wool coat, a stag's skull with antlers set into the hood, long empty hands, two pale eyes that are seen
from far (`dead_huntsman`).

- **His eyes are two points of light, seen exactly as far as a look holds him** (42 studs, `Forest.Huntsman.Glow`): who sees them has him. (A lantern reaches 9.4 studs since 2026-12-30, so
  without them he stood held and nobody knew it.)
- **He moves only while nobody looks at him.** One pair of eyes holds him: within 42 studs, as wide as the widest picture shows any of him (62 degrees and his own width:
  `Shared/World/Sight`), along a clear line. A glance away of 0.45 seconds is forgiven.
- **Nobody ever sees him move, not by a hair.** On every player's own screen he is a statue (`HuntsmanController`): while he is out of sight the statue is put where the server has him, and
  while he is seen nothing of it changes. **Each time he stands otherwise** (`Forest.Huntsman.Stills`, `Shared/Anim/Stills`): the nearer, the worse; far off upright, then his head laid to one side, then
  crouched at the edge of the light, then bent right before a face; sometimes only half of him behind a trunk; and now and then, after he was near, he is gone when you look again.
- **Found nearer than he was last seen**, he is heard: far off only a silence, close by a cry and a blow (`Forest.Huntsman.Sting`).
- To light a fire you must turn your back to the wood for 3 seconds. That is the whole tension of the place, and each of the three has its own way: at the first he comes up right behind you
  and his horn is blown there; at the second there is a silence, and eyes round the fire; at the third his steps run up, and nobody is there.
- **The first meeting** is where the rule is learnt. Whoever reads the board first has him behind them when they put the page down; his shadow lies on the board (`Frights/ShadowOnBoard`). He waits to be
  looked at, takes nobody for twelve seconds, and is gone. If nobody reads it a branch breaks behind them, and he stands on the way they came.
- **The last road.** Three fires burn and the gate is open, a hundred and twenty studs away: he comes after them all the way. "Run." Who moves is not taken; who stands still is.
  Eyes on both sides of the road show the way, and go out where he comes (`Frights/LastRoad`). At the edge of the wood he stops, and looks after them.
- **Nobody stares for ever:** after 7 seconds the lantern goes out for a breath and he stands nearer (never nearer than 9).
- He comes at 8.5 studs a second, and faster with every fire that burns (10, 11.5, 13). A walking body does 16: you can always walk away.
- **He never comes into a fire's light** (16 studs).
- **His touch from behind is the end at once** (3.1 studs). Then he goes far away for 24 seconds.
- **Nothing hurts him and he never dies**, by the test bow either.
- The first time somebody has him before their eyes the game says it: "He only moves when you look away."

With friends it changes: one watches him while the other lights.

## 5. What there is to do

1. Read the board at the way in (three lines), or do not. (Its words look toward the gate: `tools/MendWood.luau`. Before 2026-12-30 it was read from behind.)
2. **Light the three watch-fires**: the old orchard, the charcoal burners' clearing, the Hollow. A candle burns at the foot of each, so it is found between the trees. No
   pitch, no errands.
3. Each fire wakes two dead in the leaves, sounds the horn, and makes him quicker.
4. The third fire raises the gate.

**Deed (not needed):** two short pages.

## 6. The places

| Place | Where | What |
|---|---|---|
| The gamekeepers' board | inner wood, by the way in | the rule in three lines |
| The old orchard | inner wood, north | dead apple trees, a shed, **watch-fire 1** |
| The charcoal burners' clearing | inner wood, south-east | earth mounds, a hut, **watch-fire 2** |
| The breach | the west wall | the wall broken by roots, a giant oak in the gap |
| The Hollow | the old moat | mud, reeds, a sunk cart, a fallen tree across, **watch-fire 3** |

## 7. The look

- **Trees** (since 2026-11-05) are store-made mesh models, not blocks: silver firs for the dense dark, oaks for the broadleaves
  (and the five ancient ones), leafless trees with thin twigs, and the hills' own plain bare trees, which the developer likes
  (`tools/ForestDress.luau`, kit in `ServerStorage.Assets.ForestKit`). Every tree has an unseen round trunk that collides and stops
  sight; the crown neither collides nor stops sight. No crown grows into the castle's stone or a hut.
- **The ground** is terrain: leaf litter, mud and worn paths (generated MaterialVariants), never the grass of the yards.
- **Undergrowth**: mesh ferns (where the blade-built ferns and the bramble balls were), fallen logs and stumps in plain dark wood,
  mushrooms. **No moss or lichen pieces on anything** (the developer, 2026-11-05).
- **The edge** is a high bank of earth with trees on it, not an unseen wall.

- **The trees are green** (2026-12-27): firs and oaks in dark plain greens; the pale ones were snow-white by lantern light.
- **Paths** are worn earth, a little lower than the ground round them, so a lantern shows where they run.
- **Nothing stuck anywhere without a reason** (the developer's rule): every hut, stone, cart and fire is there for the story or the
  errand.

## 8. What was learned building it (2026-11-03)

- `generate_mesh` makes toy-like trees; `generate_material` makes real ones. Grow the shape, generate the skin.
- Roblox wraps a material round a cylinder: bark on a cylinder trunk has rings, not furrows. Trunks are two or three blocks
  turned round the axis (eight or twelve sides); limbs and roots stay cylinders.
- Generated materials come at Roblox's own scale: set `StudsPerTile` (bark 5-6, moss 4, leaves 3.5, needles 2.5, the floor 4.5).
- Terrain overrides are global per base material: the wood uses Salt, Pebble and Asphalt, which nothing else in the place uses.
- A test that teleports a body far must stream the ground first (`RequestStreamAroundAsync`), or the body falls through it,
  drops under -500, loses its root and the run counts as wiped.
- A prompt is only pressed when it is shown, and it is only shown when it is on screen: in tests, hold the camera on it.

**Learned 2026-11-05 (the second look).**
- Trees built of blocks fail twice: two textured blocks round one trunk show the bark twice where they overlap, and a branch of
  blocks is never thin. Free PBR mesh trees from the store (strip their scripts, tint `SurfaceAppearance.Color` darker, make the
  leaves untouchable and shadowless, add an unseen trunk) look like a wood and cost a fraction: the wood went from 37,765
  parts to 5,317.
- Store models can carry hidden UI scripts (two "dead tree" models did): keep only the MeshPart.
- A MeshPart's `TextureID` ignores `Color`; to darken a pale textured mesh, drop the texture and give it a plain material.
- The Huntsman is moved ten times a second by the server; an anchored root's new place reaches a client as a jump (0.72 studs,
  nine times a second, while his legs walked smoothly). `ZombieAnimController` now draws every one of the dead a little behind
  the server, between its last two places (moved on 319 of 321 frames, largest step 0.09).

## 9. Built where

| What | File |
|---|---|
| The numbers, places and pages | `configs/Forest.luau` |
| Whether he is watched, and his mind | `Server/Domain/HuntsmanBrain.luau`, what a look is `Shared/World/Sight.luau` (pure; `Tests/Huntsman.spec.luau`, `Tests/Forest.spec.luau`) |
| Where he stands and how: behind you, behind a trunk, which still | `Server/Domain/HuntsmanWays.luau` (pure), `Shared/Anim/Stills.luau` |
| The errand | `Server/World/Trial/Forest.luau` |
| His body in the world | `Server/World/Trial/Huntsman.luau` |
| The statue on each screen, and what is heard when he is found nearer | `Client/Controllers/HuntsmanController` (his bones: `ZombieAnimController.stand`) |
| What frightens beside him | `configs/Frights` `Areas.wood`, [Fear.md](Fear.md) |
| His checks without Studio | `node tools/luau/checks/huntsman.js` (server), `huntsman_screen.js` (screen; `film`, `story`) |
| Small corrections of the place, to be run again | `tools/MendWood.luau` |
| The dark | `configs/LightZones` `Forest` |
| The stone, the ground, the places | `tools/BuildForest.luau` |
| The mesh trees, ferns, edge fence, plain bark | `tools/ForestDress.luau` (kit `ServerStorage.Assets.ForestKit`; the grown trees kept in `Retired.ForestTreesGrown`) |
| The figure | `tools/zombie/Cast.luau` (`ServerStorage.Assets.Undead.dead_huntsman`); the older one: `tools/BuildHuntsman.luau` (`the_huntsman`) |

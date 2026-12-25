# Dressing: which model stands where, and in what order the tools are run (0.55, 2026-12-25)

The areas were built of plain blocks first, so that they could be walked and played. Since 0.54 the blocks are changed for modelled
things. One rule holds for all of it: **what a player or one of the dead can bump into keeps its old simple body, unseen**, and keeps
its name where a script looks for it. So nobody's way changes and no trial has to be written again.

## 1. The model sets

Every set is a Blender script that makes one `.glb` and pictures of it. One unit is one stud, +Y up, -Z the front. The tool that puts it
in the place reads where each block stood, how it was turned and what colour it had, then takes the block's place. All can be run again.

| Set | Script in `tools/blender/` | Put up by `tools/` | What it is |
|---|---|---|---|
| props | `make_props.py` | `DressProps` | stakes, dead trees, statues, fire baskets, tents, wheels, the carriage, tower roofs, flags |
| hall, yard | `make_hall.py`, `make_yard.py` | `DressHall` | 117 wall torches, shields and helmets on the ground, arrows, straw men, the high table |
| wards | `make_wards.py` | `DressWards` | 232 graves, the siege engine of area 8, lantern posts, spear racks |
| garth | `make_garth.py` | `DressGarth` | the garden, the scarecrow, hay, the bellows, candles, the chapel's lectern and font, the bloomery |
| vault | `make_vault.py` | `DressVault`, `DressStables` | the Catacombs, the cellar, the mine, the horses' straw |
| scribe | `make_scribe.py`, `make_worn.py` | `BuildScribe` | his desk, shelves, chest, cap, spectacles, quill |
| portal | `make_portal.py` | `BuildKeepStair` | the marshal's stair, its parapets, the arch with the morning behind it |
| captive | `make_captive.py` | `DressPrisoner` | the prisoner's chair and four ropes, the marshal's maps, linen |
| chapel, camp | `make_chapel.py`, `make_camp.py` | `BuildLobbyChapel`, `DressLobby` | the lobby only: see `Lobby.md` |
| doors | `make_doors.py` | `DressDoors` | lock, ring, hinge straps, nails and key of the three doors that want a key |

`craft.py` and `meshlib.py` hold what the scripts share: hewn timber, turned rods, coils of rope, stones, heaps of earth.

## 2. The order

`Build*` first, then `OptimiseCastle`, `ApplyMaterials`, `LightCastle`, then `DressProps`, `DressHall`, `DressWards`, `DressGarth`,
`DressVault`, `DressStables`, `DressPrisoner`, and last `BuildKeepInterior` -> `BuildKeepStair` -> `BuildScribe`,
and `DressDoors` after all of them. Every tool says in its
first lines what it must come after.

## 3. Before an upload

1. Look at the pictures the script made.
2. `blender -b --factory-startup -P tools/blender/check_faces.py -- <file.glb>`. Roblox draws a face from its front only and Blender
   draws both: the garden's beds were not there in the game and looked right in Blender. What is one face thick on purpose (a leaf, a
   web) is `DoubleSided` in the place.
3. After the upload: a line in `assets/manifest.json`, then `node tools/assets.js check`.

## 4. Traps

- **A wall is where a ray meets it, not where the plan says.** Every chest, lever and bell of the Catacombs stood half inside its wall.
- A MaterialVariant can stay flat although its pictures were accepted. Look at a plain sheet of it; if it is flat, send the pictures again.
- **What a script finds by its tag must come to a player whole** (`ModelStreamingMode` Atomic). The key of the iron door arrived a moment
  before its own mesh: the door opened and no key was ever seen.
- `Fabric` draws stripes on thin things. `CeramicTiles` draws tiles on a jar: fired clay is `Concrete`.
- Lying beams take `TLK_OakBeam1`, standing ones `TLK_OakBeam`: the grain runs along the wood.

## 5. Still plain

The camp's bench and chest, the ropes of the first gate, watch fires, the campfire, the pyre, the well, market stalls, the saddle rack,
trade signs, the stocks, the tavern's tankards, the mangers.

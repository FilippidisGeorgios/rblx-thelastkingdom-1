# The Dead: how they look and how they are made

## The bodies of one skin (2026-12-26: what is in the game)

The developer: the dead are "ok", but the hands do not look real and some things on them are not realistic; how could they be much better?
They saw the old bodies and three tests of a new way side by side and chose the new way.

**Before:** forty to a hundred separate stiff pieces (ball shoulders, tube arms, fingers of another material).
**Now:** one person: fifteen pieces of ONE skin that bends at the joints, a painted face, clothes with real folds, and hands with thirty bones
that close round a haft. They are drawn by Roblox Studio's own avatar maker (`generate_avatar`: npc, r15Plus, no dynamic head), from a
description in words. No plugin, nothing bought.

| Body (`ServerStorage.Assets.Undead`) | Who wears it | What it is |
|---|---|---|
| `dead_soldier` | the walking dead | burgundy tunic over linen, a dried face |
| `dead_buried` | the walking dead | long linen shirt with a cord, bare feet, white hair |
| `dead_villager` | the walking dead | torn shirt, breeches, worn shoes, thin hair |
| `dead_scullion` | the walking dead | the cook of the castle: coif, apron, rolled sleeves, a long skirt |
| `dead_starved` | the runner | open torn shirt, ribs to be counted, bare feet |
| `dead_burned` | the walking dead | charred skin and rags; no lights, no smoke |
| `dead_spearman` | the man at arms (and the crowd of the film) | kettle hat, a burgundy tunic over torn mail; no spear since 0.59.0 |
| `dead_guard` | the man at arms | a bare skull over a rolled neckcloth, a grey surcoat, a padded coat gone to rags; he was the sentinel, without shield and sword |
| `dead_archer` | the archer (**out of the game since 0.67.0**, the developer's word; his body is kept) | quilted jack, bow, string, arrow and quiver |
| `dead_gravedigger` | the gravedigger | a head over the rest, leather apron, rolled sleeves, great hands |
| `dead_knight` | the Hollow Knight | breast-plate, iron sleeves and leggings, open helm, iron fists |
| `dead_doctor` | the Doctor (area 4) | **0.65.0: nearer to what he was**, in the same one skin: his leather beak with its glasses and his wide hat are back, a dim light behind the glass; the same grey smock and apron, empty hands |
| `dead_huntsman` | the Huntsman (area 6) | **0.65.0: nearer to what he was**, in the same one skin: the stag's skull is back, set into the hood he wears, with smaller antlers; two pale eyes seen from far; empty hands |
| `living_man`, `living_woman` | the cured, the prisoner | living skin, a face, clean clothes |
| `living_archer` | the cured with a bow | the same, and he draws before he shoots |
| `living_scribe` | the scribe of the keep | an old man at his desk, the quill in his hand |

**The crawler** is made of `dead_buried` or `dead_villager` at spawn (`Domain/CrawlerBody`): laid down, one forearm gone.

**The rule for all of them (the developer, 2026-12-26): not many things that stand out of the body, no sticks, sceptres, spears.** A new one
of the dead is told from the others by its shape, its clothes and its walk, never by what it holds.

`dead_runner`, the first runner, is out: its recipe is kept in `Cast`, its body is not in the place.

Still the older body: **the King** alone. A new one is made and photographed beside the old one (`docs/media/zombies/11_king_old_and_new.jpg`,
`Assets.ZombieCandidates`), and waits for the developer: his whole fight is written for the sword and the shield, so it is work of its own.
The older bodies stay in `Assets.Undead` (the archer's bow and the scribe's quill are borrowed from them).

### From a description to one of the dead (all in `tools/zombie`, Edit mode, Forgotten Lands)

1. **Draw.** `generate_avatar`, 7 to 60 minutes, two or three at a time, and NOT while the place is in Play (the job is lost). It lands in the
   Workspace; it is kept in `Assets.ZombieCandidates` under a name with a number (`dead_runner_v1`).
2. **`OneBody.make`** turns it into one of ours. The maker's joints are AnimationConstraints and it stands with its arms held away; everything
   that moves our dead is written against our own Motor6Ds. So an older body lends its *carriage* (the stoop, the arms held out), joint by joint,
   and the new one is hung on it. All our clips, falls and blows work on it with no change.
3. **`OneBody.grip`** closes the fingers round a haft, bone by bone, and the thumb the other way; it leaves the "Fist" the weapon is held by.
4. **`Skin.bake`** makes the maker's pictures ours: ninety million points become seven; no white dots where a piece ends; dull skin, old
   teeth instead of gold ones; a small cold light painted in each eye (`EmissiveMaskContent`: no lamps, no parts).
5. **`Skin.wear(model, name)`** uploads them, once. `Pictures.luau` keeps their ids, so a body can be built again from nothing without a new upload.
6. **`Cast.luau`** holds the recipe of each: `Cast.preview(name)` to look, `Cast.build(name, true)` to upload, `Cast.build(name)` from then on.
   Then: `Pictures.luau`, `node tools/assets.js import-dead`, and its name in the `Body` list of `configs/Enemies`.

### In the game

- **No two alike:** `Server/Domain/DeadLook` turns the colour of skin and cloth a little at every spawn (`SurfaceAppearance.Color`: nothing new to
  load). A body whose neck or legs are bare on the same pieces as its clothes says `OneTone` and is turned as one.
- **Ready before they are met:** the pictures of a `SurfaceAppearance` are fetched only when it is drawn, and the first of the dead stood there
  white for ten seconds. `EnemyService` lays one of each body in `ReplicatedStorage.TLK_Bodies`, and the loading screen holds them in front of the
  camera while it covers everything (`Loading.standBodies`).
- **Lying down:** the box of a skinned piece also covers the skin it shares with the next one, so each part says how big the limb really is
  (`Bulk`, `BulkFrame`), and `ZombieMotion` lays a body on the ground by that.
- **Cost:** about 50,000 triangles in 15 parts (the older ones: 42 to 55 thousand in 43 to 115 parts).

- **The archer's bow** (`Cast.bow`): two `Beam`s from the tips of the bow to the string hand are the string. The arrow hangs on a joint of its
  own (`ArrowNock`) that the client aims every frame from the string hand to the bow hand; `ZombieAnimController` hides it from the shot until
  the next draw.

### What it taught us

- **White pieces the first time (again):** the loading screen drew the row of bodies wider than its own picture, so those at the ends were
  never fetched. They stand in rows now, and all sixteen are inside the picture (`Loading.standBodies`).
- `ClipPlayer.hand` answers in the space of the CHEST: multiply by `ClipPlayer.chest` before comparing with the world.
- A hand made to hold a haft looks like a claw when it is empty: `OneBody` has `hang` and `upright`, `ZombieMotion` sets the fingers.
- A black picture from Studio is a minimised window, not a broken camera.
- To film the dead walking at a test player, make that player invulnerable on the SERVER (`entity.invulnerableUntil`), and keep them out of the
  picture: three films were lost to a player who died and came back somewhere else.

- What shines is the colour picture THROUGH the mask: black under the mask does not glow. The light is painted in both.
- A perfectly dull black looks grey at night. The pools of the eyes stay wet (roughness 34 of 255).
- The new arms are of a man's length (0.75 + 0.79 studs; the older ones 1.19 + 1.13): the fists must be asked for nearer to the body.
- The neck and the shoulders hang under a Bone: ask for the part with `FindFirstAncestorWhichIsA("BasePart")` and use `WorldCFrame`.
- Ask the maker for medieval things by name (collarless shift, coif, braies) and for a bald or wispy head: left alone it gives a modern collar
  and a barber's haircut.

---

## Older: seven looks for eight kinds (2026-11-14)

**Overtaken** by the bodies of one skin above: shown as photographs, never put in the game. Kept for what it says about light, bone and cost.

The developer asked (2026-11-14) to take every kind of the dead the game has and make them better: some changed a lot, some kept,
seven looks in all, each shown on all the kinds in ONE photograph so a whole look can be chosen at once. Weak spots they named:
no fingers or hands unless they can be done well; instead a very realistic skeleton from the middle of the arm down, no skin and no
blood. Everything must fit The Last Kingdom (and the game should become more frightening and last longer).

**Status:** the seven looks are built as a photo tool and shown; NONE is in the game yet. The developer picks (one look for all, or
a look per kind, or a mix) and then it is baked into `ServerStorage.Assets.Undead`.

## The eight kinds (the photograph, left to right)

| Kind | Master in `Assets.Undead` | Note |
|---|---|---|
| Crawler | `undead_shambler_scullion`, laid down by `Domain/CrawlerBody` | no legs, drags on its arms |
| Shambler | `undead_shambler` | the plain standing dead |
| Runner | `undead_runner` | fast, thin |
| Spearman | `undead_spearman` | pennon, brigandine |
| Hollow Knight | `undead_knight` | the hard one |
| The King | `the_king` | big boss |
| The Doctor | `plague_doctor` | catacombs boss |
| The Huntsman | `the_huntsman` | forest boss |

The Gravedigger, the Archer, the Sentinel, the Burned and the Scribe take the chosen look afterwards: it is the same recipe.

## The seven looks

1. **The Garrison, kept**: as the game has them; only the lowest ranks lose the skin of the hands.
2. **The Ossuary**: bone from the elbow down and from the knee down (real meshes for the arm and hand, parts for the shin and
   foot), a skull for a face, a ragged burial shroud, a rosary of bone beads, hollow-light eyes like embers.
3. **The Cinder**: the siege fire's dead: `CrackedLava` skin, glowing cracks (neon strips), charred rags with a glowing hem,
   embers and smoke, eyes like coals.
4. **The Rime**: the cold that came up from beneath (canon, Story section 6): ice skin, frozen mantle fringed with icicles, a crown of
   ice, frost breath and mist, pale blue light.
5. **The Drowned**: the moat's dead: swollen grey-blue skin, wet dark cloth, rope and chain, black weed hair, barnacles, dripping.
6. **The Faded Court**: the household that kept its manners: porcelain masks (full and half), tarnished gold, velvet that was
   bordeaux or midnight blue, ruffs, star brooches (the heraldry of Bestiary section 3).
7. **The Shrouded**: the plague years' dead: bound in linen, sacking hoods with a black void and two small lights, stitched mouths,
   rusted nails, a burial shroud.

No green and no moss (developer's rules), little red (Bestiary: dry wounds, rot and routine rather than gore).

## How it is made (all in `tools/zombie/`, loaded from the sync bundle, never reaches players)

- `Figures` the eight kinds from the masters. `Dress` role-based painting (skin, cloth, leather, metal, wood, bone, vein, eye),
  attach, spike, wrap, cloak, chain, cracks, beads, emitters (ember, smoke, frost, glint, drip, ash, breath), lights.
  `Bones` takes the flesh off a forearm and hand (hides it, joints and held weapons keep working) and welds the skeleton meshes;
  also the shin and foot. `Themes` the seven looks. `Showroom` a photo studio at (4000, 500, 4000), mood lights per look.
  `Run.stage(themeId, opts)` builds a photograph in one call.
- **The skeleton arm** (`tools/blender/make_bone_arm.py`, Blender 5.3 headless): radius and ulna with a gap, eight carpals, five
  metacarpals, three phalanges a finger and two in the thumb; right and left; 724 triangles a forearm and 2,120 a hand. Built in the
  frames of the bodies' own LowerArm and Hand (measured: long axis X, elbow at +X; thumb on -X for the right hand, +X for the
  left), so no turning is needed. Uploaded as asset `99818223615911` (register: `bone_arm_v1`).
- **Importer fact:** Roblox turns a glTF model half a turn about Y (x and z are negated). `Bones` undoes it: `RY180 * part.CFrame`.
- **Photo-studio facts (Edit mode):** a light with `Shadows = true` does not light anything in Edit here; the place's night is
  too dark to judge a face, so the studio lifts the ambient light and puts every number back on `clear()` (`TLK_Orig_*`
  attributes); a `MeshPart` texture ignores `Color` (the generated skull keeps its texture, otherwise it loses its eye sockets);
  the capture is about 2.67 : 1 and the camera sees 3.67 studs across per stud of distance; the camera is left Scriptable after a
  capture (set it back to Fixed).

## Cost to know before it goes in the game

Every look but the Ossuary is parts, materials and emitters on the body (no script). Lights and emitters are the dearest part of
a crowd: a spawn should keep the emitters and drop the lights (they are only for the photographs), thin the emitters on Low through
`GraphicsController` and tag them for `DetailLodController`. The bone arm is 2,844 triangles a side.

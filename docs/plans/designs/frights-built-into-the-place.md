<!-- Written 2026-12-30 by reading the code and the saved place. What was built of it, and how: docs/systems/Fear.md. -->

# Frights built into the place: 12 for the Catacombs, 6 for the wood

Learnt from the files only. Studio was closed, so **nothing here has been seen or heard yet**.
- "Measured" means measured in the saved place of 29 December.
- "New build" means the changed `tools/BuildTombs.luau` in the working copy. It moves tombs, tables and coffins by up to 1.2 studs and makes the five small holes anew.
- My numbers are there to find a thing. In the code, take its place from the instance or from a ray.
- North is +Z, east is +X. The floor of the Catacombs is y -70.

Names: **the Doctor** is the blind hunter of the Catacombs. **The Huntsman** is the hunter of the wood, who moves only when nobody looks. **The dead** are the common dead.

---

## 0. Five things I found that change the plan

1. **No hand out of a wall can hold a lever.** From the earth to the middle of the bar it is 3.6 studs (lever 1), 3.3 (lever 2) and 2.8 (lever 3). An arm of these bodies reaches about 2.4. So the lever's fright is a hand on the shoulder (number 5).
2. **The two best passages for hands lie beside the two unfinished writings.**
   - Passage A: x 18 to 26, middle line z -854.2, 7.5 to 8.1 wide. It is 22 studs east of the lid "HELP M-" at (-5, -846).
   - Passage B: middle line x -69.6, z -787 to -798, 7.7 to 9.5 wide. It ends just before the lid "DO NOT RU-" at (-72, -806).
3. **The stone tomb is solid** (`tools/blender/make_vault.py`). Under its lid a black sheet has to be laid.
4. **The old photographs are seldom there.** For each player one lies on a tomb in about 1 run of 3, and in the shed or the hut of the wood in 2 of 7 (`configs/Album.Places`). No fright may hang on them alone.
5. **Shut eyes would glow.** The eyes and teeth of `WallFace` are Neon and simply vanish at `eyes = 0`. A sleeping face needs lids in the colour of the earth.

---

## 1. Rules for all eighteen

- **One player.** All of it is made on that player's machine and the server is told nothing. Unless I say otherwise, a friend beside you sees and hears nothing, and on his screen your lantern burns on.
- **Not now**, if one of these is true. The fright is not lost, it waits.
  - The player has the attribute `Caught`.
  - A page, a photograph or the map is open (except number 7).
  - A blow was given or taken in the last second.
  - One of the dead (tag `TLK_Undead`) is within 20 studs.
  - A hunter is within 55 studs in the Catacombs, or 45 in the wood.
- **Beside the clock.** These are set pieces, fired by their own trigger and not by `Director.update`. After one, call `director:spent(now, 25 to 45)`. `spent` forgets a hush that is running, so put the sounds back yourself. Leave at least 35 s between two; 20 s is enough where the player's own hand starts it (lever, map, chest, rope).
- **How many.** In one visit to the Catacombs at most 8, of these at most 4 loud ones (1, 2, 3, 6). In the wood at most 4. The child (10) and the quiet looks of the face (1) are not counted. Each player gets his own order, and what he has not had yet comes first.
- **Light.** "Flame out" is one dark blink of the own lantern: gone in 0.06 s, back in 0.2 s. Once in a fright, for 0.2 to 0.35 s, never twice within 3 s. No white, no red, no flicker. That stays far under three flashes a second.
- **The head.** `ViewController.jolt` at most 3 degrees, `kick` at most 0.12 studs, both over within 0.4 s. The look is never turned for the player and walking is never stopped. With `ScreenEdges.still()` there is neither; the flame sinks to 60% for 0.3 s instead. `Rumble.play("fright", share)`.
- **Hush.** Sound groups `Ambience` and `Place` go to 35% over 1.5 s, hold 2.5 to 4 s, and come back over 4 s.
- **Nothing is solid.** No collision, no query, no touch, no tag. A blade goes through.
- **Never a lie about the hunters.** No heart, no pair of pale points, no bell, no heavy step. Those mean "he is there" and must stay true.
- **Unseen** means more than 60 degrees from the middle of the picture, or behind something solid, for 0.4 s. Things vanish or change only unseen or in the dark blink.
- **Bodies** come from `ReplicatedStorage.TLK_Bodies`, about 50,000 triangles each, at most three at once, made ready on entry with `Shades.ready`.
  - Catacombs: `dead_buried` (5.9 tall, long shirt, white hair, bare feet), `dead_starved` (5.2), `dead_villager`.
  - Wood: `dead_buried`, `dead_villager`.
  - Never `dead_doctor` or `dead_huntsman`.
  - A face is never nearer than 2.2 studs, and never longer than 0.6 s within 4.
- **No blood, no wound, nobody hanged, no child's body.**
- **Weak machines.** The lowest graphics levels lose lamp shadows and the grain of modelled stone. The lantern's light, Neon and the terrain stay. So what the own lantern lights is always seen; I only write what differs.

---

## 2. Small tools to build once

| Tool | What it does | For |
|---|---|---|
| `Shades.arm(skin, normal, side, up, reach)` | One arm out of a WALL. The body stands in the earth, sideways, its shoulder toward the passage, the middle of the body 0.9 behind the wall's skin. Sink or raise it until its shoulder (4.6 up on a 5.9 body) is at the height wanted. Lead the hand with `w.hands[side] = {at, fingers, palm, weight = 1}` and `w.open[side]`, as `rise` in Shades does for the ground. | 4, 6 |
| `Shades.hang(at, down)` | A body upside down out of a roof. Leave out the walking legs, write the joints with `ClipPlayer.write`, lead the arms as above. | 2 |
| `Shades.linen()` | A moving copy of `Area4.Catacombs.Halls.Shroud_Linen`: a wrapped body without a face, 5.7 x 1.16 x 1.58. Copy it on entry. | 3, 8 |
| `DreadController.out(seconds, share?)` | Flame out, or down to a share. Its `outUntil` is local today. | most |
| `DocumentController.isOpen()` and a call when a page is shut | `DocumentUi`'s handle knows it, but does not pass it on. | 7, 9, W3, W4 |
| `ViewController.lids(cover 0..1)` | The eyelids that today live only inside `wake`. | W5 |
| `WallFace` asleep | Shut lids and a closed mouth in the wall's own colour. | 1 |
| `crumbs(at)` | 8 to 14 clods like those in Shades, with its `earthDust`. | most |
| `chalk(at, normal, strokes)` | Made like `Scratch.draw` (frames on an unseen plate, `LightInfluence` 1), but with its own plates: Scratch has only six and they fade. | 10, 11 |
| Glint kind `beast` | One line in `configs/LightZones.Glints.Kinds`: Far 48, Size 2, colour (255,178,84), Flicker 0. | W2 |
| `unseen(point)` | The rule from section 1. | all |

Trap: `PoseStep.connect` may be called only once. Hang the new bodies into the step that Shades already has.

---

## 3. Sounds (new rows, only clips already in the game)

| Row | Clip | Speed | Volume | Start / cut (s) |
|---|---|---|---|---|
| Shriek | 108413622318266 or 139712233475107 | 2.0-2.3 | 0.55 | cut 0.8 |
| Iron | 9116799404 | 1.9-2.3 | 0.8 | cut 0.5 |
| Sting | 9113484814 | 0.45-0.5 | 0.7 | |
| Tear | 9116282875 | 0.6-0.7 | 0.6 | start 1.3, cut 0.35 |
| Crumbs | 9118627392, 9118627630 | 1.5-1.8 | 0.18 | cut 0.5, three times |
| StoneSlide | 9118627392 with 9112778661 | 0.32-0.4 / 0.38-0.45 | 1.2 / 0.5 | cut 1.8 |
| StoneShut | 9113484814 | 0.34-0.38 | 0.9 | |
| BreathOut | 99607547033254, 100255483573786 | 0.72-0.8 | 0.2-0.25 | |
| BreathIn | 99998386357842 | 0.6-0.7 | 0.22 | |
| Nails | 83537427476660 or 9118627630 | 1.6-2.0 / 2.0-2.3 | 0.25 / 0.4 | 0.15 each |
| QuickStep | 9114523345, 9114523358 | 1.3-1.5 | 0.5-0.8 | |
| SlowStep* | the same | 1.0-1.1 | 0.4 | |
| Rope | 9120805879 | 0.55-0.6 | 0.6 | |
| Snap | 9120800171 | 0.9 | 0.5 | cut 0.6 |
| Branch* | 9120800171 | 1.25-1.4 | 0.4 | cut 0.35 |
| Whoosh | 9120972321 | 0.5-0.6 | 1.0 | cut 0.6 |
| BodyDown* | 9113484814 | 0.42-0.5 | 0.7 | far 120 |
| Drag* | 9118627392 | 0.28-0.32 | 0.35 | 2.5 |
| ColdAir | 9114463219 | 0.45-0.5 | 0.5 | start 0.2 |
| Creak | 9120829478 | 0.6-0.7 | 0.45 | start 0.35, cut 2 |
| KnockWood | 9120950231, 9120946512 | 0.6-0.7 | 0.5 | |
| KnockDull | 9114543259 | 0.55-0.62 | 0.5 | start 0.68, cut 0.8 |
| Neck* | 9120950231 | 1.7-1.9 | 0.3 | cut 0.12, twice, 0.09 apart |
| Hum | 138785903528862 | 1.35-1.45 | 0.2-0.25 | start 19.45, dulled |

Rows with * are my own guess from the clips' descriptions. No speed has been listened to. `AudioController.at` never goes under 6 studs near distance. For a sound at the ear, make an own Sound on an Attachment, `RollOffMinDistance` 1 to 2, in group `TLK_Effects`.

---

# THE CATACOMBS (strongest first)

## 1. THE WALL LOOKS BACK
One face in the earth goes before you through the whole Catacombs. It changes only when you do not look. One time it is gone. Then it is in the wall at your shoulder.

**Where.** Twelve places on bare earth, at the height of the eyes (point, then the way it looks):
1. great hall (21.5,-65.0,-789.4) E
2. stair room (108.2,-65.0,-794.1) N
3. (66.5,-65.0,-770.9) W
4. room of bones, behind whoever pulls lever 1 (-15.0,-64.2,-763.0) W
5. (-64.6,-65.0,-765.6) S
6. (-18.2,-65.0,-798.6) S
7. the Doctor's room, behind whoever pulls lever 2 (-40.9,-64.2,-844.0) E
8. (45.8,-64.2,-855.5) N
9. (10.5,-64.2,-890.7) N
10. beside lever 3 (55.8,-65.0,-906.3) N
11. behind the gate (-89.1,-65.0,-886.2) E
12. last corner before the way up (-116.6,-64.2,-927.7) N

The next place is 20 to 70 studs from the player, unseen, not used yet, nearest to his line to the next lever (or to the gate). `WallFace.fit` must say yes, else take the next one. Do not use the end of the passage at (66.2,-854.2): the new build puts the lid "STAND STILL" there.

**When.** It goes one look further only if it was SEEN (0.7 s, within 17 studs and 50 degrees of the middle, clear line; 8 studs for the sleeping one) and then UNSEEN. It changes at once where it is, so whoever looks back sees another face. It moves on when the player is 22 studs away or has not had it in sight for 6 s.

**What is seen.**
- Look 1, asleep: a swelling in the earth with two shut lids and a closed mouth. No glow. One can walk past it.
- Look 2: `eyes 0.7, pupil 0, grin 0`. Two blank white eyes.
- Look 3: `eyes 0.9, pupil 1, grin 0.6`. The pupils follow you (`gazeAt`, turned slowly). One BreathOut as you pass.
- Look 4: `eyes 1, grin 1`. The whole crooked row. As you look away, one short Nails behind you.
- Look 5, gone: two dents and a black half-moon, crumbs still falling. The hush begins.
- The leap comes 2.5 to 6 s later, as soon as a wall fits: 2.5 to 3.5 studs ahead, 40 to 50 degrees to one side, no farther than 5.2 from you.
  - 0.00 it is there, eyes 1, grin 1; Shriek from the wall, Sting.
  - 0.00-0.18 the jaw falls, `gape` 0 to 1; jolt 2.5 away from it; rumble 1.
  - 0.35 flame out for 0.25 s.
  - 0.60 bare wall, crumbs for 1.2 s.

**How it ends.** Bare earth. After that it is only met asleep, its mouth a little open. At place 12 only its eyes look after you.

**How often.** The whole line once in a visit. The next time: another order of places, the other shoulder. In one visit of three it does not leap at all: it is only gone. If no wall fits within 40 s: only a breath.

**Goes with it.** The two unfinished words. Once read (0.7 s within 8 studs) and then unseen for 1 s, "DO NOT RU-" says "DO NOT RUN" and "HELP M-" says "HELP ME", with three Nails 5 studs behind you. They are TextLabels in `Area4.Catacombs.Words.Words` (five parts with the same name: find them by their text).

**Uses.** `WallFace` (`new`, `fit`, `set`, `gazeAt`, `hide`), `Sense.onWall`. **To build:** the sleeping look, the keeper of the looks, the table of places.

**Never.** No far points of light for its eyes (that is the hunters' sign). Never in the small rooms behind the holes. It never hurts.

**Friend.** Bare wall. He says "there is nothing there", and that is part of it.

**Weak machine / no sound.** Neon is the same on every level; the leap works without sound.

**Sure: 9.** The developer asked for it himself, and it is nearly built.

## 2. THE HEAD IN THE HOLE
**Where.** The small holes with the chests. The first hole of a visit is always honest. This is in the second one. The place is in the roof of the throat, just outside the first timber or arch: `THROAT - 0.7` studs in from the middle of the passage. In the new build that is (12,-762.7), (76,-793.3), (-52,-809.3), (65.3,-872), (-20,-893.3). The roof there is 5.2 over the floor, plain earth (calculated with the new builder's own formula).

**When.** The chest was opened at least 2 s ago and the player is still in the small room. The Doctor is 80 studs away or more and not hunting. It begins when the throat comes within 35 degrees of the middle of the picture: he is turning to creep out, 5.5 to 7 studs from it.

**Second by second.**
- Hush from the moment the lid is open.
- 0.0 crumbs from the roof, 1.5 s.
- 0.5 twelve thin white hairs come down out of the earth, 0.9 long, in 0.7 s, without a sound.
- 1.1 the crown of a head follows, the wrong way up, 1.2 studs a second, until its eyes are 3.4 over the floor. (Whoever stands sees only what is lower than about 3.9 under the timber; whoever crouches sees all.)
- 2.3-2.9 it hangs still, a quarter turned away.
- 2.9 Neck: the face is turned to you.
- 3.1 flame out for 0.28 s. The Shriek begins in the dark at 3.25.
- 3.38 the light is back at 45%. It hangs to the waist 2.5 studs before your eyes (between `THROAT + 1.9` and `+ 3.3`), arms toward you, fingers 1.4 from you. Sting, jolt 3, rumble 1.
- 3.73 it is pulled up into the roof in 0.18 s. You see it go.
- 3.9-5.5 earth falls; four scrapes go away over your head, softer and softer. Full light at 4.5.

**How it ends.** Ten clods on the floor, gone when unseen for 20 s. You still have to creep out under that place.

**How often.** Once in a visit. In later holes one small thing: the last of the white hair is drawn up as your light comes, or one breath above the roof. In the next visit only the hair comes in the second hole, and the head waits in the third.

**Uses.** `dead_buried`; the prompt on `Pocket1` to `Pocket5`; `Fixture`. **To build:** `Shades.hang`, the hairs. Its own hair is one skin with the body and would stand on end, so the hairs must cover it.

**Never.** Never on the way in, never when the Doctor is near: a hole stays the place where one is safe from him. It does not block; one can creep through it.

**Friend.** Sees you stop.

**Weak machine / no sound.** All of it lies in the lantern's light. Without sound the crumbs and the hair give the warning.

**Sure: 8.5.** The leap is certain. A body the wrong way up must be looked at first. In holes 1 to 3 boards lie over the near place. If the waist seems to go through a board, leave the near picture out and let the first one drop to the waist.

## 3. THEY PUT THEM DOWN HERE
From the gravedigger's page: "No ground left for them. We put them down here instead."

**Where.** The way down, axis (141, -786.75). Between the thin pillar and the steps there is an open ring, 1.7 to 6 studs from the axis. An unseen wall (`WellWall`) keeps players out of it.

**When.** The first way down in a visit, when the player's own height is between y -18 and -34.

**Second by second.**
- Hush of 3 s.
- 0.0 high above, 24 studs over the eyes: Rope runs over wood for 1.2 s and stops.
- 1.7 Snap.
- 2.6 a wrapped body falls past, head first, turning slowly. It falls 3.9 from the axis, 40 degrees ahead on your way round, 7 studs from your eyes, 26 studs a second. It is in your light for half a second.
- With it Whoosh (on the body), the flame bends to 55% for 0.25 s, kick 0.1 away from the well, rumble 0.6.
- 3.6-3.9 BodyDown, far below. (It falls 30 studs a second faster each second.)
- 5.0-7.5 down there something is dragged away, and stops.

**How it ends.** At the foot lies nothing. But the coffin on your left as you enter the stair room, `Coffin_Wood` at (112.4,-65.5,-791.5), is empty in the build, and now a wrapped one stands in it. Seen for 0.7 s, then unseen: it is empty again. (Set the linen in the coffin as `coffin()` in BuildTombs does.)

**How often.** Once. Second visit: only the rope and the snap, nothing falls, and the coffin is full until you look again.

**Uses.** `Stairs.Down`, the linen, that coffin. **To build:** `Shades.linen`.

**Never.** No noose, no neck, no face: a bundle in linen let down on a rope, as they were buried here. Not for somebody who is climbing.

**Friend.** He has his own, at his own height, a second before or after yours.

**Weak machine / no sound.** Pale linen in the light and the bent flame are enough.

**Sure: 9.** It costs least of all, everybody gets it, and in the first minute.

## 4. NO GROUND LEFT (hands from both walls)
**Where.** Passage A or passage B, whichever comes first. Skin of the walls at 4.2 up:
- A, north wall: z -850.3 (x 19.5), -850.2 (22.5), -850.1 (25.5). South wall: z -858.0 (x 21), -857.8 (24), -858.1 (25.5).
- B, east wall: x -65.6 (z -788.5), -65.6 (-791.5), -65.3 (-794.5). West wall: x -73.9 (z -790), -73.5 (-793), -72.8 (-796).

**When.** The first time he walks 3 studs into it, after page 1 was read or 3 minutes after the entry.

**Second by second.** Three bodies, so three arms at a time, six places in all.
- -1.5 crumbs from both walls ahead.
- 0.0 the first arm breaks out 3.5 studs ahead, on the left, 4.2 up. It is 2 studs out in 0.16 s, across the light. Clods, Tear, jolt 1.5.
- 0.3 the second, on the right, 5 ahead, 3.0 up. 0.65 the third, on the left, 7 ahead, 4.8 up.
- They feel about, half a stud to each side. The fingers open and shut every 0.8 s, always toward your flame.
- No fingertip comes nearer than 1.7 to the middle of your body. The hand gives way as you come.
- When you are 1.5 past one it is drawn back in 0.5 s. Unseen, its body goes to the next place ahead on the other wall.

**How it ends.** At the end of the passage, or after 9 s: drawn in one after another, crumbs, bare walls.

**How often.** Once in a visit. Later, at most twice, anywhere: whoever stands still for 4 s within 3 studs of a wall has one open hand come out slowly beside him, 55 to 75 degrees aside, palm up. Looked at, it is drawn in within 0.3 s.

**What it does to the run.** One wants to run here. The lid says do not. Running is heard at 52 studs, walking at 26. The fright itself makes no noise for the Doctor.

**Uses.** Three bodies, `Walkers`' hands. **To build:** `Shades.arm`.

**Never.** It never touches, never slows. An arm that would pass within 2 studs of another player is left out.

**Friend.** Sees you jump and walk on faster.

**Weak machine / no sound.** The arms are 2 to 4 studs from the lantern; fully seen.

**Sure: 8.**

## 5. THE HAND ON YOUR SHOULDER
They want the gate open as much as you do. One of them helps you pull.

**Where.** The first lever pulled in a visit, if it is lever 1 (room of bones) or lever 2 (the Doctor's room).

**When.** `ProximityPromptService.PromptButtonHoldBegan` on `Lever_lever_ossuary` or `Lever_lever_study`. The hold is 1.4 s.

**Second by second.**
- 0.25 BreathIn close behind the right ear.
- 0.45-0.95 a grey hand comes into the picture from the right and lies down over your shoulder. Your own hand is never drawn at a lever, so this is the only one you see. The picture sinks by 0.05.
- 0.95-1.4 the fingers close, one after another, 0.1 s each.
- 1.4 the bar goes down, and the hand presses with it: kick 0.08 down.
- 1.9 with the iron stop of the lever it is snatched back in 0.12 s; the flame sinks to 40% for 0.25 s.
- If the player turns his look by more than 20 degrees while it lies there: flame out 0.2 s, gone. If he lets go early, it slides off in 0.3 s.

**How it is placed.** `dead_buried` stands 1.25 behind you and 0.35 to the right, looking your way. The hand is 0.85 ahead of the eyes, 0.4 down, and at 72% of half the picture's width to the right (0.95 studs on a 16:9 screen). That is 2.1 from its shoulder, so within reach. Work the place out from your root after the camera each frame, or it trembles.

**How it ends.** Nobody there when you turn. Five clods on the floor where he would have stood.

**How often.** Once. At the second lever no hand: after the stop, six SlowSteps go away behind you, the way you have to go. Lever 3 belongs to number 6.

**Uses.** `Walkers`, the levers' prompts, `ViewController.kick`. **To build:** nothing new but `out`.

**Never.** Does not stop or lengthen the pull. Never both hands, never the throat.

**Friend.** Sees you alone at the lever.

**Weak machine / no sound.** Seen in full; no sound needed.

**Sure: 8.** Look first at a hand 1.3 studs before the eyes, beside a drawn sword.

## 6. THE ONE IN THE CELL
**Where.** The hall of the cells. Whoever pulls lever 3 (grip (60,-64.1,-902)) looks south and has the bars of the east cell, about (66.8,-900), 6.8 studs to his right, outside his picture.

**When.** 0.35 s after the lever's stop.

**Second by second.**
- 0.35 bare feet run: `dead_starved` comes 8.7 studs out of the dark of the cell in 0.42 s.
- 0.77 it strikes the bars with its whole body. Iron, Shriek, jolt 2 away from it, flame at 50% for 0.3 s, dust from the bars.
- 0.8-3.0 it hangs there, both hands round the bars 4.2 up, its face between them. It shakes the iron at 1.2 and 1.7, softer.
- 3.0 it sinks down and holds one open hand out through the bars, 1.6 studs, palm up. It is begging.
- 6.5, or as soon as unseen: flame down, gone.

**How it ends.** The skeleton that lay at the back of the cell (`Bones.Skeleton` at (70.2,-69.6,-900)) now sits at the bars, about x 68. It stays there for this visit.

**How often.** Once. If lever 3 is the last of the three, the Doctor is coming ("He has heard it too"): then only the run and the blow, silent from 1.4 s on. Echo: at the shut gate (-83.5,-876) fingers lie round the bars from the other side and are drawn away when looked at for 0.5 s.

**Uses.** `Shades.put` and `Shades.go(..., running)`, `Grille_Iron`, one skeleton moved on this screen. **To build:** both hands on the bars with `Walkers`.

**Never.** Nothing leaves the cell but one hand. It is not one of the dead to fight.

**Friend.** Fire it from the lever's own `At` attribute and not from the prompt. Then every player within 25 studs has it on his own screen, at the same moment, and all shout together.

**Weak machine / no sound.** Without sound he may not turn. The dip of the light and the jolt say where, and it hangs there long enough.

**Sure: 8.**

## 7. SOMEBODY READS WITH YOU
**Where.** The map on the pier in the great hall (38.1,-65,-804).

**When.** The first look at the map is honest. The second and third, at least 40 s apart, with the Doctor 80 studs away or more. (`DocumentEvent`, `kind = "picture"`.)

**Second look.**
- 1.2 BreathOut at the right ear.
- 1.8-3.0 the shadow of a head and a shoulder comes over the sheet from the upper right corner. Soft frames with gradients, never darker than 35%, never over more than a third of the sheet.
- 3.2-5.2 the shadow of one long finger goes to a lever that is not pulled yet, stays, and taps twice. **It is true.**
- 5.4 it draws back.
- Lower the map in between: nobody, only the two candles at the foot of the pier rise from 40% to full.

**Third look.**
- Nothing for 2.5 s, then a breath at the LEFT ear.
- When the map comes down, somebody stands half behind the corner of the pier, one hand on the edge of the stone, 4.4 up, and looks at you. 6 to 9 studs off, 18 to 30 degrees from the middle.
- Place: x 36.5, z = -804 plus or minus (2.05 x (eyeX - 36.5) / (eyeX - 38.05) + 0.15), on the side the player is not on.
- 0.5 s still. Then the head goes back behind the stone in 0.25 s. Low Sting, flame out 0.3 s.

**How it ends.** Go round the pier: nobody.

**How often.** Two steps in a visit, then the map is only a map. Next visit: the finger is on the sheet at once and the head is not there.

**Uses.** `DocumentUi` (a layer over the sheet), `Halls.Candle` at the pier, `dead_buried`. **To build:** `isOpen`, the call on shutting, the shadow.

**Never.** Never hides the map, never points wrong.

**Friend.** Sees you read. He has his own.

**Weak machine / no sound.** The shadow is part of the screen, the same everywhere.

**Sure: 8.**

## 8. THE FORTY-SECOND
From the physician's page: "The dead sit up when I call them. 41 so far."

**Where.** The Doctor's room, the two wrapped ones on their stands (`Shroud_Linen` at (-24.4,-67.9,-847) and (-32.6,-67.9,-842.5)).

**When.** Page 2 or 3 was read or lever 2 pulled. The Doctor is 80 studs away or more (this is his home). The player is 5 to 9 studs from one, has had it within 40 degrees of the middle for 0.6 s, and is slower than 4 studs a second.

**Second by second.**
- 0.0 the linen over the breast lifts and sinks once.
- 0.9-2.7 it rises, stiff as a board, about its heels, slowly at first. Only a long Creak.
- 2.7-3.4 it stands on the stand, its head 7.6 over the floor, and "looks" down at you. There is no face.
- 3.4-3.75 it tips 18 degrees toward you, as if it would fall. Sting, jolt 2.
- 3.75 flame out 0.35 s.
- 4.1 it lies as ever. The linen sinks: a breath out.

**How it moves.** Turn it about its heels: `linen.CFrame * CFrame.new(-2.95, -0.55, 0) * CFrame.Angles(0, 0, a) * CFrame.new(2.95, 0.55, 0)`, `a` from 0 to 90 degrees. Its head is the +X end. Remember its CFrame and put it back exactly.

**How it ends.** It lies.

**How often.** Once. When you come again its stand is empty, and it stands in the coffin at the south wall that is empty in the build, (-21.2,-66.2,-855). Seen, then unseen: back on the stand.

**Uses.** What lies there already, moved on this screen. **To build:** almost nothing.

**Never.** It never leaves the stand and never touches.

**Friend.** It lies there.

**Weak machine / no sound.** A tall pale thing in your light; clear without sound.

**Sure: 8.** The linen must be looked at from behind and below.

## 9. THE STONE LID
**Where.** The two tombs. Lid (-36.0,-67.2,-775.8) stands at the south wall of the room of bones, lid (62.7,-66.3,-884.0) at the east wall of the cells.

**When.** The photograph was taken from it and its page is shut (`AlbumEvent`, `kind = "found"`). Or, because it is seldom there, the player stands within 5 studs for 3 s, or comes that near a second time.

**Second by second.**
- 0.0 one KnockDull from inside. 1.0 two more.
- 2.0-3.6 StoneSlide: the lid goes 1.1 studs toward the wall. On your side a black gap opens, 0.9 wide. The candle rides on the lid.
- 3.2 the candle leans to the gap and is blown out from inside. ColdAir.
- 3.8 four grey fingers come up, feel for the edge and lie over it toward you. They tap: one, two, three, four.
- 5.4 the hand shuts and is gone in 0.2 s.
- 5.6 the lid is drawn shut in 0.25 s. StoneShut, dust from the joint, jolt 1.5.

**How it ends.** Lid and candle stand where they stood. The candle burns again once it has been unseen.

**How often.** Once. The second tomb only knocks: three times while you stand there, and once more when you go.

**Uses.** `Shades.hand` nearly as it is: the body stands upright inside the stone and the earth under it, `at` on top of the stone. **To build:** two more settings (0.5 studs forward instead of 1.15, no clods) and a black sheet 2.6 x 6.2 just over the stone's top. Black like the mouth of the wall face, so no light greys it.

**Never.** Only a hand. The tomb does not open.

**Friend.** The lid lies still.

**Weak machine / no sound.** The gap and the hand are lit by you.

**Sure: 8.**

## 10. THE CHILD WHO COUNTS
From the chalk page: "400 steps to the door." It is not a leap. It is a thread, and the only thing down here that ends well.

**Where.** All passages, and the way up.

**When and what.**
- **Steps.** You have walked alone for 30 s: QuickSteps, small and light, 9 to 12 studs behind you, in time with yours. When you stop, one step more comes, 0.35 s late. 6 to 10 steps, three to five times in a visit.
- **Chalk.** You stand still for 3 s (map, paper, lever): behind you, on a wall 3 to 6 studs off, 1.8 over the floor, five little scratches of 0.25 s each. When you turn, four strokes and one across are there, white dust still falling. Each time one group more: 5, 10, 15.
- **The end.** On the way up (axis (-152,-923.25)), at y -62 to -40: small quick steps come from below, pass close by on the inner side in 0.6 s, the flame leans after them, and they run on, up, farther and farther. From the top the Hum, 2 to 3 s. On the last wall before the open air stands in chalk: **400**. He got out.

**How often.** As written. Next visit: the strokes go on from where they stopped.

**Uses.** Two step clips, the lullaby, `ScreenEdges`-free, no body. **To build:** `chalk`.

**Never.** No child is ever seen, alive or dead. He never cries for help and never leads into a dead end.

**Friend.** Hears and sees none of it.

**Weak machine / no sound.** Without sound the chalk and the 400 are left, and they tell it.

**Sure: 8.**

## 11. IT HOLDS THE LID
**Where.** The third chest opened in a visit, any hole.

**When.** The hold of 1.0 s begins ("Open", "Old chest").

**Second by second.**
- 0.0 two Nails from inside the wood.
- 0.30 the lid lifts 8 degrees; at 0.42 it is pulled shut. KnockWood.
- 0.65 it lifts 12 degrees, black inside; at 0.75 pulled shut, harder. Kick 0.04.
- 1.0 the server opens it as always. Inside is only what belongs to you. On the inner side of the lid are four fresh scratches side by side.

**How it ends.** When you have crept out, the lid falls shut behind you.

**How often.** Once. Later chests: at most one scratch as you come near.

**Uses.** The children of the chest's `Lid`, moved on this screen during the hold, then left to `FixtureMotion`. **To build:** a small hold player, the four lines (`chalk` in dark).

**Never.** The hold is not longer. The loot is not less.

**Friend.** The lid is still until it opens.

**Weak machine / no sound.** The jerking lid is seen.

**Sure: 7.** Small, but it makes every later chest suspect.

## 12. THE ROPE PULLS BACK
**Where.** The bell ropes (62.4,-767), (-71.5,-818.4), (-6.4,-889).

**When.** 5 s after your own pull (its 4 s swing is over), if you are still within 6 studs.

**Second by second.**
- 0.0 the rope hangs still.
- 0.0-0.5 it is drawn up, out of your reach. Rope over wood.
- 0.6-1.7 three tugs, 0.3 each, as if somebody up there tried it. The beam creaks.
- 1.9 slack: it falls to its old length in 0.15 s and swings for 2 s.

**How it moves.** **Shorten the rope, do not lift it.** `BellRope_Rope.Size.Y` 6.31 to 3.7 with the top held, and the wool grip goes up with the end. Lifted, it would stand up free over its new wooden arm at rope 2, where the roof is 2.6 higher.

**How it ends.** As it was. If somebody begins to pull, put it back at once.

**How often.** Once. The second rope: it is taut and trembles as your light comes, then hangs loose.

**Uses.** The children of `Pull.Rope` under `Marks.bell1` to `bell3`. **To build:** nothing but the movement.

**Never.** No bell sounds. A bell means that the Doctor goes there.

**Friend.** The rope hangs.

**Weak machine / no sound.** Seen.

**Sure: 7.**

---

# THE WOOD (strongest first)

## W1. THE FEET BEHIND THE TRUNK
**Where.** The great fallen trunk in the Hollow, `Places.Hollow.FallenTrunk`, from (-225,-1300) to (-267,-1306), 5 thick. Under it 4.6 studs are free (mud at y -4.0). The way leads along its north side. A standing eye sees behind it only the lower 3.9 to 4.4 studs of a body.

**When.** The player walks along it within 7 studs, the third fire is not lit, the Huntsman is 45 studs away or more, and no friend is on the far side.

**Second by second.**
- After 4 studs of walking: behind the trunk two bare feet come into step with yours. The hem of a long shirt, two hanging hands, nothing above. Level with you, as fast as you, each step half a step late. Soft SlowSteps in the mud.
- You stop: it takes one step more and stops. In 0.4 s its toes turn to you.
- You go on: it goes on. 12 s at the most.
- **You crouch to look** (attribute `Crouching`): 0.25 s later it bends down too. The head comes sideways into the gap, 2.6 over the mud, hair hanging, and looks at you for 0.9 s. Then it jerks 1.2 toward you: Shriek, jolt 3, flame out 0.3 s. Nobody.
- **You do not crouch:** 1.5 s before the end of the trunk the feet stop. You come round: nobody. 4 s later, two steps close behind you.

**How it ends.** Empty mud.

**How often.** Once. On the way back two bare feet stand there side by side, toes to you, without a step. Unseen: gone.

**Uses.** `dead_buried`, `Shades.put` and `Shades.go` (`s.trip.speed` can be changed on the way), `Walkers`' `bow` and `look` for the bending. The far side is at the very end of your light (6.5 to 8.5 studs), so add `Shades.glow`, colour (150,160,175), Range 7, Brightness 0.5, 3 behind it.

**Never.** It does not come round the trunk or under it.

**Friend.** Sees mud.

**Weak machine / no sound.** Feet and head are seen in your light; without sound the turning toes are enough.

**Sure: 9.** The player frightens himself, because he has to bend down to know.

## W2. WHAT THE FIRE SHOWS
The game says it already: "It is catching. Watch the trees."

**Where.** The three fires: (-96,-1268), (96,-1436), (-266,-1436).

**When.** The 3 s hold is done and the fire grows for 5 s.

**Second by second, first fire.**
- 0.0 the wind drops. Not the fire.
- 0.6-1.8 round the clearing, 26 to 40 studs away, 1.2 to 2.4 over the ground, 9 to 11 pairs of amber eyes light up one after another: beasts that look into the fire. Two blink once.
- 2.4-3.6 they go out again, one after another, **beginning on the side where the Huntsman really is**.
- 3.6 dark and silence.
- 4.2 Branch, on his side, 35 studs off.
- 5.0 the game goes on as it does: "It burns. He does not come into this light.", and the dead rise.

If he is away, they stay until the dead rise, then all go out together.

**How often.** Each fire once, each different. Second fire: five pairs, going out in a row from him toward you. Third fire: none. No eyes at all is worse.

**Uses.** `GlintController`: unseen parts, attribute `Glint = "beast"` set BEFORE the tag `TLK_Glint`; the place of the Huntsman's model. **To build:** one config line and a short piece of code.

**Never.** Amber and small, so nobody takes them for his pale eyes. They never say wrong where he is.

**Friend.** Draw the places with `Random.new(number of the fire)`: then all friends see the same eyes and can say "look there".

**Weak machine / no sound.** Points of light are the same everywhere; it needs no sound.

**Sure: 8.5.** It could become the language of the whole wood: eyes in the trees mean that he is not here.

## W3. EDWIN'S LANTERN
From the slate by the hut: "Edwin went out for wood. I see his lantern from here. It has not moved in three nights."

**Where.** A still light at (46, 7, -1442): 41 studs from whoever reads the slate, 51 from the camp fire, clear line to both (measured).

**When and what.**
- From 60 studs on it hangs there, small, warm, never swinging.
- The slate is read and the light was unseen: next time it is 28 studs from you. Unseen again: 16. Always between two trees, at the height of a man's hand. Nobody is seen.
- You hold E at the camp fire (3 s): it is 12 studs behind you, and a man stands with it, black against the light. Turn round: he stands for 1 s, then the light goes out and he is gone. Do not turn: one creak of the lantern's ring behind you, and as the fire catches it goes out.
- When the fire burns, the light stands in the doorway of the hut, (80.8,-1449.3), still. He is home.

**How often.** Once. Next visit it comes nearer without the slate, or it goes before you to the hut.

**Uses.** A copy of a `HeldLantern` with glint kind `lantern`; `dead_villager` only as a black shape, light behind him (`Shades.glow`). **To build:** the five steps.

**Never.** No shriek, no face, no harm. If a real hunter comes within 45 studs it goes out.

**Friend.** Sees no light there.

**Weak machine / no sound.** A point of light; works everywhere.

**Sure: 8.** The page makes it: one looks up from it, and it has moved.

## W4. SOMEBODY IS HOME
**Where.** The shed in the orchard (-120,-1250), doorway on the north side, away from the way.

**When.** First time within 26 studs; the Huntsman 45 studs away or more.

**Second by second.**
- 0.0, 0.6, 1.2 three KnockWood from inside. Weak warm light between the boards; it goes out with the third.
- Inside is nobody (for some players an old photograph).
- 2.5 s after you step in, or when its page is shut: three knocks from OUTSIDE on the back wall (-119,5,-1252.8).
- Then Nails go along the east wall toward the doorway, 3 s, nearer and nearer, and stop beside it. 1.5 s of nothing. You must go out there.
- As you step over the sill: nobody. One knock on the post beside your ear, 1.2 studs off. Jolt 1.5, flame at 50% for 0.25 s.

**How it ends.** Nothing.

**How often.** Once. At the hut (82,-1446) later it is silent, and when you are 10 studs away: one knock.

**Uses.** The shed, the boards, `Shades.glow` inside. No body. **To build:** a sound that goes along a wall.

**Never.** The doorway stays free. The Huntsman does not knock.

**Friend.** Hears nothing. He will go and look, and that is good.

**Weak machine / no sound.** Without sound only the light that goes out is left. This one needs ears: **4** without sound.

**Sure: 8** with sound.

## W5. THEN I CLOSED MY EYES
From the page of Tom Hollis: "I watched him till dawn. Then I closed my eyes."

**Where.** Everywhere in the wood.

**When.** You hold the real Huntsman with your look, within 40 studs (`Frozen` on his model).

**Second by second.**
- 4.0 your lids sink to 35% and come up again (0.5 s down, 0.4 up).
- 5.6 to 55%.
- 7.0 the game's own rule: his model counts `Gutter` up and your lantern goes out for 0.75 s. With that change the lids shut for 0.35 s, open in 0.25 s, and he is nearer.

**How often.** Every time. It is a rule that you can feel. From the third time on only the last sinking.

**Uses.** `Frozen`, `Gutter`. **To build:** `ViewController.lids`.

**Never.** The lids never shut without the real `Gutter`. The keys are never taken. With reduced motion, only the edges of the picture darken.

**Friend.** Sees nothing; he can hold him in your place, and that is the answer to it.

**Weak machine / no sound.** The same everywhere.

**Sure: 8.**

## W6. THE TREES HE PASSES
**Where.** `Area6.Forest.MeshTrees.Tree`, the one nearest to the real Huntsman.

**When.** He moves, 20 to 80 studs from you, and you do not hold him.

**What.** The crown over him shakes: 2.2 degrees about the foot of the tree, 0.9 s, dying away, a soft Branch from there. Then the next tree. It is seen against the sky where the lantern does not reach. A row of crowns comes toward you and stops where your look stops him.

**How it ends.** Every tree is put back exactly.

**How often.** Again and again, at most one tree a second and five in a row, then 20 s of rest. Strongest on the way out, after the third fire.

**Uses.** The parts of the trees, turned on this screen (they are anchored and not solid; the trunk that blocks is not touched). **To build:** the search for the nearest tree.

**Never.** Never a tree where he is not.

**Friend.** The same trees, because they follow the real Huntsman.

**Weak machine / no sound.** Seen as black against black sky, so weak on dark screens.

**Sure: 7.** Look first how much of a crown can be seen against that sky.

---

## How a first visit to the Catacombs could go
- First minute, the stair: the fall (3), the full coffin, "HE HEARS".
- To the first lever: the child's steps (10), a lump in a wall (1, look 1), an honest map, an honest hole, the hand on the shoulder (5).
- To the second lever: eyes, pupils, teeth (1), hands (4), the map again (7), chalk (10).
- To the third: the hole (2), the forty-second (8), the empty wall and the leap (1), the cell (6).
- The way up: the child goes past, "400".

So it comes from above (3, 2), from behind (5, 7, 10), from both sides (4, 6), from below (9), from what is in your hands (11, 12) and from the wall before you (1). That is "from all sides".

---

## If only three could be built
1. **The wall looks back.** It is the developer's own wish, in his own words, and the parts are nearly there.
2. It works for the whole visit and not for two seconds: every wall becomes something to check.
3. It needs no body and no loud sound until the very end, so it cannot wear out.
4. **The head in the hole.** It is the strongest leap of all, at the one place where one feels safe and has just been paid.
5. It is a real "something leaps out on my screen", and one must still go through under it.
6. Its tool, bodies in the earth, is also half of the work for the hands (4) and the cell (6).
7. **The feet behind the trunk.** The wood has nothing yet that is built into its things, and here everybody passes on the way to the third fire.
8. It lasts 10 to 20 seconds, and the player himself chooses the worst moment.
9. It needs one body that is there already, and nothing to be modelled.
10. If there is one more day: the fall in the stair (3) and the eyes round the fire (W2). They cost least, and every player meets both.

---

## To look at first in Studio
- A body upside down, and how the strands cover its hair (2).
- Where a shoulder leaves the earth: does the sleeve look cut off (4)?
- A hand 1.3 studs before the eyes: does it tremble, does the sword go through it (5)?
- The linen from behind and below (3, 8).
- The view under the trunk, standing and crouched (W1).
- After the rebuild: the roof of the holes, the tops of the tombs, and `WallFace.fit` at all twelve places.
- Every sound at its new speed, with headphones: no shriek may be louder than the Doctor's step (peak 0.68).
- Handy for this: in Studio only, an attribute on Workspace with the name of a fright that plays it at once.

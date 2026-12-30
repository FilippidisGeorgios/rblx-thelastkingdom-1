<!-- Written 2026-12-30 by reading the code and the saved place. Built so far: docs/systems/Fear.md; not yet: the six for two players (2, 5, 6, 8, 9, 13) and what needs the Huntsman's own side (1, 4, 10, 12). -->

# 18 frights: 12 for the King's Wood, 6 for two players in the Catacombs

ROOT = `the repository`. Every path below starts there.

**What is checked and what is not.** I changed nothing in the repository and tried nothing in Studio.
- Places in the wood were computed against the saved 270 trees, the ground and the built things of area 6.
- Places in the Catacombs come from the reader's report. `tools\BuildTombs.luau` is being changed right now, so ask each place again by rays at the moment itself (`Sense` and `WallFace.fit` do that).
- Times, loudness and sound speeds are my judgement. They need one look and one listen.

**What I went by**
- What frightens is the moment, not the monster: your hands are full, or your friend sees it and you do not.
- A promise that is kept works better than a surprise from nowhere ("Watch the trees").
- On a phone in the dark only five things can be told: a point of light, a black shape before a light, bare feet, a name, a shake in the hand. Every fright stands on one of them.
- After a scream there should be something to laugh at and to tell.

## 1. The order, strongest first

| # | Name | Area | Needs two? | Sure | Work |
|---|---|---|---|---|---|
| 1 | The horn behind you | wood | no | 9 | middle |
| 2 | "Behind you!" "No, behind YOU!" | Catacombs | yes | 9 | middle (builds the pair event) |
| 3 | Watch the trees | wood | no | 9 | small |
| 4 | Nearer, and otherwise | wood | no | 9 | middle |
| 5 | It looks in | Catacombs | yes | 8 | small after 2 |
| 6 | The face beside the lever | Catacombs | yes | 8.5 | small after 2 |
| 7 | The third lantern | wood | better with two | 8 | middle |
| 8 | Between the two of you | Catacombs | yes | 8 | small |
| 9 | The one who walks last | Catacombs | yes | 8 | small after 2 |
| 10 | The last road | wood | no | 8 | small after 1 and 3 |
| 11 | Edwin's lantern | wood | no | 8 | small |
| 12 | The shadow on the board | wood | no | 8 | small after 1 |
| 13 | The lid knows your name | Catacombs | yes | 8 | very small |
| 14 | The skull | wood | no | 7.5 | small |
| 15 | Legs | wood | no | 7.5 | small |
| 16 | The scarecrow knows | wood | no | 7.5 | small |
| 17 | One step too many | wood | no | 7 | small |
| 18 | The tree that turns its head | wood | no | 6.5 | very small |

## 2. Parts they share (build once)

**2.1 Sounds** (id @speed, volume, cut after)
- SHRIEK 108413622318266 @2.1, 0.5, 0.8 s
- IRON 9116799404 @2.0, 0.8, 0.5 s
- WEIGHT 9113484814 @0.48, 0.7
- BREATH 99607547033254 or 100255483573786 @0.75, 0.22
- STEP 9114523345 and 9114523358 in turn (speed given each time)
- TWIG 9120800171 @1.7, 0.16. BRANCH: the same @0.9, 0.5, 0.8 s
- SCRATCH 83537427476660 @1.8, 0.25, pieces of 0.2 s
- SCRAPE 9118627630 @2.2, 0.4, 0.15 s
- KNOCK 9120950231 or 9120946512 @0.65, 0.5
- ROPE 9120805879 @0.58, 0.6
- SQUEAL 9120829478 from second 0.35 @2.0, 0.3, 0.4 s
- WHOOSH 9120972321 @0.55, 1.0, 0.6 s
- COLD 9114463219 @0.48, 0.5, 1.4 s
- **STING** = SHRIEK + IRON + WEIGHT together, `Rumble.play("fright")` and `ViewController.jolt(1.6, 1.2)`. **SOFT STING** = SHRIEK at 0.28 with Rumble at half, no jolt. A phone's speaker plays only SHRIEK and IRON, so never use WEIGHT alone. At most one STING in 6 s for a player.
- "At the ear" = an Attachment 1 stud beside the head.

**2.2 Dip and hush**
- DIP = the lantern goes out and comes back once. Never more than two dips in one fright.
- Own lantern: open `DreadController.out(seconds)` (today `outUntil` is a local there).
- A friend's lantern on my screen: `LanternShadeController.out(player, seconds)`. That module eases brightness every 0.3 s, so it must write 0 and the old value at once.
- HUSH = SoundGroups `TLK_Ambience` and `TLK_Place` to 0 in 0.5 s, back in 1.5 s to what they were.
- With `ScreenEdges.still()`: no jolt, and no dip shorter than 0.4 s.

**2.3 Rules for all eighteen**
- Nothing hurts, nothing can be bumped into, nothing takes the camera or the hands.
- No face comes nearer than 2 studs to the eyes. Nothing looks like the scene of `CaughtController`.
- Never the sound of the heart (it means a real hunter), never the hunters' own sounds unless it is really him.
- Not in the first 10 s of an area, in a fight, with a page open, while caught or fallen. Not with a hunter within 60 studs, except where he is the fright himself (1, 3, 4, 8, 10, 12).
- After each one: `Director.spent(now, 20)`.

**2.4 The pair event**
- `scripts\Server\World\FrightService.luau`. That folder because only the Forgotten Lands have it and the Loader boots it there. It chooses and tells, nothing more.
- Which two and which fright: a pure module, `scripts\Shared\Fear\Pairs.luau`, tested in `scripts\Tests\Fear.spec.luau`.
- Drawing: the planned `scripts\Client\Controllers\FrightController.luau`. Numbers: the planned `configs\Frights.luau`.
- A new name `FrightEvent` in `EVENT_NAMES` of `scripts\Shared\Net.luau`. Message: `{ name, at = workspace:GetServerTimeNow() + 0.4, friend, role, places }`. Both machines wait for `at`.
- The server looks 4 times a second. At least 75 s between two pair frights, the first not before 60 s. It remembers who has seen what, so that the roles change.

**2.5 Eyes without a body**
- `GlintController.eyes(at, gap, color)` gives `open, shut, off`. The controller already draws any part with tag `TLK_Glint` and attribute `Glint = "eyes"`. Opening, shutting and one ray for each pair are missing.
- Gap = the greater of 0.55 studs and 3% of the distance. Otherwise the two points run into one on a phone (at 34 studs a stud is only 7 pixels there).
- AMBER (206,160,84) are the wood's eyes: they blink (shut 0.12 s, every 2.5 to 6 s). PALE (206,210,178) are his: higher, and they never blink. Children will find that out and tell it.

**2.6 The Huntsman's new handles**
- `scripts\Server\World\Trial\Huntsman.luau`: `handle.place(at, toward)`, only if nobody has the old or the new place in view (clients show a jump over 12 studs at once). `handle.come(point, speed)`: straight, no pathfinder, only while nobody looks. Attribute `Pose`.
- `scripts\Server\Domain\HuntsmanBrain.luau`: `brain:gentle(nearest, seconds)`. For so long he takes nobody and stops at `nearest`.
- Mend F1, F2 and F3 of section 6 first. Without them 1, 3, 4, 10 and 12 look wrong.

**2.7 A small shelf** `ReplicatedStorage.TLK_Frights` (only for 14 and 16)
- Made at Init beside `layOutBodies` in `scripts\Server\World\EnemyService.luau`: `Forest.StagSkull` and `WorksKit.BellRope_Hemp` from `ServerStorage.Assets`, and a copy of `Decorations.Area3.Garden.Scarecrow`.
- Add it to `standBodies()` in `scripts\ReplicatedFirst\Loading.client.luau`, so that its pictures are loaded.

## 3. The frights

### 1. The horn behind you (wood) - sure 9
**Where.** The first of the three watch-fires to be lit: orchard (-96,-1268), camp (96,-1436) or Hollow (-266,-1436).
- He starts D = 9.5 + 2.4 x `brain:stalkSpeed()` studs from whoever holds E: 30, 33.5 or 37 with 0, 1, 2 fires burning.
- The way there lies within 54 degrees of straight behind the holder. There they cannot see him however they turn the head: the mark holds their look within 58 degrees, and the widest phone picture ends 62 degrees further on.
- The place has 2 studs free, ground within 4 studs of the holder's, and three rays side by side (middle, 1.8 to each side) free up to 3 studs behind the holder.
- Checked for 12 stands round each fire: 35 of 36 have such a lane at 30 studs, all 36 at 33.5 and 37.

**When.** `PromptButtonHoldBegan` of "Light it", on the server. He is not `Away` and holds nobody. Nobody has him or the new place in view.

**What happens** (the hold is 3 s)
- 0.0 HUSH for everybody within 40 studs of the fire. He is put at the place.
- 0.2, 0.8, 1.4, 2.0 his own step (`Sounds.Step` in `configs\Forest.luau`) at about 28, 23, 18, 13 studs. The true heart starts by itself (he is within 55) and quickens.
- 2.4 the last step. He stands 9.5 studs behind. Now there is only the heart.
- 3.0 the fire catches and he blows his horn. `hunter.setLit` does this today from wherever he is; now it comes from right behind the neck. Rumble "fright". No shriek: the horn is the sting.
- 3.5 you have turned. He stands there black, leaning, one hand out. The growing fire is 14 studs from him and lights him from the feet up over the next second.
- 3.0 to 8.0 "It is catching. Watch the trees." You have to keep your eyes on him. Who looks away finds him nearer and standing otherwise (4). At this first fire he is `gentle(4)` until it burns.
- 8.0 "It burns. He does not come into this light."

**Ends.** In the first moment when nobody looks he is gone (`Away`, 12 s).

**Again.** He is placed once for each fire, not for each hold. Who lets go and turns round finds him at 18 or 13 studs, and must turn their back on him again. Second fire: the hush comes, then nothing, and the eyes come instead (3). Third fire: the steps come, run the last ten studs, stop right behind, and nobody is there (sound only).

**Build.** The two hold events in `Trial\Forest.luau`, and 2.6. All sounds and the body exist.

**Not.** The hold is never broken off. After the first fire he may take somebody only by the rule on the board, and never in the 1.2 s after the hold.

**The friend beside** sees him plainly: two pale points and a black shape, nearer after every look away. As long as the friend looks, he stands. So they find out by themselves that one lights and one looks: "Don't stop, I've got him!"

**Low graphics / no sound.** Nothing of it depends on the graphics level. Without sound the heart is still felt in the hand and seen at the edges of the picture, and the horn is one hard shake.

### 2. "Behind you!" "No, behind YOU!" (Catacombs, two) - sure 9
**Where.** Anywhere in `Catacombs.isDark`. Two living players 6 to 11 studs apart, clear ray from head to head, floors within 2 studs, at least 3.6 studs free behind each.

**When.** For 1.2 s both look at each other (body look within 30 degrees) and both are slower than 8 studs a second.

**What happens** (T = server time, the same on both machines)
- T-0.4 the event arrives. Each machine takes a body: one `dead_buried` (white hair, long shirt), the other `dead_scullion`, so that they will quarrel about what it was.
- T 0.0 the place falls silent within 0.15 s. COLD. On both screens both lanterns sink and go out.
- T 0.15 to 0.6 black. BREATH at the left ear. Meanwhile each machine puts its body 1.7 studs behind the FRIEND and 0.8 to the roomier side, face to you: `Shades.put(s, at, myEyes, "undead_shambler", 4)`, arms out over his shoulders.
- T 0.6 both lanterns are back at once. Your friend looks at you, and right behind him it stands, a head taller. STING.
- T 0.6 to 1.5 `Shades.cry(s, 1, 1.2)`, and it moves 0.4 studs nearer to him.
- T 1.5 a dip of 0.12 s, and it is gone. The sounds come back.

**Ends.** `Shades.away` inside the dip. Neither of them ever had anything behind him.

**Again.** Once a run for each pair. In the next run: dark, breath, light, and nothing at all. They both spin round by themselves.

**Build.** 2.2, 2.4, and a page of drawing.

**Not.** If they run, their true steps may call the true Doctor. That is the game's own rule, not the fright's.

**The friend beside.** Each is the other's friend, and both shout the same words. A third player sees two people jump apart for no reason; on that screen no lantern went out.

**Low / no sound.** The friend's lantern is within 2 studs of the body and lights it, on Low too. Without sound: the dark, the body, the shake.

### 3. Watch the trees (wood) - sure 9
**Where.** Round the fire that has just caught, one place every 12 degrees. a = 0 is -z, clockwise seen from above; x = fx + r sin a, z = fz - r cos a. These are the farthest places with room and a free line from at least three quarters of the stands round the fire (r in studs, "-" = none):
- orchard: 34 34 34 34 34 34 24 30 28 30 34 32 34 34 34 34 34 34 34 24 26 24 28 34 34 34 32 34 34 34
- camp: 34 34 26 26 26 24 34 34 30 30 26 26 26 34 34 34 34 34 34 34 34 34 34 34 - - 28 30 32 32
- Hollow: 28 34 32 34 34 34 30 34 34 34 34 34 30 34 34 34 34 32 34 34 24 34 34 34 34 34 34 34 22 34

Ten of the camp's places lie up on the burners' mounds (y 18 to 24): eyes that look down on you.

**When.** The five seconds between "It is catching. Watch the trees." and "It burns." Today nothing happens in them. Whole at the second fire, or at the first if number 1 could not be played.

**What happens** (from the catching)
- 0.0 HUSH.
- 0.8 the first pair opens in 0.15 s, within 35 degrees of where the lighter looks. AMBER, with a TWIG at the place.
- 1.5, 2.0, 2.4, 2.7, 3.0 the next ones, all round. Then one every 0.2 s, up to 14 pairs at 4.4. Only six of them have a sound.
- Two thirds are 1.4 to 2.2 studs over the ground (something that crouches), one third 4.4 to 5.2 (something that stands). They blink, never together.
- 4.4 to 5.0 no more open. Only the fire is heard.
- 5.0 the fire roars (`Sounds.Catch`), and all shut within 0.1 s but one pair: PALE, 7.6 high, not blinking. That is really him, put there meanwhile where nobody looked.
- The two or three dead of this fire rise as they do today. A pair stood at every Rise mark within 36 studs, so some of the eyes were real.

**Ends.** The unseen parts are removed.

**Again.** Played at a second fire, the first pairs open BEHIND the lighter, 14 to 22 studs off, and up to three of them are 4 studs nearer after each look away. At the third fire: four seconds of nothing, then one pair only, his, on the way out. Orchard (-88,-1287), camp (74,-1435), Hollow (-265,-1414), all 20 to 22 studs from the fire. The last two are seen from every stand round it, the orchard's from at least 7 of 8. The party has to go past him, looking at him.

**Build.** 2.5, and one event with places and times.

**Not.** No pair comes nearer than 14 studs, and none becomes a body before anybody's eyes.

**The friend beside** sees the same pairs in the same places. They count aloud together.

**Low / no sound.** Points on the screen do not depend on graphics. Without sound it loses almost nothing.

### 4. Nearer, and otherwise (wood) - sure 9
**Where and when.** Every time somebody looks at the Huntsman. Nobody is meant to see him walk, so he can always be drawn in a new still. The server writes `Pose` only while nobody looks, by his distance to the one he goes for. The numbers are first values for `ZombieMotion`'s style table:

| Distance | How he stands | Start with |
|---|---|---|
| over 30 | upright, square to you, like a post | pitch 2, crouch 0.05 |
| 30 to 20, a trunk 1.1 thick or more within 3 studs | half behind it: one eye | the same, moved half behind |
| 30 to 20 otherwise | the head laid on the shoulder | headTilt 26 |
| 20 to 13 | leaning, one arm out, one foot lifted | pitch 18, crouch 0.3, hl {62, 2, 24} |
| 13 to 8 | bent from the hips, the skull at YOUR eye height (4.7) | pitch 60, crouch 0.8 to 1.2 |
| under 8 | both hands beside your face | the strike of `ATTACKS.seize`, held |
| once a run, at 20 to 30 | his back to you: no eyes | turned round |
| once a run, after he was under 20 | nobody there | `Away`, 8 s |

**What happens in one look**
- 0.00 he comes into the picture, and your own machine stops his pose AND his place at once (F3).
- The sound goes by distance. Over 24 studs: the place only falls silent for 1 s. From 24 to 12: SOFT STING. Under 12: STING. Only if he is at least 5 studs nearer than when you last saw him.
- As long as you look, nothing moves, not even his cloth.

**Ends** when you look away.

**Again.** All the time, never the same still twice running.

**Build.** A table `Huntsman.Stills` in `configs\Forest.luau`. In `ZombieAnimController`: pose him once in the still when `Frozen` comes or when he enters the own view. Move `HuntsmanBrain.inView` to a shared module, so that the client can ask the same question.

**Not.** Speeds, reach and the guttering of the lantern stay as they are.

**The friend beside** sees the same still in the same place, because the server chose it.

**Low / no sound.** His points tell the still. How high they are can be read at 42 studs even on a phone, the tilt and the single eye from about 25. No sound is needed.

### 5. It looks in (Catacombs, two) - sure 8
**Where.** The five holes (middle of the passage, way in): (12,-769.4) north, (76,-786.8) south, (-52,-802.5) south, (58,-872) east, (-20,-886.3) south.

**When.** One player is inside and has opened the chest, or has been inside for 6 s. The friend stands outside within 10 studs of the hole.

**What happens** (only on the screen of the one inside)
- Two STEPs @1.35, 0.4 outside. The fright waits until he looks at the opening (within 30 degrees); after 8 s it is dropped.
- 0.0 he sees his friend's legs in the passage and beside them, 2.5 studs off, two more: bare feet, a long shirt (`dead_buried`). They stand still.
- 1.0 it bends down for 0.9 s: pitch from 10 to 64, crouch from 0.1 to 1.9. White hair first, then the face under the lintel (4.5 to 4.7 free). It keeps looking at him.
- 1.9 it looks in. One second of nothing. Then the head tilts 20 degrees.
- 3.0 DIP of 0.5 s. In the dark three STEPs @1.4, 0.7, each 0.12 s after the last, at 8, 5 and 3 studs, and BREATH. Rumble at the last.
- 3.5 light. Nobody. No sting: the steps were the fright.

**Ends.** `Shades.away` in the dark.

**Again.** Once a run for each pair, then with the roles changed. Second kind: the legs walk away, and 2 s later the face is there at once (0.2 s) at the other side of the opening, with a STING.

**Build.** `Shades.bend(s, pitch, crouch, seconds)`. After `put`, give the shade its own copy of the style (`s.motion.style = table.clone(s.motion.style)`): these numbers are read every frame. Add a `Shades.glow` at its feet, range 5, brightness 0.5, cold.

**Not.** The way out is never closed. It has no body to bump into.

**The friend beside** stands right next to it and sees nothing. He hears one BREATH beside him, his lantern sinks to 60% for 0.4 s, and his friend screams out of the hole: "THERE'S SOMEONE NEXT TO YOU!"

**Low / no sound.** Legs and face stay. The three steps become three shakes. It is less sure than the others because this bending has never been seen on a body.

### 6. The face beside the lever (Catacombs, two) - sure 8.5
**Where.** Beside lever 1: (-41.0,-64.2,-761.0) looking east. Lever 2: (-14.8,-64.2,-839.8) looking west. Lever 3: (55.8,-65,-906.3) looking north. For the third time, behind the watcher: at lever 1 (-15.0,-64.2,-763.0) west, at lever 2 (-40.9,-64.2,-844.0) east.

**When.** One holds the lever (`PromptButtonHoldBegan`). The friend stands 6 to 18 studs from the spot, clear line, looking within 35 degrees of it.

**What happens** (only on the friend's screen)
- 0.0 two eyes open in the stone beside the puller's head, in 0.25 s. They look at the PULLER (`WallFace.gazeAt`). SCRAPE, which the puller hears too, close to his ear.
- 0.5 to 1.7 the grin spreads.
- 1.7 to 2.3 slowly the eyes turn from him to YOU.
- 2.6 the jaw falls in 0.18 s. STING out of the wall.
- 3.2 shut in 0.12 s. A little dust, 12 grains. Bare wall.

**Ends.** `WallFace.hide`.

**Again.** At every lever, with the roles changed. Second time it is already open when you look. Third time nothing is beside the puller: it opens behind the watcher, and the puller, turning round, is the one who sees it.

**Build.** The pair event, and nothing more: the face is made.

**Not.** The hold at the lever is not touched.

**The friend beside** (the puller) sees bare stone. "There was a FACE next to you!" "There's nothing there."

**Low / no sound.** Eyes and teeth shine by themselves, so it is the same everywhere. Whole without sound. The developer has said that the faces were what frightened most.

### 7. The third lantern (wood, better with two) - sure 8
**Where.** Two lines on which nothing stands in its way:
- Beside the way from the middle to the orchard, 26 studs south of it: (-6,-1354) to (-66,-1330). Seen from 91% of the way.
- Beside the way from the camp to the junction, 26 studs north of it: (90,-1405) to (24,-1421). Seen from 93%.

**When.** After the first fire. Somebody walks there faster than 6 studs a second for 2 s, with a friend within 40 studs. Once.

**What happens** (the same for all, by one event)
- 0.0 level with you a lantern goes through the trees, 2.6 over the ground, swinging like one that is carried. A man's shape carries it (`living_man`). It is as fast as you, half a second late, and hidden now and then by trunks.
- There are no names over heads in this place (`NametagService`), so each thinks it is the other: "Is that you?" "I'm HERE."
- You stop: 0.7 s later it stops.
- When somebody has looked at it for 1.2 s in all, it turns to you (0.8 s). One second of nothing.
- It comes, 6 rising to 13 studs a second, along a lane free 1.3 to each side, the light swinging wildly. STEP @1.1, 0.5 every 0.28 s.
- At 14 studs the light goes out. Four more steps run on to 5 studs and stop. 1.5 s of silence.
- It burns again 6 studs BEHIND whoever looked at it longest: on the ground, nobody holding it, the handle swinging (SQUEAL). 0.6 s. SOFT STING. Out.

**Ends.** Everything is removed in the dark.

**Again.** Once a run. In another run it does not come. It goes out, and three more burn farther in, then none.

**Build.** A clone of the own `HeldLantern` with exactly the light a friend's has on this screen, a shade that carries it, the pace. If friends' lanterns are later drawn as points in the wood, this one must be too.

**Not.** Never a friend's shape or face (that belongs to area 2). The body never comes nearer than 14 studs.

**The friend beside** sees the same. That is the whole point. Alone it still works, without the quarrel.

**Low / no sound.** A moving light is what reads best on a small screen. Without sound the steps are lost, but the light behind you falls on the trunks before you.

### 8. Between the two of you (Catacombs, two) - sure 8
**Where and when.** The REAL Doctor stands in `Search` (5 s) and two or more silent players are within 12 studs of him, none nearer than 3.2.

**What happens**
- 0.4 to 1.2 he turns to the nearer one.
- 1.2 to 2.0 he bends until the beak is at that player's face height, about 2 studs from it when they stand 4 studs away.
- 2.0 to 2.6 he listens. BREATH @0.6, 0.3 from the beak.
- 2.6 to 4.4 he straightens, turns to the other, and bends to him.
- 4.4 to 5.0 up, and he goes.
- In the hunt he has only 2.5 s: one of them, the nearer.

**Ends.** He goes back to his round.

**Again.** Every time he listens beside two; from the third time every other time. Now and then he turns his BACK to both and just stands there.

**Build.** In `scripts\Server\World\Trial\Doctor.luau` the last branch of the tick (`setVisual("Idle", 0)`): while the state is `Search`, turn him with `turned()` and write an attribute `Bend` from 0 to 1. `ZombieAnimController` lays it on pitch (to 50) and crouch (to 0.5).

**Not.** His feet do not move, and `KillReach` 2.4 is measured from there, so it takes nobody whom he would not have taken anyway. Voices do not call him, steps do.

**The friend beside** sees the beak in his friend's face and must not take one step to help. Both stand like stone, trying not to laugh.

**Low / no sound.** The same.

### 9. The one who walks last (Catacombs, two) - sure 8
**Where.** Straight passages with 24 studs in view and 8 free behind the second player. The long ones are z about -854, -773, -802 and -788.

**When.** B has walked 5 to 12 studs behind A, the same way, for 3 s. A looks round at B.

**What happens**
- 0.0 there are three of them. 3.2 studs behind B, in step with him, goes a white-haired one, a head taller (`dead_buried`, variant 3), and looks at A. No sound. It takes 0.8 s to understand that this is one too many.
- 0.8 its hand comes up to B's shoulder (`Shades.act(s, "grab", 0.6)`).
- 1.3 A: STING. B, on his own screen: a push from behind (`ViewController.kick`, 0.25 studs, 0.15 s), BREATH at the ear, Rumble 0.7.
- 1.3 to 1.5 on both screens B's lantern goes out for 0.2 s. It is gone.

**Ends** inside that dip. B turns round: an empty passage.

**Again.** Later in the run with the roles changed. Third kind: behind B there is nobody; when A turns forward again it walks 9 studs AHEAD of him, back turned, and goes out of the light in 1.5 s.

**Build.** The pair event only.

**Not.** The push moves the picture, not the body.

**The friend beside.** B sees only A's face turned to him, and feels a hand.

**Low / no sound.** It wants the faint `Shades.glow` as in 5. The push and the shake carry it without sound.

### 10. The last road (wood) - sure 8
**Where.** From the junction (-30,-1392) by (-96,-1440) to the gate (-153,-1480), 160 studs. On this road one who stands 22 or 32 studs behind you is seen in a free line from every point I tried, one every 12 studs.

**When.** Three fires burn and the hindmost living player passes (-50,-1407) toward the gate. Once a run.

**What happens**
- 0.0 BRANCH, 34 studs behind. He stands there, on the middle of the road. One word on the screen: "Run."
- From then on AMBER eyes open along both sides as the first runner comes within 22 studs, and shut when he has passed. Left: (-45,-1392) (-60,-1403) (-74,-1413) (-89,-1424) (-102,-1433) (-119,-1439) (-135,-1446) (-152,-1452). Right: (-44,-1414) (-59,-1424) (-73,-1435) (-88,-1445) (-106,-1454) (-123,-1460) (-140,-1467). They show the way to the gate.
- His own steps every 0.45 s, a BRANCH each at 26, 20 and 14 studs behind you.
- He goes 13 studs a second, you walk 16 and run 24, so he would fall back. Whenever he is more than 30 behind and nobody looks, he is put 22 behind. Never nearer than that by putting.
- At the gate (z -1478) steps, eyes and branches stop in one moment. Who looks back sees him at the edge of the wood (z -1461), two pale points.

**Ends.** He is taken away as today, when the wood has been empty for 10 s.

**Again.** Once a run. Who goes back in finds only the wood.

**Build.** 2.5, 2.6, and a loop in `Trial\Huntsman.luau` that lives on after the task is done (he already does).

**Not.** While it lasts he takes only somebody who has stood still for more than 1.5 s. Who walks gets away.

**The friend beside** has the same. Whoever looks back holds him for all: "I'll look, you run!"

**Low / no sound.** Two rows of points and one word: all of it stays.

### 11. Edwin's lantern (wood; one player sees it) - sure 8
**Where.** The slate at the burners' hut, mark `Page6` (86,3.2,-1450). From the reader's head choose one way between 102 and 198 degrees (0 = -z, clockwise), in steps of 6, on which the places 41, 29, 19 and 11 studs off, and one 5.5 studs behind him, are free and in clear view. 8 of the 10 stands round the slate have one, mostly toward (90,-1410) or (125,-1437). No such way: no fright.

**When.** He has closed the page: "I see his lantern from here. It has not moved in three nights."

**What happens**
- 0.5 far in the wood a lantern burns on the ground, 41 studs off. It does not move.
- Each time his look leaves it for 0.6 s it is nearer: 29, 19 (SQUEAL when he looks back), 11 (its handle still swings; the place has gone silent).
- After the next look away it stands 5.5 studs BEHIND him. He sees its light grow on the trunks before him, for 0.8 s.
- He turns: it goes out in the moment it comes into the picture, and his own lantern too, for 0.5 s. BREATH at the ear. Light. Nobody. SOFT STING.

**Ends.** Nothing is left but the slate.

**Again.** Once a run. If he reads the slate again, its last line is another: "It is at my door."

**Build.** A clone of the own `HeldLantern`, `DocumentController.isOpen()` (so that the end of reading is noticed), a second last line in `configs\Forest.luau`.

**Not.** It never comes nearer than 5.5 studs and never takes his way.

**The friend beside** sees nothing. "What lantern? There is no lantern."

**Low / no sound.** A light that comes nearer: whole in both.

### 12. The shadow on the board (wood; the first meeting) - sure 8
**Where.** The gamekeepers' board (114.5,7,-1266). Whoever reads it stands on its south side with his back to the wood. His place is the first of (114,-1286) (118,-1284) (108,-1284) (120,-1284) (104,-1284) in a free line from the reader's head. All 29 stands I tried have one, 13 to 19 studs off.

**When.** The first reading in a run. When the page opens, the server puts him there. He does not stir until somebody has looked at him.

**What happens** (from the closing of the page)
- 0.3 the moon comes out behind the reader: `Shades.glow` 8 studs behind and 9 up, (150,165,200), range 16, up in 0.5 s. The board turns pale, and on it lies a shadow with antlers, 4.6 studs wide, slowly growing. HUSH.
- 1.6 BRANCH, soft (0.3), behind him.
- 1.9 the moon goes, and the shadow with it.
- He turns: two pale points, 7.6 high, about 15 studs off. SOFT STING. Now the game says what it already says: "He only moves when you look away."
- For 12 s he is `gentle(9)`: he walks when nobody looks but takes nobody. They try the rule with their own eyes: look, look away, look.

**Ends.** Then he is gone for 12 s.

**Again.** Once a run. For those who walk past the board, and that will be most: when they pass (116,-1300) unmet, a BRANCH breaks behind them. He stands on the way they came, at (143,-1262), black before the fire of the gate camp (136,-1238). He is seen there in a free line from the next 50 studs of the way.

**Build.** 2.6. The shadow is a flattened black clone of the `Antlers` mesh of `dead_huntsman`, 0.1 before the board. No upload, no shelf.

**Not.** In these first seconds he cannot take anybody.

**The friend beside** is not reading, and sees two points standing behind the reader. "Don't turn round."

**Low / no sound.** The shadow is a thing, not a cast shadow: the same on Low. Without sound nothing important is lost.

### 13. The lid knows your name (Catacombs, two) - sure 8
**Where.** The four lids with scratched words. The best is "HELP M-" near (-4,-848). Others: "SHH" (6.4,-806.5), "DO NOT RU-" (-73,-804). In the folder `Area4.Catacombs.Words` each is a part with a `TextLabel`.

**When.** The second time somebody comes by. The word is changed on each machine by itself while it is more than 30 studs away.

**What happens**
- From 14 studs: SCRATCH on the wood, four strokes, 0.3 s apart.
- When your light reaches the lid (9 studs, look within 25 degrees) it stops in the middle of a stroke. You read "HELP " and your FRIEND's display name in capitals, broken off after 8 letters like the others. On the friend's screen it is YOUR name.
- When both have read it, or after 4 s: three KNOCKs from inside, 0.5 s apart. The lid shakes one degree each time.

**Ends.** When nobody is within 30 studs the old word stands there again. "It said my name!" "It says HELP M-."

**Again.** Later on "SHH": the last thing you yourself typed in the chat, in capitals, only on your own screen (`TextChatService.MessageReceived`). If you typed nothing: your own name.

**Build.** A few lines in `FrightController`. No server.

**Not.** It never shows one player's typed words to another, and only the name that Roblox shows anyway.

**The friend beside** reads another name than you do, and that starts the quarrel.

**Low / no sound.** Whole.

### 14. The skull (wood) - sure 7.5
**Where.** Five places where two trunks can hold a rope over the way: (0,-1337), (65,-1341), (-262,-1337), (-265,-1416), (-76,-1426).

**When.** Somebody walks toward it, 12 studs a second or more, after a HUSH of 3 s (`Director`, size "big").

**What happens** (the same for all within 30 studs)
- 0.0 ROPE runs overhead.
- 0.0 to 0.22 a stag's skull (`Forest.StagSkull`, 0.7 of its size) falls from 17 studs to eye height, 3.6 studs before the first one's eyes and 0.6 to the right of the middle.
- 0.22 the rope holds: KNOCK, SHRIEK at 0.45, Rumble, small jolt. It bounces 0.4 studs.
- 0.22 to 1.6 it swings, 18 degrees each way, turning.
- 1.6 to 2.1 three pulls, and it is hauled up out of sight. A few leaves come down.

**Ends.** Removed up in the dark.

**Again.** Once a run, and the second time turned round: an empty rope already swings over the way. You stop and look up. Nothing. You go on, and 5 studs later it falls BEHIND you.

**Build.** The shelf (2.7), a fall and a swing in code.

**Not.** You can walk through it. No neck, no rope round anything but the skull.

**The friend beside** gets the same shock from his own place, and then you both laugh.

**Low / no sound.** On Low the bone looks smoother. Without sound: the sight and the shake.

### 15. Legs (wood) - sure 7.5
**Where.** The fallen trunk in the Hollow, x -225 to -267, z -1297 to -1309, 6.5 thick. Its under side is 3.2 studs over the mud at the east end and 4.2 at x -258. You walk along its north side and round its west end (-269,-1306).

**When.** The first time, walking along the trunk within 10 studs of it, nobody on its south side.

**What happens** (the same for all on the north side)
- 0.0 under the trunk, on the far side (z -1311), two bare legs and the hem of a shirt. The wood hides the rest. A faint cold light at their feet (range 5, brightness 0.5).
- They walk as you walk, 0.3 s late, STEP @1.3, 0.4. You stop: they stop, and the toes turn to you.
- You come round the end: nobody.
- 0.8 s later KNOCK on the trunk. You look back: now they stand on the side where you have just been. One second.
- Then, without a step, they go UP, out of sight, in 0.5 s. Dust trickles from the bark. KNOCK, on top.

**Ends.** `Shades.away` above the trunk.

**Again.** On the way back, once: a face looks down over the edge of the trunk for 0.7 s.

**Build.** `Shades.go` with points along z -1311, and the lift.

**Not.** Nothing comes down.

**The friend beside** sees the same legs. "Whose feet are those?"

**Low / no sound.** Feet under a beam can be read at any size and on Low. Without sound it is still good.

### 16. The scarecrow knows (wood) - sure 7.5
**Where.** The orchard, (-108,-1264), 12.6 studs from the fire (the fire's mark and twelve studs west; at the old place it stood behind the iron basket). Seen from the way in, from the gap in the wall and from every side of the fire I tried.

**When.** As long as the orchard's fire does not burn.

**What happens**
- It stands on its pole with its arms out, lit from below by the candle at the foot of the fire. It never leaves the place.
- Its HEAD turns only while you do not look, so you never see it turn. If the Huntsman is within 70 studs, it looks at HIM. If not, on each screen it looks at the OTHER player. "It's looking at you." "No, at YOU."
- Once it turns before your eyes: at 1.2 s of your hold at this fire, while he comes up behind you (1). In 0.6 s it turns from you to something over your shoulder, with ROPE @0.9, 0.3.
- 1 s after the fire burns its head falls off, KNOCK @0.55, and rolls 3 studs. The laugh after the fright.

**Ends.** When everybody is 60 studs away, pole and coat are gone. The head lies there still, face to the gap in the wall.

**Again.** Once a run. What changes is what it knows: sooner or later somebody finds out that it looks at HIM, and that is a secret worth telling.

**Build.** The copy (2.7), and the turn of one part on each client.

**Not.** It does not walk, so it does not blur his rule. Without it nobody misses anything they need.

**The friend beside** sees it look at you.

**Low / no sound.** Whole.

### 17. One step too many (wood) - sure 7
**Where.** The mud of the Hollow, (-263,-1310) to (-266,-1430).

**When.** Somebody alone, or the hindmost, has walked there for 2 s.

**What happens**
- With each of your steps another comes 0.12 s later, 9 studs behind you (STEP @1.2, 0.35), eight to ten times. You are not sure.
- You stop: it takes ONE more.
- You go on: 6 studs behind, 0.2 s late. You stop: two more.
- The third time it does not stop. It runs, a step every 0.16 s @1.4, 0.5 rising to 0.8, passes your right shoulder at 2.6 studs with a WHOOSH, and stops 15 studs ahead.
- While it passes, prints of bare feet appear before you in the mud, one after the other, 2.6 studs apart, twelve in all. The last two stand side by side, toes toward YOU.
- 2.5 s, then they sink away.

**Ends.** Flat mud.

**Again.** Once a run. Another time the prints are already there. They come toward you and end one stride before your feet.

**Build.** `BodyAnimController.onStep` keeps one listener only and `AudioController` has it: make it a list. The prints are flattened dark balls.

**Not.** There is no body at all.

**The friend beside** hears nothing, but sees the prints come.

**Low / no sound.** Without sound the first half is lost. The prints are there for exactly that.

### 18. The tree that turns its head (wood) - sure 6.5
**Where.** Thick trunks 6 to 9 studs beside the way: (117.3,-1290.1) (61.0,-1347.9) (44.0,-1328.5) (15.0,-1338.3) (-7.9,-1336.7) (38.2,-1450.6) (130.2,-1270.8).

**When.** You come along the way and look elsewhere (`Director`, size "mid").

**What happens**
- A burned one (`dead_burned`), black on black bark, stands with its back to the trunk, about 6 studs from your shoulder. It does not move, and nobody notices it.
- As you pass it, its head goes with you (`s.looks`). ROPE @0.9, 0.25: dry wood.
- If you look, it looks back. No sting. When you look away and back, there is a trunk.
- If you do not look: one STEP @1.1 behind you.

**Ends.** `Shades.away` while you look elsewhere.

**Again.** Two or three times at other trunks. Once there are two of them.

**Build.** Nothing but a rule for the place.

**Not.** It never leaves the tree.

**The friend beside** sees a tree. "That tree had a face."

**Low / no sound.** On Low it shows a little more. Without the creak many will walk past. That is why it stands last, but whoever has seen it trusts no tree again.

## 4. How one visit fits together
- **Wood.** Way in: 12. First fire: 1. Second: 3, whole. Third: 3 with his eyes alone, then 10. 4 whenever he is seen. 7 once, after the first fire. 16 stands there from the start. Of 11, 14, 15, 17, 18 the server draws three at the start, so the next run is not the same. At least 45 s between two of them.
- **Catacombs.** 6 at the first lever. 5 at the first hole. 2 at the first long halt after that. 9 on the long way to the gate hall. 13 on the second passing. 8 whenever the Doctor listens beside two.

## 5. If only three could be built
1. First: the Huntsman who comes while your hands are full (1), together with his stills (4).
2. All the fear of the wood stands on him, and today a newcomer has him in the picture for one or two seconds in all.
3. It needs no new picture, sound or body: place him, walk him down a straight lane, stop him at once, a few stills, three faults mended.
4. It happens in every run, alone too, and it makes friends need each other: one lights, one looks.
5. Second: the pair event, with "Behind you!" (2) as its first use.
6. Two friends who see different things frighten each other without any more work of ours, and that is what they tell at school.
7. Once it stands, 5, 6 and 9 cost little more, and 6 brings back the faces the developer missed.
8. Third: the eyes (3).
9. The game already says "Watch the trees" and then nothing comes. Points of light work on the worst phone, on Low and without sound, and the same piece carries the last road (10).
10. With these three, every fire, every lever and every meeting of two friends has its own fright. After them take the cheap ones: 13, 16, 12.

## 6. Found on the way (read in the code, not tried)
- **F1. His rule is narrower than the picture.** `See.HalfAngle` in `configs\Forest.luau` is 50 degrees. The view is 80 degrees high (`configs\View.luau`), so half the picture is 56 degrees wide on a monitor and 61 to 62 on a phone. In the outer fifth of each half (monitor), or outer third (phone), he is on the screen and walks. 62 mends it. The cases I read in `scripts\Tests\Forest.spec.luau` still hold with it.
- **F2. He can lock himself in.** `stepToward` in `Trial\Huntsman.luau` refuses every step that ends within 17 studs of a burning fire. If a fire begins to burn while he is well inside that ring, he can never walk out, and stands there for the rest of the run. Refuse only steps that go deeper in.
- **F3. A frozen Huntsman still slides.** `ZombieAnimController` stops his pose on `Frozen`, but `smooth()` goes on moving his place, and the server's word comes about 0.25 s late. `hold()` too holds only the pose.
- **F4. The board says "four fires".** The carved words in `tools\DressGarth.luau` (line 705) and `tools\BuildForest.luau` (line 993) say it; there are three.
- **F5. The board is read from behind.** Its words are cut on the north face, but the E mark is on the south side and the board blocks the ray from the north. Whoever stands before the words gets no E.

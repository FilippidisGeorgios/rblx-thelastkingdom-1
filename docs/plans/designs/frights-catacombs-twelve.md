<!-- Written 2026-12-30 by reading the code and the saved place; numbers marked [R] are reckoned, [M] measured. What was built of it, and how: docs/systems/Fear.md. -->

# THE FEAR DIRECTOR AND TWELVE FRIGHTS FOR THE CATACOMBS

Read-only work: nothing in the repository was changed, and I used no Studio and no web. **Nothing here has been seen or heard in the game yet.**

- Root of every path: ``
- Written against commit 4f3d029 and your uncommitted `scripts\Shared\Fear\*`, as they stood about 02:40 on 2026-12-30.
- [M] = measured in the saved place or read in the code. [R] = reckoned with a small script. [S] = supposed.
- "Up" = studs over the floor (floor y = -70). South is -z. A sound is written: id @speed, volume, where it starts, where it is cut.

## 0. In short

1. Your `Director`, `Sense`, `Shades` and `WallFace` are the right base. Still missing: `configs\Frights.luau`, `FrightController`, and the small additions in 1.2 and 1.10.
2. **Give the frights two sources.** What can happen anywhere belongs to the Director's clock. What needs a place (a far wall, a page, a chest, a coffin) is asked once, when that place comes before the player. Left to the clock, the faces the developer asked for by name come 0.7 times a visit [R]. Asked by place: about 1.4, up to 4.
3. With the numbers below, ten minutes hold about 10 small, 4 to 5 middling and 3 big frights [R]. That is one thing every 29 s on average, but nine gaps in ten lie anywhere between 5 and 76 s.
4. **Put two things right first (part 4).** A hush that lowers the sound group `TLK_Place` silences the Doctor's own steps. The lantern near the Doctor already flickers more than three times a second.
5. If only three things can be built: part 3.

## 1. THE FEAR DIRECTOR

### 1.1 One visit

| When | What comes |
|---|---|
| 0 to 40 s | nothing; the dark does it alone |
| 40 to 150 s | small things, the first face far off, no big one from the clock before 90 s |
| first lever | the skulls (fright 5), if it is the lever in the bones |
| from 150 s | all the big ones; a page or a small room may hold a card |
| after the second lever | the dread fills a quarter quicker |
| third lever and the hunt | nothing false at all: he is the fright |
| the last way, after the gate | one last card, or nothing |

### 1.2 Two sources

- **The clock:** your `Director.update`, as it is.
- **The places:** each is asked once a visit through a new `offer`.
- **The cards:** three places dealt when the player comes down. While an unplayed card lies in the hall where they stand, the clock gives only small ones (`self.held`).

Additions to `Director.luau`:

```lua
-- allowed(): kinds of weight 0 belong to the places (else anyOf() starts a hush for them)
if kind.weight <= 0 then return false end
-- where a hush begins: one in five ends in nothing, on purpose
self.coming = { at = .., till = .., asked = false, calm = false, empty = self.random() < rules.Empty }
-- first thing once now >= coming.at
if coming.empty then
	self.coming = nil
	self.dread *= rules.EmptyLeft
	self.restUntil = now + between(self, rules.Rest.small)
	return { calm = true }
end
-- spent(): something real leaves half of it, never less than Spare (today it leaves nothing)
self.dread = math.max(rules.Spare, self.dread * 0.5)
-- A place has come before the player. (after() sets self.any = now, and self.loud = now for mid and big.)
function Director.offer(self, name, now, busy, chance): boolean
	local kind, rules = self.kinds[name], self.rules
	if busy or self.coming or (kind.most and (self.count[name] or 0) >= kind.most) then return false end
	if now - self.began < (kind.from or rules.Quiet) then return false end
	if kind.size == "small" then
		if now - self.any < 5 then return false end
	elseif now - self.loud < (if chance >= 1 then 12 else rules.Gap) then
		return false
	end
	return self.random() < chance
end
```

### 1.3 Numbers for `configs\Frights.luau`

```lua
Rules = {
	Quiet = 40, Fill = 110, Alone = 1.5, Slow = 1.25,
	Need = { small = 0.05, mid = 0.3, big = 0.7 }, Lean = { mid = 0.3, big = 0.45 },
	Left = { small = 1, mid = 0.6, big = 0.1 },
	Rest = { small = { 4, 13 }, mid = { 14, 36 }, big = { 30, 70 } },
	Hush = { 2.5, 6.5 }, Wait = 9, Late = 0.35, LateBy = { 1.6, 4.5 }, Stale = 0.45,
	Empty = 0.2, EmptyLeft = 0.8, Spare = 0.35, Gap = 25, Stir = 0.06, -- Stir: at every lever, chest, page
}
```

1000 made-up visits of ten minutes, ported from your Director [R]:

| | small | mid | big | first big |
|---|---|---|---|---|
| first visit, alone | 9.8 (6 to 14) | 4.8 (3 to 7) | 3.3 (2 to 4) | 207 s |
| later visit, alone | 10.1 | 4.4 | 3.1 | 208 s |
| with others | 12.8 | 5.0 | 2.3 (1 to 4) | 243 s |

**Do not take the numbers of `Fear.spec` into the game.** In the same model they give two friends together no big fright in any of 600 visits, because each visit of the Doctor empties the dread. The model has him near for 18 to 40 s out of every 63 to 140 s; that rhythm is my guess from `Doctor.Pull`.

### 1.4 When nothing may happen (`busy`)

| What | How this screen knows |
|---|---|
| The Doctor is within 60 studs along the passages, or 24 straight. For big ones, steps, the runner and the strange lantern: 80 along the passages | count cells x 16 on `Config.get("CatacombsMaze")`, twice a second (simpler: 43 and 62 straight) |
| The hunt, until 20 s after it ends | third lever |
| A fight: a dead one awake within 22 studs, a blow given or taken in the last 6 s | tag `TLK_Undead`, HitFeel |
| A hand on a lever, rope or chest, and 1 s after | `ProximityPromptService.PromptButtonHoldBegan / HoldEnded` |
| Reading, map, pack, settings, chat, Roblox menu | `ViewController.isFree()`, `PlayerGui.DocumentUi.Enabled`, a focused text box, `GuiService.MenuIsOpen` |
| Caught, fallen, watching a friend, a scene | `Caught`, `ViewController.watching()`, `ScenePose`, camera not Custom |
| On a stair, or bent under the beam of a small room | place |
| The game window lost focus, or came back less than 14 s ago | `WindowFocusReleased` |
| No key for 40 s: small ones only. Under 22 pictures a second: sounds only | |

Busy also stops a fright that is running: bodies away, flame back in 0.3 s, sounds gone in 0.2 s. **The real one always wins.** A hiding place stays one: if the heart was felt in the 60 s before the player crept into a small room, no card is played there.

**Peace after something real** (`spent`): 12 to 30 s after a strong heart has gone, 10 to 20 s after a fight, 45 s after being lifted up, 30 s after a friend fell near.

### 1.5 Which one

```lua
Kinds = { -- THE CLOCK
	steps = { size = "small", weight = 4, most = 5, needs = { walks = 3, behind = 10, friend = false, far = 80, hears = true } },
	scratch = { size = "small", weight = 2, needs = { walls = { most = 6 }, hears = true } },
	stone = { size = "small", weight = 1.5, needs = { hears = true } },
	step = { size = "small", weight = 1.5, needs = { behind = 10, hears = true } },
	cold = { size = "small", weight = 1.5 },
	hinge = { size = "small", weight = 1, needs = { hears = true } },
	chain = { size = "small", weight = 1, needs = { hears = true } },
	grains = { size = "small", weight = 1, needs = { slow = true } },
	breath = { size = "small", weight = 1, most = 2, needs = { still = 2, hears = true } },
	hum = { size = "small", weight = 0.6, most = 1, from = 180, needs = { hears = true } },
	wall = { size = "mid", weight = 3, most = 2, needs = { slow = true, walls = { most = 8 } } },
	hand = { size = "mid", weight = 2, most = 3, needs = { walks = 1, ahead = 6, earth = true } },
	lantern = { size = "mid", weight = 1.5, most = 1, from = 120, needs = { ahead = 40, levers = { most = 2 }, couldBe = false, far = 80 } },
	dark = { size = "big", weight = 3, most = 2, from = 150, needs = { ahead = 6, friend = false, hall = false, far = 80 } },
	runs = { size = "big", weight = 2, most = 2, from = 120, needs = { ahead = 34, behind = 12, wide = 4, friend = false, far = 80 } },
	gape = { size = "big", weight = 2, most = 1, from = 90, needs = { slow = true, walls = { most = 8 }, seenWall = true, far = 80 } },
	-- THE PLACES, asked with `offer`; chance: face .5 on a first visit, then .4; shape .25; crossing .3; knock, coffin .35
	face = { size = "mid", weight = 0, most = 4 }, shape = { size = "mid", weight = 0, most = 1 }, coffin = { size = "mid", weight = 0, most = 1 },
	crossing = { size = "small", weight = 0, most = 4 }, knock = { size = "small", weight = 0, most = 3 },
	-- THE CARDS (chance 1 when dealt)
	turn = { size = "big", weight = 0, most = 1 }, room = { size = "big", weight = 0, most = 1 },
	skulls = { size = "mid", weight = 0, most = 1 }, last = { size = "mid", weight = 0, most = 1 },
}
```

**Facts, five times a second**
- `alone`: nobody within 24. `friend`: somebody within 14.
- `walks`, `still`: seconds. `slow`: under 3 studs/s, or crouching.
- `ahead`, `behind`, `walls`: from `Sense.around`. `wide`: the larger of its `left` and `side`.
- `earth`: the floor 3.5 ahead is terrain. `hall`: inside one of the halls. `levers`: how many are pulled.
- `far`: the Doctor's way in studs (999 if there is none). `hears`: volume over 0.
- `couldBe`: a friend is below the ground more than 24 away. `seenWall`: fright 7 has come once.

**Dealing the cards.** `turn` and `skulls`: sure on the first visit, 3 in 5 later. `room`: 3 in 5. `last`, at the foot of the way up: nothing (half), the face at (-116.6, -64.2, -927.7) when they look back (a quarter), steps that follow and stop (a quarter). A card that could not play waits for the next page or chest.

### 1.6 The small nothings

| Name | What | Sound | From |
|---|---|---|---|
| scratch | three strokes inside the wall, sometimes one more 2 s later | 83537427476660 @1.6-2.0, 0.25 | nearer wall, 1 to 3 studs behind the shoulder |
| stone | stone drawn over stone | 9118627392 @0.32-0.4, 0.8, cut 1.8, with 9112778661 @0.4, 0.35 | 30 to 45 behind |
| step | one bare step. One. | 9114523345 @1.35, 0.5 | 9 to 14 behind |
| cold | the flame leans to 70 % for 0.8 s | 9114463219 from 0.2 @0.47, 0.4, cut 1.4 | a side way, else ahead |
| hinge | an old door moves once | 9120829478 from 0.35 @0.65, 0.35, cut 2 | 40 behind |
| chain | a chain is let fall | 9113561873 @0.75, 0.3, cut 0.8 | 35 to a side |
| grains | earth trickles from the roof for 1.2 s | 9118627630 @0.6, 0.12 | 3 ahead |
| breath | one breath | 99607547033254 @0.75, 0.18 | 0.9 behind one ear |
| hum | one phrase of the lullaby, dulled | 138785903528862 from 19.45 @1.4, 0.2 | 45 off, behind earth |

Seven in ten come from behind or the side. The other side than last time, 3 times in 4. Never from the Doctor's side while he is within 80 studs, so no sound is ever a false clue about him.

### 1.7 Why nobody can tell when

- The rests are drawn anew each time.
- One hush in five ends in nothing. Of the others, one in three lets the sounds come back first, and the fright comes 1.6 to 4.5 s later, after the breath out.
- Faces and cards hang on places, not on time.
- The same beginning has different ends, and what has come often comes less.
- Never the same fright twice running, never a big one within 40 studs of the last.

### 1.8 Friends

Each player has their own Director and the server hears of nothing. Two friends within 20 studs never get a big one together: they take turns in 12 s windows of `Workspace:GetServerTimeNow()`, in the order of their UserId. The friend sees only somebody who jumps. "Did you see that?" "What?" is worth more than showing it to both.

### 1.9 Limits for all twelve

- They never hurt, never block (no body has collision), and never take a key or the view, not even for half a second. `ViewController.jolt` only nudges the picture; with the walking bob off it is already a third.
- **Light:** one shared counter, never more than two hard changes in any second, never dark for more than 1.2 s.
- **Loudness** (peak x volume): each sound under 0.6.
- **Closer than 3 studs** only dead_guard (a bare, clean skull) and dead_buried. No torn flesh.
- **Never the hunter's own signs:** the heart, stomps at 0.46 or 0.6, the roar at 0.55, two small pale points, a grey light before a mask. So it can be learnt: no heart, not him.
- **Leave to the Embalmer** (item 32 of `docs\plans\PartTwo.md`): a wrapped body that moves, and a long shriek.
- Less motion wanted (`ScreenEdges.still()`): no `kick`, no trembling, faces stop at 3.2 studs.

### 1.10 To build once

1. `scripts\Client\Controllers\FrightController.luau`: collects the facts, asks the Director, runs one fright at a time (`start`, `step`, `stop`). For Studio: a player attribute that plays one by name, and a line in the output for each one refused, with the reason.
2. The frights themselves in `scripts\Shared\Fear\Frights\`. That folder is already mapped, and the Loader does not boot it.
3. `scripts\Shared\Fear\Dark.luau`: `out(seconds, back)` and `dim(share, seconds, back)`.
   - Own lantern: `DreadController` line 243 multiplies by its share.
   - Others' lanterns: `LanternLight.Enabled = false` (nothing else writes it).
   - Candles within 14: attribute `LodWant = false` and `Enabled = false` on the light.
   - Hide the `Flame` balls too: they are Neon and would shine in the black.
   - It refuses when the light counter is full.
4. `AudioController.hush(on)`: `TLK_Ambience` to 8 % in 0.9 s and back in 3 to 4 s; `murmur` waits meanwhile.
5. A sound at the ear: an Attachment 0.9 beside and 0.4 behind the camera, RollOffMinDistance 1.5.
6. `BodyAnimController.onStep` as a list. `DocumentController.reading()`. `s.bow` in `Shades`, as in `Shared\Opening\Walkers` line 155.
7. A far face: a BillboardGui, AlwaysOnTop, sized in studs, drawn with plain frames from `WallFace.pieces(look)`, with a ray of its own five times a second like `GlintController`.

## 2. THE TWELVE, strongest first

### 1. When you turn round (card, big, once). Sure: 8.5
- **Why:** reading is the one moment that feels safe.
- **Where:** the four papers `Marks.Paper1..4` at (28,-825), (-20,-754), (-39,-836), (42,-900), and the map on the pier (38,-804).
- **When:** never the first page of a visit. The second (45 %), third (35 %) or fourth (20 %); on the first visit surely the second. Page open 2.5 s, 8 studs free behind, nobody within 4 of the spot.
- **Second by second** (P page opens, C page closes, X they see it):
  - P to P+1.5: drone and wind sink away under the page.
  - P+2.5: dead_buried (long shirt, white hair) stands 5.5 behind the reader, variant 5, head hanging. No sound.
  - C: nothing at all. The silence simply stays.
  - X: the look has turned 70 degrees or more, and its head is within 38 degrees of the middle (`Sense.before`).
  - X+0.12: a low blow 9113484814 @0.47, 0.7; a tearing hiss 9116282875 from 1.3 @0.65, 0.5, cut 0.35; `jolt(-3.2, 2)`; `Rumble.play("fright")`; `Shades.act(s, "shove", 2)`; it comes from 5.5 to 3.2 studs in 0.22 s.
  - X+0.34: the dark, the desk's candle too. X+0.40: it is put away. X+0.75: light back within 0.5 s, nobody.
  - X+1.3: one breath at the other ear (99607547033254 @0.75, 0.2). Then the drone returns in 3 s.
- **If they do not turn** in 9 s, or walk off: one bare step where it stood; the card waits for the next page.
- **Second time:** they turn, nobody, but it is still silent. They look back at the desk: it stands behind it, 4 studs off, lit from below by the candle, doing nothing. 0.9 s, candle out. From the fourth visit on: only the silence.
- **Does not:** touch them, or come while the page is open.
- **Friend:** sees a reader who jumps.
- **Low graphics:** nothing lost. **No sound:** three quarters left.

### 2. The light goes out (big, at most 2). Sure: 9
- **Where:** any passage, not a hall; 6 studs free ahead; no friend within 14.
- **When:** the clock, from 150 s, always after a hush. During the hush the flame sinks slowly to 75 %.
- **Second by second:**
  - 0: the flame leans to 60 %, cold air from ahead (9114463219 from 0.2 @0.47, 0.5, cut 1.4).
  - 0.6: black. 0.95: a breath at one ear (100255483573786 @0.75, 0.22).
  - 1.5: light again, and in it the bare skull of dead_guard 2.2 studs before the eyes, coming to 1.8 (`Shades.face` every picture). `Shades.glow` 1.1 under its eyes, range 9, 1.3. Cry 139712233475107 @2.1, 0.5, cut 0.8, with iron 9116799404 @2.0, 0.6, cut 0.5. `jolt(-4, 2.5)`, Rumble.
  - 1.72: black, skull away. 2.1 to 3.3: the flame creeps back; the hand trembles for 2 s.
  - 2.6: five quick bare steps run away behind, 14 to 30 studs.
- **Light count:** three hard changes in 1.12 s, never three in one second.
- **Second time:** the light comes back to nothing. 1.6 to 4.5 s later, when they breathe out, the breath is at the other ear and the steps leave.
- **Uses:** `Dark`, `Shades.body("dead_guard")`.
- **Does not:** stop their feet.
- **Friend:** sees both lanterns burn.
- **Low graphics:** the same. **No sound:** 70 %.

### 3. The face at the end (mid, up to 4). Sure: 8.5
The one the developer asked for by name.
- **Where:** the wall spots in 2.1. On the shortest ways, 5 to 12 of the 31 I tested come before the eyes, each for at least 12 studs of walking [R].
- **When:** the first time a spot is 22 to 60 studs ahead, within 25 degrees of the look, and the ray has been free for 0.6 s.
- **Second by second:**
  - 0 to 0.5: two white eyes open in the black.
  - 0.9 to 1.9: the crooked grin spreads from its middle.
  - 4: the whole face tilts 14 degrees, in 0.35 s.
  - It shuts in 0.12 s when they are 22 studs away, when they look aside for more than 1 s, or after 9 s. When they reach the wall: bare earth.
  - 8 to 14 s later: a scratch inside that wall, now behind them.
- No sound while it is there. The grin must show within 0.9 s, or it could be taken for the Doctor's eyes. It is far larger: at 60 studs its eyes are 10 x 6 pixels and its grin 44 wide; his eyes are two points of 3 [R].
- **Next times nearer:** first at 45 studs or more, then 32, then 22. After that fright 7 takes over.
- **Uses:** the far face (1.10, 7), `WallFace.pieces`.
- **Does not:** light anything, or stand near a lever while a hand is on it.
- **Friend:** sees a dark passage.
- **Low graphics:** the same, it is drawn on the screen. **No sound:** all of it.

### 4. One step too many (small, up to 5, usually 1 or 2). Sure: 8.5
- **Where, when:** any passage, after 3 s of steady walking, 10 studs free behind, nobody within 14.
- **Second by second:** for 8 to 14 steps each of their own steps is followed 0.09 s later by another: same clips (`configs\Audio.Steps`), 5 % lower, volume 0.14 rising to 0.2, first 7 studs behind, 0.3 nearer each time, down to 4. They stop. 0.55 s later comes **one more step**. Then nothing. If they turn round, it is over and the passage is empty.
- **Second time:** two more steps after they stop, 3 studs away. **Third:** after they stop, the steps walk on past the shoulder at 1.5 studs and away into the dark ahead. **Fourth:** bare feet (@1.4).
- **Uses:** `onStep` as a list.
- **Does not:** sound like the Doctor (he is slow and heavy), or come while he is near.
- **Friend:** hears nothing.
- **Low graphics:** the same. **No sound:** nothing is left, so it needs `hears`.

### 5. They all look at you (card, mid, once). Sure: 8
- **Where:** the bones, lever 1 at (-38.7,-756), 83 skulls `Area4.Catacombs.Bones.Skull` [M]. Not if it is the third lever.
- **When:** the hold of `Lever_lever_ossuary` begins (1.4 s).
- **Second by second:** during the hold every skull that is out of the picture turns its face (its -Z side) to the player's eyes. The lever falls. 1.2 s nothing. One small tick (9120950231 @0.7, 0.25, cut 0.2) from the north shelf (-33.6, 4.3 up, -753.4), at the left shoulder. They look: five skulls at eye height, all facing them, the nearest 2.6 studs away. They turn to go: the pile of 38 round (-28,-764), lit by its own candle, faces them too. Wherever they look next, the skulls are already looking.
- **Rule:** a skull moves only while it is unseen (asked every 0.3 s); each keeps its first CFrame and goes back when they are 20 studs away.
- **Next visit:** only one has followed. Or all have turned their faces to the wall. Or the shelf in the gate hall does it (-65.1, z -864 to -872, 15 skulls).
- **Uses:** nothing new; the skulls stand there. No body, no light.
- **Does not:** make a sound beyond the tick. The lever is loud (112) and the Doctor is coming.
- **Friend:** sees old bones.
- **Low graphics:** shapes stay. **No sound:** 80 %.

### 6. In the small room (card, big, once). Sure: 7
- **Where:** the five holes, at the second or third chest, never the first. The body stands 2.9 studs outside the mark `Marks.pocketN_hole`, on the line from the chest: (12,-763.3), (76,-792.7), (-52,-808.7), (64.7,-872), (-20,-892.7) [R].
- **When:** `Pocket1..5` has been opened and the player stands. No friend within 14.
- **Second by second:**
  - 0 to 1.5: the candle sinks to 40 %, cold air from the mouth.
  - 1.6: two bare steps outside. dead_buried stands before the mouth, still.
  - They look toward the mouth. **They see a long shirt and two hands, and no head:** the beam hides all above 4.8 up [R].
  - 0.9 s nothing. Then it bends down (`bow` 0 to 55 degrees in 1.1 s) and the face comes in under the beam, 4.3 up, 5 studs away. 0.5 s.
  - The candle goes out, the lantern falls to 40 % for 0.5 s, a soft low blow (9113484814 @0.5, 0.45). It is gone. Five bare steps go off along the passage.
- The only way out is where it stood. Nothing is there.
- **If they crouch** (they would see its face at once) or do not look for 10 s: only the steps come, wait at the mouth for 2 s, and go.
- **Second time:** the steps wait at the mouth; as they creep out, a breath from the empty room behind (99998386357842 @0.65, 0.22).
- **Uses:** `Shades` with `bow`, `Dark`.
- **Does not:** block. If they walk at it, it is gone at 3.5 studs in a dip of the light.
- **Friend:** sees nothing.
- **Low graphics:** the same. **No sound:** 80 %.

### 7. The wall looks at you (mid up to 2, then big once). Sure: 7.5
- **Where:** any bare earth wall 5 to 8 studs off, 30 to 50 degrees beside the look, where `WallFace.fit` says yes. Not in small rooms or above nests.
- **When:** standing for 3 s, or creeping.
- **Second by second:** the eyes open slowly over 2.6 s, no sound; the pupils follow (`gazeAt`). If they look at it for 0.35 s, the grin spreads in 0.5 s and everything shuts in 0.12 s, with stone over stone (9118627392 @0.36, 0.7, cut 1). If they never notice, it shuts after 9 s with a scratch; they will hear about it from their own nerves.
- **The big one** (`gape`, after a hush): looked at, the jaw falls open in 0.16 s with the hiss of fright 1; `jolt(-2.5, -2)`; the lantern at half for 0.3 s; shut at 0.5 s.
- **Uses:** `WallFace`, ready as it is.
- **Does not:** leave the wall.
- **Friend:** sees earth.
- **Low graphics:** the same (Neon). **No sound:** 85 %.
- *An idea to try later:* the eyes alone, silent, while the player stands still for the Doctor. Very strong, but a flinch could kill, so not by default.

### 8. Before the candle (small up to 4, then mid once). Sure: 8
- **Small, `crossing`:** a far flame has been in view for 2 s: `GlintController.seen(camera, 24, 80, cos 18 degrees)`, then `GlintController.cross(g, 0.28)`. Something went past it. No sound. Your controller can do this today.
- **Mid, `shape`:** one of the ten candles in 2.1. While they are over 30 studs away or not looking, dead_scullion (coif, apron, long skirt) is put before the flame with her back to them. They come: a black woman's shape with a rim of light. At 11 studs only her head turns, over 1.2 s. At 8 studs the candle goes out for 1.6 s with a breath on the flame (9114463219 from 0.2 @0.9, 0.3), and the lantern dips to half for 0.3 s. When it burns again, nobody.
- **Second time:** another candle, and dead_buried, facing them.
- **Uses:** `GlintController`, `Shades`, `LodWant`.
- **Does not:** stand in the way; the paper can be read at once.
- **Friend:** sees a candle.
- **Low graphics:** the same. **No sound:** 90 %.

### 9. It runs (big, seldom: about one visit in four). Sure: 7
- **Where:** a straight piece, 34 studs free ahead, 12 behind, one side at least 4 wide.
- **Second by second:** after the hush, quick bare steps far ahead (9114523345 and 9114523358 in turn @1.4, 0.6, at each `onStep`), nearer and nearer for 1 s, nothing to see. Then dead_starved bursts into the light at 26 studs/s, is seen for 0.35 s, and passes 2.6 beside the shoulder: whoosh 9120972321 @0.55, 1.0, cut 0.6; the lantern at 35 % for 0.35 s; `jolt(0, 3)` away from it. The steps stop dead 10 studs behind. 0.8 s of silence. If they turn: empty.
- **Second time:** from behind, past the other shoulder; a back runs into the dark ahead. **Later visits:** only steps from behind, which stop right behind them.
- **Uses:** `Shades.go(s, points, 26, true)`, kind "undead_runner".
- **Does not:** touch, or come where the way bends.
- **Friend:** sees them flinch aside.
- **Low graphics:** the same. **No sound:** 40 %.

### 10. The hand (mid, up to 3). Sure: 7.5
- **Where:** earth floor, 3 to 4 studs ahead, 1.6 to 2.2 beside their line. Not within 6 of a nest: there the crawlers are real.
- **Second by second:** the ground breaks (9113484814 @0.8, 0.35), clods fly, a hand shoots up beside the foot. At 0.62 it lies flat and feels about, clawing (83537427476660 @1.2, 0.2). At 1.7 it is drawn down. Gone at 2.6; the clods stay until nobody is near.
- **Second time:** behind them. A thud and a short tug at the foot (`jolt(1.5, 0)`, `kick(Vector3.new(0, -0.25, 0), 0.12)`); they turn just in time to see the fingers go under.
- **Uses:** `Shades.readyHand("dead_buried")` on entering, then `Shades.hand(at, toward, side, 2.4)`, `Shades.tidy()`.
- **Does not:** slow or hold them.
- **Friend:** sees a hop.
- **Low graphics:** fewer clods. **No sound:** 75 %.

### 11. The light that is no friend's (mid, once, not every visit). Sure: 7
- **When:** no friend it could be (`couldBe` false), 40 studs free ahead.
- **Second by second:** a swinging lantern point 40 to 55 studs ahead walks away at 7 studs/s, 3 up, with soft boots (own clips, 0.1), and goes round the next bend **toward the nearest lever not yet pulled**. When they reach the bend it stands 30 studs on, waiting. At 24 studs it is set down on the floor in 0.8 s and goes out. One phrase of the lullaby from there. Nothing lies there.
- **Second time:** it comes toward them at 9 studs/s and goes out at 26; two more steps in the dark; nothing.
- **Uses:** an unseen anchored part, tag `TLK_Glint`, attribute `Glint = "lantern"`, with a small PointLight in it (Brightness at least 0.05). `GlintController` draws it.
- **Does not:** lie (it shows a true way), or lead toward the Doctor.
- **Friend:** sees no light.
- **Low graphics:** the same. **No sound:** 80 %.

### 12. The lid (small up to 3, mid once). Sure: 7.5
- **Knock:** the six leaning coffins. They have passed within 8 studs and are 10 away with their back turned: two or three knocks from inside (9114543259 from 0.68 @0.58, 0.5, cut 0.8). If they turn or come within 7, it stops in the middle of a knock. When they are 12 away again: one knock.
- **The words:** the lid "HELP M-" (-5,-846.5), once it has been out of sight for 10 s, reads "BEHIND YOU". When they look away the old words are back. No sound. Never false advice such as RUN.
- **The coffin:** one of the three empty ones holds dead_buried, for one look from within 9 studs; looked away from, it is empty.
- **Next visit:** another coffin. When the Embalmer exists: after the second lever, the wrapped body of the coffin in his room is no longer in it.
- **Uses:** `Area4.Catacombs.Halls` and `.Words`, the TextLabel of the part `Words`, `Shades`.
- **Does not:** open anything that blocks.
- **Friend:** reads the old words.
- **Low graphics:** the same. **No sound:** the words and the coffin stay.

### 2.1 Places
The tool is rebuilding coffins, desks and holes, so find those by name and use my numbers only as a check.

**Face spots** (x, y, z, which way the wall looks). After the first sixteen: on how many of the six lever orders it comes before the eyes, and for how many studs of walking [R].

| Spot | | Spot | |
|---|---|---|---|
| 21.5,-65,-789.4 E | 6, 43 | 26,-65,-767.2 S | 2, 34 |
| 55.8,-65,-906.3 N | 6, 36 | 61,-65,-849.4 S | 2, 32 |
| -86.2,-64.2,-902.8 N | 6, 16 | -15,-64.2,-763 W | 2, 23 |
| 45.8,-64.2,-855.5 N | 5, 49 | 66.5,-65,-770.9 W | 2, 18 |
| -40.9,-64.2,-844 E | 4, 37 | 13.3,-65,-849.6 S | 2, 18 |
| -18.2,-65,-798.6 S | 4, 23 | -64.6,-65,-765.6 S | 2, 18 |
| 66.2,-65,-854.2 W | 2, 40 | 29.4,-65,-826.8 N | 2, 14 |
| -73.2,-64.6,-802.6 E | 2, 38 | -17.7,-65,-819.6 W | 2, 12 |

For those who stray or look back: 108.2,-65,-794.1 N; 10.5,-64.2,-890.7 N; -89.1,-65,-886.2 E; -116.6,-64.2,-927.7 N; 50.5,-64.6,-808 W; 6.4,-65,-806.5 N; -14.8,-64.2,-839.8 W; 76.6,-64.6,-782.7 S; -42.5,-65,-865.5 E; -81.2,-64.6,-847.3 S; -41,-64.2,-761 E; 30.4,-64.2,-877.7 S; -3.7,-65,-854.5 N; 57.4,-65,-793.1 N; 88,-65,-792.1 N. Behind the bars (not tested on the ways): 76.5,-65,-900.2 W; 43.8,-65.4,-916 N.

**Before a candle** (it stands at / they come from):
- 28.7,-822.8 / 26.6,-797.4
- 40.3,-801 / 60.3,-786.2
- 38.7,-808 / 42.5,-832.9
- -30.5,-764.6 / -55.2,-770.3
- -41.3,-775 / -63.1,-767.6
- -22.6,-755.5 / -39.3,-773.9
- -34.6,-836.5 / -35.2,-860.3
- -36,-838.6 / -14.5,-848.8
- 60.8,-888.5 / 43.6,-906.4
- 44.2,-899.1 / 64.6,-885.4

**Coffins on their foot.** With a wrapped body: (113.4,-781.9), (-17.6,-855), (-88.7,-853.4). Empty: (112.4,-791.5), (-21.2,-855), (-86.5,-850.2).

## 3. IF ONLY THREE COULD BE BUILT

1. **First: the hush, the small nothings and the one step too many (fright 4).**
2. They fill nine tenths of the visit, need no body and no picture, and make every quiet second suspect.
3. A hush that sometimes ends in nothing is what makes the others impossible to foresee.
4. Without them the big frights are only noises in an empty house.
5. **Second: one body and one lantern that can be put out (frights 1 and 2).**
6. These are the jump scares the developer ordered, and they come where one feels safe: at a page, and in one's own light.
7. The same two tools then carry frights 6, 8, 9 and half of 12, so nothing built here is spent on one scare.
8. **Third: the faces (3, then 7, then the skulls of 5).**
9. The developer asked for them by name; they need no sound and no upload, `WallFace` is ready, and the long passages are made for them.
10. They make people search the dark with their own eyes, which is the "search, look, feel, fear" of the order.

## 4. FOUND ON THE WAY

1. **The hush and the Doctor [M].** `Trial\Cue.luau` makes his steps and roars without a sound group, and `AudioController.adopt` puts every such sound into `TLK_Place`. The drone and the heart land there too. Lowering `TLK_Place` would hide the hunter. Give the drone `TLK_Ambience` in `DreadController.makeSound`, and let the hush touch only that group.
2. **Flicker [R].** One flash = the lantern's light down and up again, with the beat shaped as in `Senses.beat`:

   | At his feet | by a tenth | worst second | by a fifth |
   |---|---|---|---|
   | today | 6.7 a second | 10 | 4.1 a second |
   | `t * 3.2` instead of `t * 21` (`DreadController` line 240), only the first blow of a beat, `Dip` 0.18 | 2.1 a second | 3 | none |

   By the letter of the usual epilepsy rule (a change of a tenth of full white) lantern-lit earth probably stays under it; I could not measure the screen. The order says never more than three, so I would change it. The dark edges beat twice per heartbeat as well, up to five times a second at 150 beats: let only the first blow move them.
3. `BodyAnimController.onStep` keeps one listener, already AudioController's. A second call would silence every footstep [M].
4. `murmur` lets a dead one moan every 4 to 9 s. It must wait during a hush [M].
5. Two skulls lie in the void at about (-18,-717) [M].
6. The breaths and cries used here come from ElevenLabs' free plan; `docs\systems\Sound.md` says to settle that before the game earns money.

## 5. WHAT IS NOT KNOWN

- **No Luau was run.** The additions in 1.2 are not compiled and need specs: empty hush, `offer`, `held`, `Spare`, weight 0, the light counter.
- **The counts come from a made-up player.** Trust the comparison between sets of numbers more than the numbers.
- The face spots and ways were reckoned on the saved earth, before your new holes.
- That a skull's face is its -Z was measured on the pile only.

**Look at these first in Studio:**
1. Does a BillboardGui with AlwaysOnTop stay clear of the black fog? Frights 3, 8 and 11 rest on it.
2. Does the beam of a small room really hide the head and then show the face? (Fright 6)
3. The skull at 1.8 studs with a light under it: frightening and clean, or ugly?
4. Every sound at its new speed. Above all: does the iron at 2.0 keep clear of the Doctor's roar?
5. How dark is "the dark" on graphics level 1, and with a friend beside you?
6. dead_buried inside a leaning coffin: do the shoulders fit?

**Order of building:** part 4 (1 to 3), then 1.10 (1, 3, 4, 5) with the small nothings, then frights 4, 2, 1, 3, 7, 5, then the rest.

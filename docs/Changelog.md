## Version 0.67.0 — in the making

### Area 1: the Pest House (built and played offline, 31 December 2026; not seen in a running Studio yet)

- **Behind the arrival yard stands one long low house from wall to wall**, where the sick were shut in: washing room, a corridor of thirty candles, the great ward, the linen room, the
  still room, the cold room. The old outer ward behind the yard is kept in `ServerStorage.Assets.Retired.Area1`; without the row of area 1 in `configs/Trials` the barricade works as before.
- **A torch in the left hand is the clock** (25 s, running burns three times as fast), lit again at four fever fires, at candles and at a friend's. **Its flame leans away from the Nurse**:
  every flame of the house does, on every screen, and nobody says so.
- **The Nurse**: tall, veiled, no feet, no steps. The candles of the corridor go out towards you; you take a step, she takes one back. She comes only to who has no light, and a touch is death.
- The third fire brings the wind: every flame out, 130 studs in the dark to one candle. Whoever falls there wakes by that fire, which has taken again.
- **Whoever is alone wakes free and at once, in every area** (`Domain/DeathGroup`); with friends as before.
- Written down: `docs/systems/PestHouse.md` (what it is, how it is tried, what Studio must still show), `docs/plans/designs/pest-house.md` §6 (what playing it changed).
- Measured offline: who reads and walks needs about five minutes and dies not once, in the hardest run neither; who has lost his way 6 to 11 minutes, with one or two deaths; 2137 parts,
  11 lights, 575,000 triangles (what stood there before: 619,000); every "E" can be asked for from where one can stand.
- **A new question for every builder** (`tools/luau/planes.js`): which faces lie in one plane, look different and can be seen. In Roblox they flicker, offline nothing does, so nobody had
  noticed: the Pest House had 270 of them, now none. The same question put to the Drowned Yards found 289, to the Great Pit 46.
- **And another** (`tools/luau/hangs.js`): what hangs in the air, by its true shape. By boxes all was well; by shapes the first page of the game hung half a stud over its stand, and every pillow,
  blanket and body over its bed. The blankets were boards besides: now they are the cloth of the cot, which falls over its side.
- **The boy's rule in chalk** beside the front door, by the torch everybody has to take: three lines, three strokes, the lamb (`Shared/World/ChalkHand`, the hand he writes with everywhere; her name on the bed
  board is by the same hand now). On the pale plaster nobody would have seen it: that bay of the wall is boarded.

## Outside the game: the advert film and the pictures of the page (29 December 2026)

Nothing of the game itself is changed by this. Plan: `docs/plans/Trailer.md`; how it is made: `tools/film/README.md`; the words for the uploads: `assets/Film/Texts.md`.

- **A film of 38.6 seconds** in two shapes, each framed for itself: wide 2560x1440 (YouTube), upright 1080x1920 (TikTok, Shorts), 60 pictures a second. Eighteen shots of the game's own
  castle, valley and dead, lit and filmed in Blender: a *cinematic*, not a recording of play. Music and sounds are our own, reckoned from nothing.
- **Three pictures for the game's page** (1920x1080): the road home, the fight at the siege line, the Huntsman in the King's Wood. No blood, no wounds.
- What is not as in the game and why: the trees of the wood are grown again at the same places, the Doctor's mask and clothes and the King's robe are modelled anew, fires, candles, cups and
  the bell are made round, the bodies have hips and necks under their clothes. Some of it is worth bringing back into the game later.
- The film files themselves are too large for the repository and stay out of it.

## Version 0.66.0 — The films (part one of two)

- The twelve scenes of the album and "The whole story" made again (lens, faces, hands, skies, music); the opening film made again (version 2: everybody sees it once more).
- Test mode in the real game: the owner writes /test in the chat; the album is whole for everybody while it is tested (`Testing.WholeAlbumForAll`). Off before the public opening.
- Tests pass, both builds are clean. Hub saved v436, FL v451; both published with the game still private (28 December 2026).
- **Afterwards (the same day):** the opening was watched again twice from its recording. The King's room is now black for its first second ("You did not come back" is heard over it)
  and its lamp wakes slowly: before, the room stood white for a moment and then fell dark, because the engine works out its lights late. The lobby's lamps burn from the first
  moment of the last picture, and nothing is left standing on the fields behind the wave. "The way back" and the end of "The King" were watched too: right as they are.
- Written down: `docs/systems/Films.md`; 42 new pictures in `assets/manifest.json`; every sound the game asks for is ours or free for everybody to use.
- Tests pass in both places, both builds are clean. Hub saved v441, FL v453: **saved, not published** (live: Hub v436, FL v451, without the mended King's room).
- **Not tried:** a live join; a second player; a phone; nobody has listened to the music.
- **Part two, not begun:** every area's mechanism.

## Version 0.65.0 — Something happens: four new trials, the Catacombs dug again, and the player's own story in an album

What the developer asked for (2026-12-27): movement and feeling in the game, no dull errands; the Catacombs smaller, darker, of real earth, with a map; bosses that kill at once and never
die; a device of his own for the Huntsman; an album of pictures and a story of the player as a child; short, large, readable letters; an E that works from near and never through a
wall; nothing in the air and nothing inside something else; the axe quieter.

- **The Catacombs** (`docs/systems/Catacombs.md`): 62 cells instead of 396, dug in terrain; the hall in the middle with the map; three levers and a run to the stair; five round holes
  with a small room; about seven dead; the lantern 20% weaker. The whole yard above is a hill: the only way is through.
- **The Doctor**: hears a crouched step only from 5 studs, nothing of a body that stands still; his touch is the end. **The Huntsman** (`Forest.md`): moves only when nobody looks. Neither
  can be hurt, by the test bow either. Both look more like they first did, in the skin of the rest.
- **Four new trials** (`Works.md`): the supper bell (3), the ram (5), home (7), the breach (8). Cooking, the five who followed, the prisoner and the burned door are out.
- **The album** (`Album.md`): twelve old pictures, at most two in a run, each player their own, kept for good; a book in the lobby where a whole chapter comes alive.
- **Papers and the E** (`Papers.md`).
- **The castle** (`SeamAudit.md`): what hung in the air or was built of loose blocks is mended or modelled (tower, arches, carts, portcullis, winch, grindstone); camps placed by measure;
  lamps 38% weaker, so that walls beside them are stone again and not white.
- **Found and mended on the way:** a gate raised by a winch fell at the last moment for one who held the key to the end; a tree showed its E from one side only; the scribe could not be spoken
  to from the corner of his desk; on Medium quality the whole wood stood white.
- 425 of 425 tests pass in both places; both builds are clean; FL saved v449, Hub saved v409 (**not published**). Played in Studio by one body: every area from the first rope to the ending title,
  without an error; the Huntsman held by a look at 8 studs for five seconds and then the kill; three papers of area 9; a picture found and kept; the whole story in the lobby to its end.
- **Not tried:** a person walking it without help; several real players; a phone; nobody has listened to the new sounds (only their loudness was measured).

## Version 0.64.0 — Test mode, the voices of the dead, a way to the end that can be walked

What the developer asked for (2026-12-27): a bow that kills anything, the great ones at once too, and no trouble when they die, so that they can
see every area to the very end; more real sounds for the dead, and a weak wet sound with the blows.

- **Test mode** (`configs/Testing`, `Server/World/TestModeService`; `docs/systems/DeathSystem.md` 9): one arrow ends anything, arrows never run out, and who
  falls gets up on the same spot after 2 seconds, whole, for nothing. Only in Studio and for the owner of the experience. The King's end is still the
  kneeling. **It must be turned off before the game is published: `On = false`.**
- **The dead are heard** (`docs/systems/Sound.md` 3b): low moans now and then, a voice when hurt, a last breath, and a faint wet sound under a blow that does
  not land on plate. Eleven clips. Nothing is seen (no blood).
- **Found and mended, by WALKING the castle instead of setting the body down in each area:**
  - **Area 1 could not be left.** The third rope hung 17 studs over the player's head and the hand reaches 13; it was reached by hopping up the
    boards, and since the jump was made 40% lower (0.63.1) nobody could. It is now on the second board, in reach from the ground.
  - **The castle could not be finished.** Two old fixed doors stood behind the keep's opening doors and shut the way into the hall.
  - The health bar crept up by itself (Roblox's own mending script), while the real health did not. The script is taken out of the body.
  - One of the nine pots of pitch in the wood lay on top of an earth mound, out of reach.
- 403 of 403 tests pass in both places; both builds are clean; FL saved v408, Hub saved v387 (**not published**). Played in Studio: one arrow each for
  eight kinds of the dead, the Doctor, the Huntsman and the King; nine deaths; area 1 with its ropes cut and area 5's door oiled, lit and burned; the bellows, the
  three blows and the choice of the edge, and on foot into area 6; both deep stairs of the Catacombs, down and up; the King released, the scribe's key, the keep's stair on foot, "Leave", the ending. Every "press E"
  of areas 2 to 9 stands within reach without a jump.
- **Not tried:** nobody has LISTENED to the new sounds (only their loudness was measured); a whole run by a person from start to end without any help.

## Version 0.63.1 — A lower jump

- **The jump is 40% lower** in both places, as the developer asked (2026-12-27; `docs/systems/Movement.md`).
- **Found and mended:** the way into the driver's house of the new train was narrower than a body, so nobody could walk in (0.63.0 said one could:
  it had been tried only by setting the body down inside). Now one goes in and out by the steps.
- 403 of 403 tests pass; both builds are clean. **Not published.**

## Version 0.63.0 — No arrow, no body, a train out of the Middle Ages

What the developer asked for (2026-12-26): with the mouse held, only the dot and never the arrow; L brings the arrow and everything can be pressed; the light of
the fire bowls at 3; looking down, nothing of one's own body, only a very small part of the hand and the weapon, and that only in the game; a far more
beautiful, medieval train.

- **The mouse** (`docs/systems/FirstPerson.md`): the arrow is drawn only after L, in a panel with buttons, and in Roblox's own menu.
- **The body** (same file): chest, legs and arms are never drawn on one's own screen, in the lobby or in the castle. In the castle an edge of the hand
  that holds the weapon is. The weapon no longer sinks out of the picture when one looks down.
- **The fire bowls** (`docs/systems/Lobby.md` 3): all eight at 3.
- **The train** (`docs/systems/Lobby.md` 2b): a new model of our own. The old one is kept whole in `LobbySpare."Old Train"`.
- 403 of 403 tests pass in both places; both builds are clean; Hub saved v382, FL saved v402 (**not published**). Played in Studio: L, a click on the profile,
  L again; looking down at many angles with every weapon; a party called in wagon 1, set down on its floor, and left again; the driver's house entered.
- **Not tried:** the train's departure with the new model (the whistle and the thick smoke use the same parts as before), several real players, a phone.

## Version 0.62.0 — Fire bowls, the shield, eight prizes, the profile in four pages with skins and a battle pass

What the developer asked for (2026-12-26): light in the dark corners of the lobby from bowls of fire on tripods, and lamps that reach further
without being brighter; prizes only at 10, 20, 30, 40, 50, 70, 90, 100, the last three good and nothing pay to win; nothing falling from the dead; of the weapons
only the shield, the one at the smith's; and a start on the profile.

- **The lobby's light** (`docs/systems/Lobby.md` 3): six fire bowls where no lamp reached; every light reaches a quarter further and is a tenth weaker.
- **Nothing falls from the dead** (`docs/systems/Spoils.md`): one switch for the day it comes back.
- **Eight prizes** (`docs/systems/Profile.md` 2), claimed by the player, once.
- **The shield** (`docs/systems/Gear.md`): on the left arm or the back, held up with the right mouse button, a guard that can be broken.
- **The profile** (`docs/systems/ProfilePass.md` 5): Profile info, Battle pass, Equipment, Statistics; eighteen skins in five rarities, each with one known
  place; a free pass of twelve steps that the runs move.
- **Found and mended:** on the Medium setting the people and the dead of one skin lost their picture and stood white.
- **Found and mended on the way:** the profile closes when the player falls; the news of a new skin reads "New skin: ..." in a colour that can be read.
- 403 of 403 tests pass in both places; both builds are clean; Hub saved v375, FL saved v396 (**not published**). Played in Studio: claiming, wearing, a
  title under the name, the shield up, down and on the back, a guard broken by six blows of 20, the lantern and the shield changing places, three areas
  cleared by hand giving their three skins, the profile in the castle and on a simulated small phone.
- **Not tried:** a real phone, a gamepad, several real players, a whole real run, the guard in a long fight.

## Version 0.61.0 — A lobby to change by hand, no spear

What the developer asked for (2026-12-26): to be able to change the lobby themself, since there is a lot in it and some of it is not needed; the
spear off the player's back; a profile with a battle pass and skins written down for later.

- **The lobby** (`docs/systems/Lobby.md` 3b, `tools/GroupLobby`): 100-odd loose pieces became whole things with plain names, so one click and
  Delete takes away a stall with everything on it. Nothing is locked, a full copy is kept, and the tools that would put things back refuse to run. The train, its platform and the wire fence, locked since long before, can be clicked too.
  **Nothing was removed:** that is theirs to choose.
- **The spear** is gone from the player: the back, the bar, the weapons list, the forge. 1 is the sword, 2 is the bow. A save that had forged one
  still loads. The guards of the lobby and the rack by the smithy keep theirs.
- **Written down, not started:** `docs/systems/ProfilePass.md`.
- 380 of 380 tests pass in both places, one of them new; both builds are clean. The lobby was played once with everything added taken out and
  once whole; the practice crossbow was taken in hand; in the castle the sword and the bow were seen on the bar and the body. **Not published.**

## Version 0.60.0 — The King of the film as one man, calmer words, an empty square

What the developer asked for (2026-12-26): the King in the intro looks "put together out of pieces" and should act better at the magic; the
words nicer and calmer (not the music); the Veteran a touch quieter; the man who only stands in the middle of the lobby gone.

- **The King** (`docs/systems/Opening.md`, old and new: `docs/media/opening_king_old_and_new_2026-12-26.jpg`): a new body of one skin, gaunt, grey
  beard and hair, a plain dark red coat, a low crown; no cloak, nothing in his hands. He walks down slowly, looks into the well, puts out a hand
  that stops short, goes on, and the light climbs to his fingers in threads until it has hold of him. Smaller and fewer sparks before the lens.
- **The words:** the same seven takes, 5 to 10% slower, with a breath between the sentences and softer highs. The music is untouched.
- **Quieter:** the voice of the film 1.5 -> 1.28; the Veteran in the lobby speaks at 0.85 of what he did (`configs/Interactions.Dialogue.VoiceVolume`).
- **The lobby:** the Watchman of the Square is gone; nine people are left, each with something to do.
- **Found and mended:** the arms of every LIVING person of one skin hung with elbows bent 70 degrees where 16 were asked for: the sum went to the wrist
  and put the palm there. Mended for the living only; the dead walk as the developer approved them.
- 379 of 379 tests pass in both places; both builds are clean; Hub saved v366, FL saved v388 (**not published**). The whole film was played and filmed
  in Studio, all seven lines sounded.
- **Not tried:** a real first join in the published game, a phone; the new King's body in his fight (area 9) still waits for the developer's word.

## Version 0.59.0 — All of the dead as people, empty hands, and a walk that begins well

What the developer asked for (2026-12-26): the rest of the zombies in the same way, precise, like one family and realistic; great care for how
they move, "nearly perfect, though nothing out of this world"; and **not many things that stand out of them: no sticks, sceptres, spears.**

- **Ten more bodies of one skin:** the burned, the guard, the gravedigger, the Hollow Knight, the Doctor, the Huntsman, and the living ones: the
  cured (a man, a woman, an archer), the prisoner, the scribe. The crawlers are made of the new bodies too. Only the King still has his old one:
  a new one is made and waits for the developer's word (`docs/media/zombies/11_king_old_and_new.jpg`).
- **Empty hands.** No spears, spades, swords, staffs, antlers or beak. The spearman became the **Man-at-Arms**: reach 14 -> 6.5, health 90 -> 120,
  speed 7 -> 8.5. Every blow of bare hands is new and lands where the hand is (`Leeway`). The archer alone keeps his bow.
- **The walk** (`docs/systems/Animation.md` 8b): setting off from standing they did the splits (59% of a leg): a short first step, and half a second to
  reach full speed (`Server/Domain/Pace`, one rule for the three systems that move the dead). At the first sight of you they no longer open their
  arms like scarecrows. Arms hang, hands are half closed and never alike, steps are as long as the legs allow.
- **Real archery** (`Shared/Anim/BowMotion`), for the dead archer and the cured one, who used to shoot from a bow nobody had drawn.
- **Found and mended:** some of the dead still came out white the first time (the ends of their row were outside the loading screen's picture).
- The opening film plays with the new bodies (`tools/PackOpeningDead`).
- 379 of 379 tests pass in both places, 16 of them new; both builds are clean; FL saved v382, Hub saved v361 (**not published**).
- **Seen in play:** the walk, the archers and all the looks in area 1; the Huntsman in his wood (round, first sight, hunt, blow, back to the
  round); the Doctor in the Catacombs (round, a run to a sound, a stop). **Seen only on a stage in Studio:** the prisoner in his chair, the scribe at
  his desk. **Not tried:** a whole fight from area 5 on with the new Man-at-Arms, the frame rate with all the new bodies together, a phone, a weak
  PC, several real players.

## Version 0.58.0 — The dead as people: one skin, real hands

What the developer asked for (2026-12-26): the dead are "ok", but the hands do not look real and some things on them are not realistic. Shown
the old ones beside a test of a new way, they chose the new way: "the best possible work". The whole of it: `docs/systems/ZombieLooks.md`.

- **Seven new bodies** in the game: soldier, the one from the grave, villager, scullion (the walking dead), the starved one (the runner), the
  spearman, the archer. Each is one person of one skin that bends at the joints, with a painted face, folded clothes and jointed fingers, in
  place of forty to a hundred stiff pieces. They are drawn by Roblox Studio's own avatar maker (`generate_avatar`); no plugin, nothing bought.
- **All our own motion still works on them** (walk, blows, falls, lying down) with no change to a clip: `tools/zombie/OneBody` hangs the new
  body on our joints, `Skin` makes its pictures ours, `Cast` holds the recipe of each.
- **The archer has a real bow:** a string that is drawn and let go, an arrow that lies from the string hand to the bow hand, is gone at the
  shot and is taken again; a quiver. **An arrow in flight** is the same arrow, not a stick with a red cube (`GearModels.flying`).
- **What the dead leave** are models of the things themselves (`TLK_Drops`), lying flat; **gold is a spill of thin coins**, more of them for more gold.
- **No two alike:** `Server/Domain/DeadLook` turns the colour of skin and cloth a little at every spawn.
- **Found and mended:** the first of the dead stood white for ten seconds (their pictures are drawn once behind the loading screen now); what fell
  among several of the dead came to rest in the air at the height of a head; coins hung on a weapon rack.
- 363 of 363 tests pass in both places; both builds are clean; FL saved v356, Hub saved v355 (**not published**). Ten new bodies in view on the
  developer's PC: 72 pictures a second, the worst one 17 ms.
- **Not done:** the crawlers, the sentinel, the gravedigger, the scribe, the burned, the cured, and one by one the King, the knight, the Doctor
  and the Huntsman still have the older bodies. **Not tried:** a phone, a weak PC, several real players.

## Version 0.57.0 — A simpler HUD, and the film of the first join

What the developer asked for (2026-12-25): easy, plain pictures on the screen, their own mix out of three looks; and a film of 20 to 40 seconds,
not to be skipped, for every player who joins for the first time.

- **The HUD** (both places): the person and the cog in steel with a hair-thin black edge; the backpack bare and about a third lighter, beside
  the sword; white blades for sword and spear, a browner bow; the thin health bar. The Settings page keeps its older orange, black and
  golden brown. The three looks they chose from: `docs/media/ui-choices`.
- **The film** (`docs/systems/Opening.md`): 39.4 seconds, seven spoken lines, our own castle at its best, the company with the player's own body
  in it, the King and the well, the night the dead rose, the camp. It starts two seconds after everything has loaded, behind one loading
  screen, and the profile remembers it (`ProfileSchema` version 7).
- In Studio it plays only while the Hub's Workspace attribute `PlayOpening` is ticked. It is ticked now.
- **Not tried:** a real first join in the published game, a phone, a slow connection.

## Version 0.56.0 — The lobby: the last warm camp at the end of the rails

What the developer asked for (2026-12-25): the lobby's design richer and stronger, medieval above all, without changing what they put
on the ground themselves; use the spare things, take out what is not needed, add what would be beautiful; and every mechanism of it
working completely. The whole of it: `docs/systems/Lobby.md`.

- **Tidied** (`tools/TidyLobby`): the spare lantern posts, chairs, racks and tables beyond the fence have a place now; doubles that stood
  in each other, two leather sofas and a cast-iron range went to `ServerStorage.Assets.LobbySpare` (nothing is deleted, and it can be undone).
- **New places** (`tools/BuildLobbyChapel`, `tools/DressLobby`, two model sets of our own): a stone chapel with a bell and a graveyard, in
  place of five tables in the open; a market with two stalls, a well and a guide post, the soldiers' fire, a saddle and hay at the stable, seats
  and lanterns in the wagons, rooms in the two houses lit and furnished, and the dark castle on the skyline where the rails lead.
- **People** (`configs/LobbyPeople`, `Shared/Anim/FolkMotion`): guards, archers, merchants, a cook, a monk and more, each at their own work;
  they look up when you come and say a line. The smith's hammer sounds on the blow.
- **What did nothing and now works:** the weapons on the racks (take, swing, shoot at straw men, put back), the board (three lists of names and two
  notices), the house's door and its two chests, the chapel's bell and the engine's whistle and smoke at every departure.
- **Screens** of the lobby (train, forge, chapel, profile, talk) in one iron-and-leather look with the same X; **SOUND** in the Settings, in both places.
- **Lighter:** 21,700 pictures nobody could see are gone from wagons and houses (compared by photograph), and a quarter of the shadows' triangles.
- **Found and mended:** doors, chests and bells could be built before their parts had reached the player and then never moved (`FixtureController`,
  both places); LightService was undoing the light of the rooms; green hay; smoke like pale balls; a loose shelf.
- 353 of 353 tests pass in both places; both builds are clean; Hub saved v346, FL saved v331 (**not published**).
- **Seen in play:** every item above, the party screen, LEAVE, DEPART NOW up to the other place; in the castle one or two of each kind of
  moving thing and the Settings. **Not tried:** several real players, a phone, a gamepad; nobody has listened to the new sounds.
- `tools/BuildChapel` is gone (`BuildLobbyChapel` replaces it).

## Version 0.55.0 — Living people, things that move under your hand, models in place of the areas' blocks

What the developer asked for (2026-12-25): go on from where it stopped, every thing in detail, as good, creative and beautiful in
design and animation as it can be, always keeping the realistic medieval atmosphere.

- **Living people.** Two living faces, a man and an old man (`make_heads.py`), and skin that is not white (`Domain/LivingBody`): the
  cured, the prisoner, the scribe. **The scribe** (area 9) stands behind a real desk and writes his book letter by letter
  (`configs/ScribeBook`), dips the quill, turns the leaf, speaks with his hands and holds out the key (`Shared/Anim/ScribeMotion`,
  `tools/BuildScribe`). **The prisoner** (area 7) hangs in four real ropes, tries them, looks at who comes; the ropes let go one after
  another, he rubs his wrists, gets up and follows you (`CaptiveMotion`, `tools/DressPrisoner`).
- **The way out can be walked.** Nobody had climbed the marshal's stair on foot: two turrets stood in it. They are cut back, the steps
  are stone, there are parapets and torches, and at the end an arch with a morning behind it (`tools/BuildKeepStair`).
- **Things that move under your hand** (`Trial/Fixture`, `FixtureController`, `Shared/Anim/FixtureMotion`): lids, levers, bells and
  their ropes, doors, gates, the bellows, beams that are cut. Each has weight, each sounds at its own moment, and each player's game
  draws it at its own frame rate. **The three locked doors** (cellar, Catacombs, marshal) have a smith's lock, ring, straps and nails, and
  a key that goes in, meets the wards, turns and stays in the lock (`tools/DressDoors`, `Fixture.unlock`). **The siege engine** of area 8 is a real one: beam, weight, sling (`EngineMotion`, `EngineController`).
- **Bodies that ran sank into the ground.** Two causes, both measured (`docs/systems/Animation.md` 2.2): the physics' clock is not the
  picture's (`Shared/Anim/PoseStep`), and a body was posed for a place it was not yet drawn at. They run upright now.
- **Models instead of blocks** (`docs/systems/Dressing.md`: which set, which tool, which order): 232 graves, 117 torches, the garden, the
  barn, the chapel, the bloomery, the Catacombs, the cellar, the mine, the stables, the marshal's maps drawn in ink. In the Catacombs
  every chest, lever and bell stood half inside its wall: they stand in front of it. New thatch, parchment and bark.
- **"Press E" is the game's own** (`UI/PromptUi`, `PromptController`) in both places; Roblox's grey box lay over the scribe's face. The
  "Press L" line keeps clear of it in a low window.
- **Sounds** (`docs/systems/Sound.md`): sixteen for the things of a room; a bell and a hunting horn made from nothing
  (`tools/sounds`); the Doctor and the Huntsman have measured clips instead of Roblox's stand-ins.
- 350 of 350 tests pass in both places; both builds are clean; FL saved v327, Hub saved v329 (not published).
- **Seen in play:** the scribe, the whole rescue up to the gate, the three locked doors, levers, axe and bell, the bellows, the engine's throw,
  the climb and the leaving, the player's own walk. **Not tried:** several real players at once ("everyone to the light"), a real
  phone or gamepad for the new prompt, the engine against a crowd of the dead; nobody has listened to the sounds.
- **Still plain blocks:** the ropes of the first gate, the camp's bench and chest, watch fires, the campfire, the pyre, the well, market
  stalls, the tavern's tankards, the mangers.

## Version 0.54.0 — Moonlight and models, the dead that walk with weight, hits you feel, a run that can be finished

What the developer asked for (2026-12-24): three things judged necessary and two about the design and the map; look at the
areas, complete them, make them again with more precision; much better animations.

- **Design 1, the light and the surfaces** (`configs/Look`, `tools/ApplyLook`, `tools/ApplyMaterials`): a night sky of our own,
  moonlight with shadows, own surfaces for thatch, plaster, planks and bark; nearest lights carry the shadows.
- **Design 2, models instead of blocks** (`tools/blender/make_props.py`, `tools/DressProps`): stakes, dead trees, the kings of
  the forecourt, fire baskets, tents, wheels, the carriage, tower roofs, flags, hedges, rubble. Crates, barrels and sacks
  that are searched are models with one thin warm edge (`Domain/PropModels`).
- **Necessary 1, the movements of the dead** (`Shared/Anim/ZombieMotion`): springs and planted feet instead of a looped walk;
  hips over the standing foot, a head that follows you, falls that come to rest on the ground.
- **Necessary 2, hits** (`configs/HitFeel`, `HitFeelController`): the blade stops a moment in the body, the body is pushed the
  way it was struck. Modelled faces, bodies and soldiers' kit (`make_heads`, `make_body`, `make_kit`, `tools/zombie/Kit`, `Body`).
- **Necessary 3, the run from start to end**: after area 2 the run ended by itself; now it goes on through all nine. A new
  death screen (`UI/DeathUi`); a fallen player lies on the ground (Roblox switches the joints off at death: they are switched
  on again, server and clients); "Ride again?" after everybody has fallen; when the move to another place fails, the party
  goes on from the last camp (`RunSettlement`).
- **Seen in play**: the four falls, the death screen, leaving, riding again, a failed move, a made-up party of four, and the
  castle driven through areas 1 to 9 by a test tool. The stone thrower of area 8 had two beams turned by ApplyMaterials;
  they are turned back and the tool leaves them alone (not played again after that).
- **Not finished**: the scribe of area 9 (stands with his back to the desk, dead face, hands too pale); two living faces are
  begun in `make_heads.py` (`man`, `elder`) but have black spots at the nose and are not in the game. The way out of area 9
  (key, door, stair, leaving) has not been walked. A real second player was never tried.

## Version 0.53.2 — A jump and a landing in the same quiet boots

- The steps became quiet boots in 0.53.0, but a jump and coming down again still had Roblox's own plain sounds (0.65), far
  louder than the steps round them. Now the same boots push off lightly (0.18) and land with both feet, lower and duller, by
  the time spent in the air (an ordinary jump 0.30, a long fall up to 0.60), for every player, heard only near
  (`configs/Audio.Steps`: `JumpMult`, `LandMult`, `LandPitch`; `BodyAnimController.onAir`, `AudioController`).
- Roblox's step, jump and landing sounds go to a sound group whose volume is 0 (`TLK_Silent`): its script sets the landing's
  volume itself at every landing, so turning the sound down would not have held.
- Seen in play: a jump standing and a jump walking, each a push and a landing, steps before and after; all tests pass.
- **Proposed, not in the game**: a prize for each of the twenty stops of the road to level 100 (`docs/systems/Profile.md`).

## Version 0.53.1 — Everybody walks as the Ranger

The developer chose the second movement set (2026-11-15), after watching the three in `docs/media/moves` (videos rendered
from the game's own clips by `tools/blender/render_moves.py`): the RANGER, low and quiet, the knees always a little bent,
long soft steps rolling heel to toe, the chest forward, the run long and low (`configs/Movement.Style` 1 -> 2). Seen in play
("set 2 (Ranger)"); FL saved v257, Hub synced and saved (not published).

## Version 0.53.0 — Sounds measured: even letters, the lightning's crack, boots on the earth, no groans, no blade at the start

What the developer asked for (2026-11-15): check the sounds so they can be heard (some letters loud, some not heard at
all: make the letters medium to high); take away the zombies' sound; one general sound in the game, at a good level
(players can turn it down); the crack of lightning with the white flash, besides the rolling thunder; a very quiet sound
of boots when someone moves (many players will hear them all); take away the blade heard at the start.

- **A way to "hear" without ears** (`tools/SoundMeter`): each clip is played silently into an AudioAnalyzer and its
  loudness read every frame: the peak, the mean, and the moments it strikes. What it found:
  - the typewriter is ONE strike, 0.043 s into its clip; the letters played it cut at 0.07 s, and a sound starts a frame
    or two late: some letters got the strike, some got nothing. Now every other letter plays the whole strike, at an even
    0.55 (a medium-high loudness of 0.45);
  - the leather book strikes 0.85 s in: the name's sound came almost a second after the name. It starts at 0.78 s now;
  - the far thunder is quiet by nature (peak 0.19) and was lost: 1.8 now; one of the two swings was nearly silent (0.14)
    and is gone;
  - every volume in `configs/Audio` is now the loudness wanted divided by the clip's own peak (written beside each).
- **The lightning**: a sharp hissing crack (Pro Sound Effects, it cracks 1.4 s in: played from 1.3 s) WITH the white
  flash, then the thunder rolling 0.7 s after; in the arrival scene and on the loading screen (`IntroCinema`, `TitleScreen`).
- **Boots on the earth**: at every footfall of every player (the walk's own step: `BodyAnimController.onStep`), a foot
  stomp, low and dull (pitched down), VERY quiet (0.22 of a clip whose peak is 0.3; running a little louder, crouched
  hardly anything), heard only near (26 studs). Roblox's own plain footstep is silenced. Seen in play: six steps in 2.5 s
  of walking, left and right in turn.
- **No groans**: the dead's sound is taken away.
- **No blade at the start**: the sword the game draws by itself (a new body, the end of the arrival scene) makes no sound;
  only a sword the player draws does. Seen in play: the scene ended, the sword came back, no sound.
- **The world's sound** (the far drone and the wind) is raised to a level that is heard (0.55 and 0.45: mean loudness
  about 0.03); the blows, swings and the title sit above it.
- 341 of 341 tests pass in a fresh run; FL saved v256; Hub synced and saved (not published).
- **Not heard by a person yet**: the levels are measured, not listened to.

## Version 0.52.0 — Sound you can hear, the party on the hill in its own ways, the sword put away for the scene

What the developer asked for (2026-11-15): the sword hidden while the arrival scene plays; sound effects ("it has nothing
so far"), a very light one as the letters are written, one with the lightning, sound in the game in general; the
speaker's name over the face picture (letters alone, as wide as the name needs, the nickname, not the account name), the
face picture smaller and lower; the party doing something while it waits on the hill, not only one of them speaking: the
three in front speak (chosen at random), all are seen in general, the camera closes on the one who speaks, they do not
stand side by side and each waits in a way of their own.

- **Why nothing was heard** (measured in play): every sound loaded and played, at 0.035 to 0.16 of full: inaudible. The
  far drone and wind are now 0.22 and 0.15, a blow on the dead 0.4, a sword drawn 0.26 (`configs/Audio`).
- **New sounds**, all from Pro Sound Effects (Roblox's licensed library, free in any experience):
  - a blade through the air at every swing of every player, heard by all near (`AudioController`, `BodyAnimController.onSwing`);
  - the dead groan now and then: one within 70 studs of you, at random, every 3.5 to 8 seconds, slowed and low;
  - the screen's own (new `Client/UI/Sfx`, `configs/Audio.Ui`): a typewriter key, cut short and very light, every third
    letter of a line; a leather-bound book opening when a speaker's name appears and when the pack opens; a deep far
    blow as the title rises; thunder half a second after each lightning flash, in the scene and on the loading screen.
- **The sword is put away** while the scene plays (and a sword drawn late, by a slow load, too) and given back after it
  to whoever had it out (`IntroService`, `WeaponVisualService.setDrawn`). Seen: drawn nil in the scene, true after it.
- **The name over the face**: the speaker's nickname as they wrote it (Roblox's display name, no longer in capitals), in
  gold letters alone over the face picture, made smaller to fit when it is long; the picture smaller and down to the
  foot of the box; the words to its right (`UI/IntroUI`).
- **The party on the hill** (`IntroService`): eight places, loosely grouped and none in a line, three in front and five
  behind (a ninth and more further back); who stands where is shuffled each time; the three in front are the ones who
  speak, the lines going round them in a shuffled order, so the face and over-the-shoulder shots close on each of them in
  turn. Each place has a way of waiting, played on every screen (`ScenePose` on the character; `PlayerMoveAnims` SCENE
  POSES, `BodyAnimController`): weight on one leg with a hand on the hip, arms folded, kneeling with a forearm on the knee,
  a hand shading the eyes, sitting on the ground with the arms on the knees, crouched, both hands on the hips, turned to
  look back at the others; all breathing. The front ones stand or kneel (their faces are filmed); sitting and crouching
  are for those behind. Feet on the ground, measured with tools/Filmstrip (`moves`: one pose per body).
- 341 of 341 tests pass in a fresh run; both places build; FL saved v255, Hub synced and saved (not published).
- **Not seen**: the party of several on the hill (a test in Studio has one player: the eight places and the turns of the
  three speakers are not yet seen with eyes); how loud it all is to a listener (the volumes are measured, not heard).

## Version 0.51.0 — The arrival scene: a face that has a head, a struck-gold title, a leather page for the words

What the developer asked for (2026-11-14, item 13 of the long brief, taken on 2026-11-15 when they said "go on with more of
what I asked"): a much nicer intro, the buttons, the animation.

- **The face shot showed a body with no head** (`Client/Controllers/IntroController`). In first person your own head is
  hidden from your own eyes, and while a scene holds the camera Roblox stops updating that: the shot of the speaker's face
  was a headless chest filling the screen. While the scene runs every part of your own body is now shown; the eyes hide
  the head again by themselves when the scene ends. The face shot is a little wider and higher (`UI/IntroCinema`), so the
  head no longer touches the black bar.
- **A breath of dark at each cut**: a hard cut from a pan to a face jarred; each new shot after the first now dips to dark
  for a moment (0.07 s down, 0.3 s up).
- **The title card** (`UI/IntroUI`): the name in gold struck in metal (light at the top, dark at the foot) with a dark
  edge, larger, set between two rules that draw themselves out from the middle; the line under it in italic bone; embers
  rising slowly out of the dark behind it, glowing as they rise, fading with the title.
- **The words**: the dialogue box is the pack's page of oiled leather (stitched, iron at the corners, a little see-through),
  the speaker's name struck in gold on an iron plate over the words, the face in an iron frame with a gold edge, the line
  with a soft dark edge so it reads on any shot. The box rises into place and fades out, instead of blinking on and off.
- **SKIP** is an iron plate (as the HUD's) with its gold edge; the fill that rises while it is held runs from ember to gold.
  It still says only SKIP and still has to be held.
- A gold hairline along the inner edge of each black bar, fading at the ends.
- **No stalls measured**: 8 seconds of play in the Outer Ward with the dead about, in Studio (server and client in one
  process): no frame over 100 ms (worst 52, 36 frames a second on average), the server's step under 10 ms every time.
- Seen in play: the title card, the castle shot with the bars, the face shot with the name plate. FL saved v253, Hub
  synced and saved (not published).
- **Not done / not seen**: the drawn sword is in the hand during the scene and crosses the face in the face shot (the
  weapon could be put away for the scene); the scene on a phone; two players (the votes' dots, a friend's face).

## Version 0.50.0 — A real crouch, feet on the ground, a true forward roll, a sword that is felt

What the developer asked for (2026-11-14, item 11 of the long brief, taken on 2026-11-15: "yes, the movements"): the best
sword animations, and crouch, run, walk and Q-roll animations; better movement.

- **A way to SEE a movement whole** (`tools/Filmstrip`): a row of the game's own square body, each at the next moment of a
  clip, from the side through a long lens, with numbers: how high the lowest foot (or, `whole`, the lowest point of the body)
  is over the floor at each moment, how high the head reaches. Every change below was measured with it.
- **Feet on the ground** (`Shared/Anim/PlayerMoveAnims`, `ground`): the square body's leg seats are written in the module and
  the height of a sole is worked out for any pose; every gait (walk, run, back, sides, the still stance) now sets the hips
  exactly as low as the planted foot needs. Measured before: the run's foot was 0.33 over the floor at the heel strike and
  0.11 in it at mid-stance, the still stance 0.1 in the floor; now 0.00 on every planted sample. A run leaves the ground
  only between two steps, on a short arc. The running fists come to the chest, not the chin.
- **A real crouch** (Ctrl): the body is no longer made half its size. The Humanoid lowers the hips by `HipDrop` (0.95,
  `Server/World/CrouchService`, `configs/Crouch`) and the clips fold the legs under them by IK (each foot set on the floor
  where the step puts it, flat while it bears the weight), tip the pelvis and the chest forward (45 degrees), sit the hips
  back and lift the head to look ahead; the eyes go down and ahead with the head (`ViewController`, `EyeShift`). The same
  build gives the still crouch and the crouched walk ahead, back and to each side. Seen in play: hips 1.05, the body 3.6
  high, nothing shrunk. A real crouch is taller than the half-size body was (4.0 at its highest), so **the cellar's crawl
  was raised from 3.4 to 4.3** (its roof slabs, posts and beams in the place; `tools/BuildCellar`); a standing body still
  cannot pass. `Tests/Crouch.spec` checks that the config and the clips agree.
- **A true forward roll** (Q): measured, the head went 2.4 studs into the ground at the top of the turn and the feet half a
  stud at the landing. The tuck is curled tighter (chin on the chest, the back round) and the hips' height at every key is
  now the one that puts the lowest point of the whole body on the floor: the hips go up and over the shoulders, the back
  rolls along the floor, and the body comes up through a crouch.
- **The sword, felt** (`ViewController`, `BodyAnimController`): every cut leans the picture with the blade, one way for the
  first cut and the other for the second (they cross, as the blade does), and the eyes go a little into the blow. In your
  own view the sword sits lower and further right, and only the sword arm is moved aside (the free arm had come up into the
  bottom-left corner as a grey block). The developer's own cuts are kept number for number.
- 341 of 341 tests pass in a fresh run; both places build; FL saved v252, Hub v317 (not published).
- **Not done / not seen**: a friend's crouch and roll seen from another player's screen (needs two players); the jump and
  the fall were not reworked; the three movement sets are still waiting on the developer's choice (set 1 is in use).

## Version 0.49.0 — The HUD in iron and the pack in leather

What the developer asked for (2026-11-14, item 12 of the long brief, taken first on 2026-11-15: "first the HUD and the pack"):
a much better, realistic UI (it looked fake), a better pack, sharper, wilder, darker pictures, nothing for little children.

- **Rendered surfaces, not flat frames** (`tools/blender/make_hud.py`, `assets/Icons/hud`, six images uploaded and registered in
  `assets/manifest.json`): a blackened iron plate with a rivet in each corner, pitted and scratched (9-sliced: `Theme.ironPlate`),
  and a page of dark oiled leather with a raised welt, stitching and an iron bracket at each corner (9-sliced: `Theme.leatherPage`).
  New in `Theme`: `Art`, `Iron` (the iron, the groove, the ember edge, bone for small numbers), `metalText` (letters lit at the top,
  dark at the foot), `barShade`.
- **Pictures for the edge buttons** (`Icons.PICTURES`): a soldier's leather pack with straps, iron buckles and a bedroll; a great
  helm with a cold light behind its slits (the Muster Roll); a grey iron cog (Settings); a worn gold penny with a long cross (gold
  everywhere it is counted, in the Hub too). Picture only, no word, black plate with a dark-grey edge: the rule of 2026-10-30 holds.
- **The health bar** keeps what the developer chose (green, yellow, orange, red, and the percentage) but sits sunk in an iron rim,
  shaded like a liquid in a glass, with a mark at each quarter; a pale trail holds where the health was for a moment after a blow
  and then sinks to it; under a quarter it beats slowly. **The stamina bar** keeps its blue, in the same rim, with a mark where
  one roll's worth ends. Both a little higher (`configs/Hud`), so the rims clear the area's name.
- **The weapon bar**: places of riveted iron, larger pictures (48 px), the weapon in hand edged like iron hot from the forge with a
  glow rising from its foot (no more gold edge). **The area's name** is gold struck in metal, a little smaller.
- **The pack**: the leather page, the title in struck gold, the coin picture, and under the purse a socket for each place in the
  pack (16), filled in bronze as it fills, in red when it is full; the Hub's inventory has the same page without the sockets.
- Seen in play in both places (FL v246, Hub v316, saved, not published). The Hub had not been synced since 0.47: it now has the
  0.48 scripts too.
- **Not done**: the player's sword, walk, run, crouch and roll animations and the movement; the phone-only buttons (crouch, run,
  roll, lantern, attack) keep their drawn pictures on the new iron plates; the item cards inside the pack keep their walnut look.

## Version 0.48.0 — The dead move in the published game, hands that close on what they hold, the King and the Hollow Knight remade, the gate at the loading screen

What the developer asked for (2026-11-14): fingers that touch exactly what a zombie holds; the crawlers more upright, the right
arm cut off and bloody, the left shorter and reaching, one pull at a time, no pole in the hand; the spearman's pole shorter, real,
held right, with a good animation; the Hollow Knight's sword smaller, all his clothing off, far more realistic armour of many small
pieces and a frightening helm; the King without a bow, a head the crown sits on exactly, a taller thinner crown, no armour, a
brown overcoat with gold and a little white, a cape exactly his height, cloth that moves when he moves, a realistic bordeaux shield
he defends with and a sharp sword with an effect; the Huntsman's horns real and darker, his spear a little shorter and real; very
quiet sounds (a hit, the night, a sword drawn); the camera fixed in full screen with the mouse held, no field-of-view setting, the
weapons out of the player's way (the bow to the right on his own screen); the loading screen with players loaded of the party, a
30-second gate, 7 seconds for the assets once everyone is in, a late player joining the intro where the others are, no one in
after 2 minutes into the first area, and a much richer, darker picture.

- **The dead finally move in the published game.** Their clips were KeyframeSequences registered with KeyframeSequenceProvider,
  whose ids "cannot be used outside of Studio": in the live game they stood still. `ZombieAnimController` now plays them with
  `ClipPlayer` (the joints' Transform at PreSimulation, as the player's body since 0.45): layers (base, hold, action,
  overlays), every frame within 55 studs, every second within 105, every third to 170.
- **Hands that hold** (`tools/zombie/Grip`): the fingers are rebuilt in three phalanges round the haft, every one laid on a line
  tangent to the haft (touching it at one line: no gap, not inside); measured 0.007 studs from the shaft's axis line to the fist.
  `tools/zombie/Hold` + new `Shared/Anim/ArmIK` bake the arms so the fist is exactly on the grip (`ClipPlayer.reach` is written
  for the square player body and missed by a third of a stud on the dead). At runtime the second hand of a two-handed weapon is
  put on its `Grip2` every frame, so it stays on the haft through any clip.
- **Weapon attacks by path**: a spear thrust, the knight's cleave and sweep, the King's cut and two-handed cleave are written as
  the WEAPON's path in the chest's space (`ZombieAnims.GRIPS`); the arm is solved to it each frame. The King's block lifts the
  shield across his front (`Guard`).
- **The second crawler** (`Domain/CrawlerBody`): legs on the floor, chest up, head looking up at you, the right arm cut above the
  elbow (a dark wound, the bone, a slow drip), the left forearm shorter and held up toward you; it crawls one pull at a time (the
  body stays while the hand reaches, then lurches up to it), speed 6 (a walking player is 16); its own grab; no ladle.
- **Real arms from Blender** (`tools/blender/make_arms.py`, asset arms_v1): a 7.6-stud spear, a boar spear, a hand-and-a-half
  sword, the King's arming sword (gilded cross, gold-wire grip, star pommel; a cold trail, frost motes and a faint light), a bordeaux
  heater shield with a gold rim, rivets and the star in relief, a crown made to the King's head (24 radii measured round it: the
  rim rests on the head), an antler.
- **The King and the Hollow Knight remade** (`tools/blender/make_garb.py`, asset garb_v1; `tools/zombie/Garb`, `Outfit`): the King
  in a brown wool coat with gold braid and buttons, ermine collar and cuffs, a belt, an eight-panel skirt and a six-strip bordeaux
  cape (cloth on joints, swayed by springs from his motion: the cape streams back as he walks and swings on a turn); the knight in
  blackened plate (cuirass with a keel, plackart, gorget, faulds, tassets, pauldrons, couters, vambraces, cuisses, poleyns,
  greaves, sabatons), a bascinet with a hound-skull visor whose eye slits glow cold, a mail aventail; his clothing gone.
- **The King's fight** (`Trial/King`): no bow; the shield comes up when someone comes at him from the front and a blow on it does
  15%; the second face rains ice on marked rings instead of arrows; in the last face the shield cracks and falls, the cold in the
  blade burns brighter; at the end the crown slips from his head and rolls.
- **Quiet sounds** (`AudioController`, `configs/Audio`): a low drone and a far wind under everything, a muffled thud at a zombie
  that is hit, a light sword drawn from its scabbard. (An ElevenLabs set made for the game was asked for; its free queue was busy.)
- **The camera**: one field of view for all (the Settings row is gone); the mouse is put back in the middle every frame in first
  person when nothing asks for it free (full screen, alt-tab, Roblox's menu); a panel that closes gives it back within 0.1 s.
- **Your own arms aside**: in first person with a weapon out, your OWN client draws both arms swung together down and to the right
  (`BodyAnimController.viewOffset`); friends see the true pose.
- **The gate** (`IntroService`, `Loading`, `TitleScreen`): at most 30 s for the whole party (its size from the teleport data),
  at most 7 s more once everyone is in, at once if all have loaded; a player who arrives during the scene joins it at the same
  moment; one who arrives more than 2 minutes into the first area goes back to the lobby. The loading screen is new: a blood moon,
  a ruined fortress in silhouette with burning windows, fog, crows, embers, lightning; THE LAST KINGDOM; Waiting for players X / Y;
  an hourglass with Starting in; the assets.
- **Weapon pictures** rendered from modelled weapons (`tools/blender/make_icons.py`, `assets/Icons/weapons`): a dark war sword, a
  barbed spear, a war bow; `Icons.PICTURES` takes their ids once uploaded.
- **The Huntsman's horns** (2026-11-15): his stag skull was one generated mesh; Studio's segment_mesh split it into the skull
  and the antlers (the split parts come turned half round, as glTF imports do), the antlers were darkened to a deep brown with a
  grain (Wood), the skull kept its bone. A modelled pair (asset antlers_v1) was made and left out: thinner than his own.
- **Checked in play (2026-11-15)**: the four in the court: the spearman, the knight, the King and a crawler hold their weapons,
  wind up and strike along their paths (the spear thrust, the knight's blade over the shoulder, the King's cut with the shield
  forward, the crawler's lunge at the floor); the King's cape streams back as he walks; the weapon bar shows the new pictures; the
  loading screen (shown by hand with 2 / 4 and 23 s) draws as meant; a clean boot (85 server, 31 client modules). The King's
  sword trail drew a white sheet: made fainter and bluer. Saved to Roblox v245, not published.
- **Not done**: the player's own sword, walk, run, crouch and roll animations and the movement were not reworked; the HUD and the
  pack were not restyled beyond the weapon pictures; the gate was not tried with two players; the sounds were not listened to.

## Version 0.47.0 — Seven looks for the dead, a real skeleton arm, walls that touch exactly

What the developer asked for (2026-11-14): take the dead the game has and make them better, in seven looks shown eight kinds at a
time; a very realistic skeleton from the middle of the arm down (no skin, no blood) instead of fingers made badly; walls that meet
with zero difference (no gap, no overlap); everything for The Last Kingdom, and a more frightening game.

- **Seven looks** (`docs/systems/ZombieLooks.md`, `tools/zombie/*`): the Garrison (kept), the Ossuary, the Cinder, the Rime, the
  Drowned, the Faded Court, the Shrouded, each photographed on the same eight kinds (crawler, shambler, runner, spearman, hollow
  knight, the King, the Doctor, the Huntsman). Sent as pictures; nothing is in the game until the developer chooses.
- **A real skeleton arm** (`tools/blender/make_bone_arm.py`, Blender headless): radius, ulna, carpals, metacarpals, phalanges; right
  and left; uploaded as asset 99818223615911 (`assets/manifest.json`: `bone_arm_v1`). `tools/zombie/Bones.luau` fits it to any body
  and also builds the shin and foot. Roblox's glTF importer turns a model half a turn about Y: undone in code.
- **Walls that touch exactly** (`tools/SeamAudit.luau`, `docs/systems/SeamAudit.md`): scan, mend and a before/after proof that no
  floor moved. Chambers 1 to 9 and the shell: about 2,500 cracks, shallow overlaps and fighting faces closed (meeting exactly:
  about 800 before, about 6,700 after); 0 of 175,000 walking heights changed. Forgotten Lands saved as version 229; not published.
- **The register and the first upload:** the three `rock_wall_08` maps (CC0) are on Roblox and in the register (phase 0 closed);
  the upload folder was approved by the developer. Rule 7 of `docs/Pipelines.md`: every task starts by naming which installed
  tools it uses.

## Version 0.46.2 — A friend's head turns (found with two players), the structure for building

- **Fix: a friend's head never turned.** First two-player test (Studio local server, two clients): while one player looked 55 degrees
  up, the other's screen showed the waist at 17.8 degrees and the neck at 0.0. `ClipPlayer.rig` took a body on as soon as the torso
  and hips had arrived, and a neck joint whose attachments had not streamed in yet was left out for ever. Now the rig counts its
  joints (`count`, `complete`), `BodyAnimController` waits up to 5 s for a whole body and looks again every 0.5 s until it is whole.
  Measured after: neck 29.1, waist 17.8 degrees; a picture of one player seen by the other. New spec (341 pass). Recipe for the
  two-player test: `docs/Pipelines.md` (9).
- **The structure** (`docs/Pipelines.md`, new): the rules for every pipeline, where files live, nine pipelines with what is VERIFIED
  and what is not, the capability matrix, the order of building (phases 0 and A to F) and a definition of done. `assets/manifest.json`
  + `tools/assets.js` (the register of everything on Roblox, with source and licence; the 40 item assets backfilled),
  `tools/textures/polyhaven.js` (CC0 PBR maps into `assets/Materials/`), folders `assets/Models|Materials|UI|Concept`.
- **Tools checked** (`docs/Tooling.md`): Figma file "The Last Kingdom - UI" made and the 28 colours of `Theme.luau` written into it as
  variables; Hugging Face connected (`invoke` is off: Gradio setting); ElevenLabs covers voice only; Poly Haven fetch works; the
  upload of a texture is blocked until the developer adds the project folder to Studio's approved upload directories.
- Both places saved to Roblox (Forgotten Lands 218, lobby 310); nothing published.

## Version 0.46.1 — No body armour, the arrival scene stands still, the 3D toolchain

What the developer asked for (2026-11-13): "when I said armour I meant a SHIELD in the left hand; take out all the armour
the player wears and put nothing in its place until I say"; the arrival scene must show the player (the face kept turning
and the camera work could not be watched); a better toolchain for real 3D, animation, UI and effects.

- **Body armour removed** (`World/GearService`, `configs/Gear`, `Shared/Net`, `Client/UI/Icons`, `SettingsUI`,
  `BodyAnimController`, `Shared/Anim/PlayerActionAnims`, `Tests/Gear.spec`; `Client/Controllers/GearController` deleted):
  no F key, no putting plate on and off, no bundle on the back, no swap line, no armour clips, no armour icon, and the
  25% turned aside / slower breath are gone. The back carries the spear, the bow and the quiver (always). The shield is
  not built (`docs/systems/Gear.md`). F is free. The Studio places had `GearController` deleted by hand.
- **The arrival scene no longer spins the body.** Measured in play: while the scene's camera (Scriptable) panned and cut,
  Roblox's first person turned the body to face wherever the camera looked: up to ~100 degrees a second, a whole turn in
  a few seconds. `ViewController.pinBody` holds the body (`AutoRotate` off) while the camera is not Roblox's own, and
  turns the eyes to where the body already faces when it comes back. Measured after: the body moved 0 degrees through
  the scene (the camera made a 164-degree cut); 3 degrees once when the eyes came back.
- **The 3D toolchain** (`docs/Tooling.md`): Blender 5.3 and its MCP, Context7, 14 Roblox and Blender expert skills (from
  `scenario-labs/skills`), what is true of each tool the developer named, and a first sword made by script
  (`tools/blender/make_sword.py`: 4 parts, 6,252 triangles, 5.06 studs long, a wound grip and a fullered blade; not uploaded).
- **luau-lsp 1.70.1** installed and `tools/TypeCheck.ps1` added: the project's type check without Studio (baseline 932
  warnings, strict-mode noise; none a real bug in the new code). Blender MCP verified (starts, lists 10 tools); Context7
  added; Figma offered as a Connect card. The VFX Studio plugin DOES exist on the Creator Store (free, 95%): not installed
  yet, Chrome is not signed in to Roblox. An earlier note in `docs/Tooling.md` said it did not exist; corrected there.
- **After the restart** (`docs/Tooling.md`, "State after the restart"): Context7, the Blender MCP (`tools/blender/StartBlenderMcp.ps1`)
  and Figma are connected; Poly Haven answers; VFX Studio installed in Studio (its web access denied); four more Roblox skills;
  both places saved and checked from inside Studio.
- 340 specs pass (one new). Both places build and the castle boots with no errors of ours.

## Version 0.46.0 — First person, the weapon bar, the spear and the bow, armour on F, Settings in three pages

What the developer asked for (2026-11-10): the animation of the whole game (the bow, the spear, the sword, the armour);
square bodies for everybody; the armour on F; ONE thing on the back, the armour or a small quiver; the weapons on a bar
of our own at the bottom, chosen with the mouse wheel; the whole game "full screen" as DOORS is (through the eyes, the
mouse always held, L lets it go, friends see your head turn) with an opening that puts the player in the mood; the
lantern hung at the left hip from a small line shown while the mouse is free; Settings in pages (performance with no
small print, a page of keys), two or three new settings, a LOW that looks low, and a quality that can only be lowered
inside a run, with "Are you sure?" and crosses; Ctrl crouches; and the Q roll must stop catching.
Designs: `docs/systems/FirstPerson.md`, `docs/systems/Gear.md`; `docs/systems/Movement.md` and `Settings.md` updated.

- **First person** (`configs/View`, `Client/Controllers/ViewController`, both places): `LockFirstPerson`; your own body
  drawn below the neck; the eyes' step with the feet, a landing's dip, a dash's dip and wider view; the field of view
  from Settings; a 4-pixel dot. **L** frees and takes the mouse; any screen that shows a button frees it by itself.
  While L has it free, small lines of things to do stand above the weapon bar (`ViewController.chip`). The look is sent
  12 times a second on an unreliable event (`LookSync`) and every client turns that player's chest and head; the head
  also runs ahead of a turning body. The eyes open on the place after the arrival scene (castle) or the title (lobby).
  The old mouse lock switch is gone (`CameraController` holds the zoom at the eyes).
- **Why the roll caught, and the fix.** Measured on the old build: the body rose 1.5 studs in every roll. It turned over
  INSIDE its own collision box (head and chest hit the ground half way round) and its facing was set by hand each time.
  Now your own body is only carried (`MovementController`); the tumble is drawn on the other players' screens, the way
  the body really goes (`PlayerMoveAnims.rollHips`); the eyes dip. Measured after: 0.57 s, 19.6 studs, never under 21
  studs a second, rise 0.01.
- **The bodies** (`Client/Controllers/BodyAnimController`, new; `MovementController` keeps only the run, the dash and the
  bar): the walk and the run EVERY WAY (forward, back, both sidesteps, blended by where the feet really go: the body
  faces where the eyes look), ducked versions, a shuffle when turning on the spot; then the hands (a hold, the one move
  being done), the look, two hands put exactly ON a weapon, and an ease from whatever was showing.
  `Shared/Anim/PlayerMoveAnims` (+ back, side, ducked clips), `Shared/Anim/PlayerActionAnims` (new: the sword's guard
  and two cuts kept number for number, the armour on and off, the lantern held up; and TRACKS for the spear and the bow:
  where the weapon is, key by key), `Shared/Anim/WeaponPose` (new: works both arms out from a track),
  `Shared/Anim/ClipPlayer` (+ a pose worked out with no body touched, `reach` = a hand put on a point, `level`, bones
  written "+Bone" are added to the walk, an ease is the one a pose is ARRIVED at).
  `WeaponAnimController` and `SwordAnims` are retired (kept as reference in `assets/Animations/`): their clips needed a
  registered KeyframeSequence, which the Roblox reference says does not work outside Studio.
- **Square bodies** (`Server/Services/AvatarService`, both places): everybody's torso, arms and legs are the plain
  blocks at one size; head, hair, clothes and colours stay theirs. The castle spawns with it (`DeathService`); a body
  spawned any other way is squared once it stands. `AvatarService.waitReady` (a body is announced before it is in the
  world: checking at once said "gone", and nobody had weapons).
- **The weapon bar** (`UI/WeaponBar`, `CombatController`, `World/WeaponVisualService` rewritten, `configs/Gear`,
  `Domain/GearModels`): sword, spear and bow are all ON the body (hip, back, back) and one is in the hand; the wheel
  or 1 2 3 chooses, the same number puts it away. Models are put together at spawn from the sculpted kit the dead use.
  Who holds what is two attributes on the character (`Weapon`, `WeaponDrawn`).
- **The bow** (`World/RangedCombatService`, `configs/Weapons.hunting_bow`): hold to draw, let go to loose where the dot
  is; a real travelling arrow through `ProjectileService`; the longer the draw (to 0.8 s) the harder; the string and
  the nocked arrow follow the draw. Kept off the forge (`Forge = false`) and out of the Might rating.
- **The back** (`World/GearService`, `GearController`): the armour or the quiver. F puts the armour on, piece by piece
  with a clip, and takes it off: worn, a quarter of every ordinary blow is turned aside and the bar fills a tenth
  slower. The quiver holds 16 arrows (24 at most; an empty one takes a bundle of 8 from the pack). The change between
  the two is a line shown while the mouse is free.
- **The lantern** (`LanternService`, `LanternController`): "Hang the lantern on your belt" / "Take the lantern in your
  hand" while the mouse is free; a spear or a bow hangs it up by itself. The shutter moved from F to **G**.
- **Settings** (`UI/SettingsUI` rewritten, `Shared/PlayerSettings`, `SettingsService`, `GraphicsController`,
  `configs/Graphics`): pages GAME (FIELD OF VIEW 60 to 100, HEAD BOB, HOLD TO CROUCH), PERFORMANCE (GRAPHICS, SHADOWS,
  no small print), KEYS. In the castle a quality can only be lowered: the ones above are crossed out and lowering asks
  "ARE YOU SURE?" (YES / NO); in the lobby it is free. LOW now looks low: plain colours (every material smooth
  plastic, no surface pictures), a fifth of the particles, half the far lights; MEDIUM loses the fine surface pictures.
- Crouch is **Ctrl** (C still works), toggle or hold by the new switch.
- Tools: `tools/PreviewPose` (one moment of any clip on a body in a booth, seen from outside or from its eyes),
  `tools/SyncFromBundle` (scripts into a place from one model file: the Studio assistant can no longer read 127.0.0.1).
- Measured in play (castle): the dash above; walking 16 with the eyes stepping 0.03, running 24 with the view 4 degrees
  wider; F put 16 pieces on and took them off; the bar chose each weapon; "The quiver is not on your back." with the
  armour carried; with the quiver two arrows loosed (16 -> 14), each a projectile; the mouse freed by L, the line
  pressed, the Settings pages and the question seen. 339 specs pass (new: `Gear.spec`, 8; `PlayerSettings.spec` +1).
  The lobby boots the same code with no error.
- NOT seen or not done: a spear thrust and a sword cut in motion from outside; two players at once (a friend's head
  turning, a friend's roll); a phone (it has buttons for the blow, run, dash, crouch; the lines of the free mouse have
  no touch way in yet); Low and Medium on a weak machine; a true bent-knee crouch (the body is still made shorter);
  sounds. The lobby was only booted, not walked, after the change (the screen was locked).
- During testing a play session was left running while the work was interrupted: the dead killed the test body, the
  run was lost and the session went to the lobby. The developer's profile may show one lost run from it.

## Version 0.45.0 — One walk for everybody, running with stamina, the roll on Q, the mouse lock

What the developer asked for (2026-11-05): everybody walks the same, like "Command An Army"; Shift runs with stamina (6 s,
fills after 1 s, full in 15 s), a blue bar under the health bar; Q rolls (a tumble, head under) toward the keys held, 1.5 s
of the bar (four rolls on a full bar), quicker than walking and a little further; no back-step; Roblox's Shift lock out and
our own mouse lock with a small dot in Settings; three whole movement sets to choose from. Design: `docs/systems/Movement.md`.

- `configs/Movement`, `Shared/Stamina` (+ `Tests/Stamina.spec`, 8 tests), `Server/Services/MovementService` (both places:
  the bar, the run's speed claim, the roll's cost; Roblox's Shift lock off), `Client/Controllers/MovementController` (the
  bodies, Shift, Q, the bar, the mouse lock and its dot, phone buttons), `UI/StaminaBar`, `UI/Icons` run and roll, a MOUSE
  LOCK switch in `UI/SettingsUI` kept in `profile.settings.mouseLock` (`Shared/PlayerSettings`, `SettingsService`).
- `Shared/Anim/PlayerMoveAnims`: three sets (the soldier = the Command An Army walk on R15, the ranger, the veteran), each
  idle, walk, run, jump, fall; one shared roll, sit, climb. Set 1 is in use; workspace attribute `TLK_MoveStyle` switches.
- `Shared/Anim/ClipPlayer`: plays clips written in code by writing the joints at `RunService.PreSimulation`. Found today:
  players' bodies use `AnimationConstraint` joints (only written before the physics step take effect), and the Roblox
  reference says registered KeyframeSequence ids do not work outside Studio. `WorkPoseController` moved to PreSimulation
  and takes AnimationConstraints too.
- Crouch is C only (Shift runs now). Crouching stops a run; no roll while crouched.
- Measured in play: 6.0 s of running at 24 studs a second, then 16 and no run until Shift is pressed again; the bar fills
  0.5 a second after a 1 s wait; a roll 0.59 s, 20.2 studs (walking 9.4, running 14.1 in that time), bar 6 -> 4.5; five Q
  presses = four rolls (4.5, 3, 1.5, 0). Mouse lock: mouse held, 4 px dot shown, camera over the shoulder, all undone when
  switched off. 330 specs pass in the Hub; both places build; the Hub runs the same movement.
- Not done: the developer's choice of set; a phone; two players at once; the dead's and the sword's clips in the published
  game (if the reference is right they do not play there: to be looked at).

## Version 0.44.1 — Plain stone, no moss, model trees, the wood's fence, smooth steps

What the developer asked for (2026-11-05), after walking the wood: take out every green moss piece on trunks and stones; replace
the "intense" photo stone (stones with black joints, sharp, bright, on many houses and in the wood) with plain stone, "like cement
with a few strokes"; make the wood's edge a simple fallen fence of a few sticks with a very tall invisible wall; trees like the
hills' bare wooden ones and dense trees with thin twigs, as MODELS, not blocks (overlapping textured blocks show the photo twice);
look at how the monsters move; find more FPS. Rules now in `docs/systems/Presentation.md` 1.2 (6-8).

- **Moss out.** 65 moss pieces on logs, stones and the fallen giant, 27 lichen pieces on headstones, and the moss skin on 2,158
  trunk and root pieces. The generated bark had moss baked in: the 580 pieces still wearing it are plain dark wood now.
  `BuildForest` and `BuildWards` no longer make moss or lichen.
- **Plain stone everywhere.** 2,555 parts (1,519 `TLK_Rubble`, 1,036 plain `Cobblestone` that the place drew with the
  `TLK_Cobbles` photo) are `Slate` in the castle walls' tone (old material kept in each part's `TLK_OrigStone` attribute); every
  cobbled road and yard (6,783 terrain cells) is `Concrete` ground; the Cobblestone override is cleared and the photo materials
  (and the moss and tree skins nothing uses any more) moved to `ServerStorage.Assets.Retired.Materials`. Every tool and the
  three runtime makers (`CampService`, `WinchService`, `Trial/Dig`) use Slate / Concrete now; `configs/Look` has Concrete colours.
- **Model trees** (`tools/ForestDress.luau`, kit `ServerStorage.Assets.ForestKit` from free Creator Store models, listed in the
  tool): 438 grown trees replaced in place by silver firs, oaks, leafless trees with thin twigs and copies of the hills' bare
  trees; the five hollow giants by big oaks; 7 crowns that touched the castle's stone became narrow firs (2 left out). 333
  blade-built ferns and 378 bramble balls became 711 mesh ferns. The grown trees are kept in `Retired.ForestTreesGrown`. Two store
  models carried a hidden UI script: only their mesh was kept.
- **The wood's edge**: a low broken rail fence (123 bays: 48 standing, 50 leaning, 25 fallen; 12 gone) on the line of the invisible walls
  round the outer wood; the walls now stand from y -20 to 300.
- **Smooth steps** (`ZombieAnimController`): an anchored root moved by the server reaches a client as jumps (the Huntsman: 0.72
  studs nine times a second). Every one of the dead is now drawn a little behind the server, between its last two places:
  measured in play, the Huntsman's body moved on 319 of 321 frames, largest step 0.09 studs.
- **FPS**: Workspace from about 100,300 parts to 67,856 (the wood alone from 37,765 to 5,317); `CanTouch` off on
  53,729 anchored parts nothing touches (no script uses `Touched`); shadows off on 1,947 small parts; 1,285 meshes set to automatic
  detail. Studio play on this PC: 110 FPS at the gate, 113 in the wood (this PC was already fast; the gain is for phones and weak
  PCs). 321 specs pass; both places build with Rojo; the Hub's scripts were brought level with disk (it lacked the forest files).
- The Hub had no photo stone. Its Chapel (8 parts, `tools/BuildChapel`) is plain stone now and the paths `tools/PaintGround`
  had cobbled (285 cells) are Concrete; the developer's own Hub buildings (11 Cobblestone parts in the blacksmith kit and
  House 1) were left as they are.
- Not done: the wood has not been walked start to end by a person; a phone test; a walking zombie's smooth steps measured (the
  test character was killed first; the Huntsman, the same code path, was measured).

## Version 0.44.0 — The King's Wood (area 6): a big dark forest, grown trees, a huntsman who sees light

What the developer asked for (2026-11-03): the forest in place of one area, big, with something practical to do, the sight short
again (the lantern from the catacombs carried up to and through it), a figure of its own, the dead's rot clothing for every figure,
very good design and decoration, and generated, very realistic trees. Design and reasons: `docs/systems/Forest.md`.

- **Area 6 is now the King's Wood** (the Great Hall's trial was one siege; the Inner Ward is still the big fight). Its 24 models
  were MOVED to `ServerStorage.Assets.Retired.Area6`, its trial is kept in `configs/RetiredTrials`. The wood broke through the west
  wall (between two buttresses, north of the side tower: broken courses, fallen stone; copies of every wall piece changed are in
  `Retired.Area6Wall`), runs across the old moat (the **Hollow**: the water taken out between two earth dams, mud, puddles, reeds,
  a sunk cart, a fallen giant across it) and on into an **outer wood** 300 by 240 studs. `AreaService` counts all of it as area 6
  ("THE KING'S WOOD", "Keep your light low."). Invisible walls behind the trees keep everyone in. Terrain backup:
  `ServerStorage.ForestTerrainBackup`.
- **The trees are grown, not generated.** Whole trees, a trunk and a log made with `generate_mesh` came out as toys (a stump with a
  face, a lollipop beech); the materials made with `generate_material` came out like photographs. So `tools/ForestTrees.luau` grows
  each tree from its own seed (oak, beech, spruce, dead, the orchard's fruit trees, hollow giants to hide in): a leaning,
  bending, narrowing trunk, a collar and roots diving into the ground, limbs that fork, leaf masses with broken edges, spruce
  boughs that hang; dressed in generated OakBark, BeechBark, ForestMoss, Foliage, SpruceNeedles. Trunks are blocks round the
  axis, not cylinders: Roblox wraps a material round a cylinder, so the bark's furrows ran round the trunk (seen, and a "sideways"
  material did not help). About 440 trees, ~38,000 parts in the wood; 81 FPS in a Studio play test with all of it streamed.
- **The ground**: forest floor, moss and worn paths are generated materials on terrain bases nothing else in the place uses
  (Salt, Pebble, Asphalt), so the yards elsewhere are untouched. Under the trees: logs, stumps, stones, ferns, brambles, mushrooms.
- **The places** (each there for the story or the errand): the gamekeepers' board with the rule and a dead gamekeeper, the old
  orchard in a ruined wall, the charcoal burners' clearing, the Hollow, the stag stones (a ring round a fire, a stag's skull on the
  tallest), the Huntsman's lodge (antlers over the door, his table, bed, trophies, the pitch store), the woodcutter's hut.
- **The errand** (`Trial/Forest`): find pots of pitch (6 of 9 places, rolled), pour one on each of four watch-fires and light it
  from your lantern; a fire catches for 6 s (its flare is seen across the wood), then burns for the run: a safe place he will not
  enter. Each fire wakes dead in the leaves. Four fires: the gate groans up. Six pages are the deed (`deed_forest_pages`).
- **The Huntsman** (`Domain/HuntsmanBrain` with `Tests/Forest.spec`, `Trial/Huntsman`, body by `tools/BuildHuntsman`): the King's
  Master of the Hunt, on the first rig like the Doctor, in rot cloth and leather, a stag's skull with antlers (generated mesh) for a
  face, gloved hands, a horn, a boar spear. He sees LIGHT: an open lantern at 70 studs, a covered one at 8 (6 crouched), never
  behind a trunk or inside a fire's glow; he blows his horn, hunts at 14.5 (a walker does 16), searches where it went out, strikes
  for 50, and cannot die: hurt enough (300 times the party's health curve) he goes back into the dark for 25 s.
- **Cover the lantern: F** (a lantern button on phones; `RequestLanternCover`, `LanternService.setCovered`, `LanternController`):
  a glimmer of 5 studs. In the wood, as below the ground, a blade's own glow is put out; the lantern wavers and a heart beats
  as he comes near (`DreadController`).
- **The dark**: light zone `Forest` (no flat light, no sky glow, a thick haze).
- Checked in play: the trial starts, the Huntsman walks his round through the breach, sees an open lantern at 35 studs, blows,
  hunts, strikes; loses a covered one, searches, goes back; is driven off at 510 for one player; pitch taken, poured and lit with
  the real prompts; fires count 1, 2 of 4. **321 specs pass.** Not yet: a person walking the whole wood start to end, all four
  fires and the gate in one go, the Huntsman's clips judged in motion, a phone.

## Version 0.43.3 — The catacombs checked again: a crawler that really crawls, one lantern on the table

The developer asked (2026-11-03) for the catacombs to be perfected and checked again before the forest. A play-through of the whole area (the table,
the stairs, the safe room, the three levers, the gate, the axe and the beams, the key and the door, the stair up and the end of the trial) found:

- **The crawlers were two bodies at once** ("one crawls and the other stands"): the bodies hold their cloth, belts, neck and head on with
  WeldConstraints, which take their offset when the body enters the world, by which time the new joints had already laid the torso down; so the torso lay
  on the floor and everything welded to it stayed at a standing body's height. `Domain/CrawlerBody` now turns every WeldConstraint into a fixed Weld
  first. The body lies flatter (76 degrees), the head's top is 1.6 studs off the floor and its middle 0.9 (the developer: "about one, at most two"); a
  helmet or coif is taken off and anything worn on the trunk that would stand above the head (the arrows in a guard's back, the tabard's tails, a
  cook's ladle) goes; each shoulder is turned, worked out through that body's own joints, until its hand rests on the floor in front (one angle for both
  had put one hand in the floor and the other in the air). Seen in play.
- **A crawl of their own** (`ZombieAnims` `crawl`, `crawlDeath`): hand over hand, one arm reaching out high and wide while the other pulls, the elbow
  taking the weight, the shoulders rolling and the body surging at each pull; a crawler dies where it lies instead of falling like a standing body;
  no stumbles. Before this they played the standing walk.
- **The table at the cave:** the lantern standing on it was an older, plainer one than the lantern you are given; it is now the same one
  (`LanternService.display`). The note and the lantern lay 1.6 studs apart with the same key, and the game kept switching between the two prompts: the
  note now lies at the other end of the table (`Read.place` takes a spot), checked in play (at one end only "Take", at the other only "Read").
- **The loading screen** fetched every sound id as a picture and filled the log with "Asset type does not match requested type"; it now hands the
  Sound itself to the preloader (the drone and the heartbeat load: 36 s and 60 s long).
- Checked and working: the levers lift the gate at three, eight strokes cut the beams, the key opens the door, the first body at the top ends the trial.

## Version 0.43.2 — Papyrus pages, the dead in rot, a real stride; two styles kept

What the developer asked for and chose (2026-11-02 / 03).

- **The Studio camera was stuck** (right-click and WASD did nothing in Edit): the screenshot tool leaves `workspace.CurrentCamera.CameraType` at Scriptable. It is set back to Fixed after every batch of pictures.
- **Pages are papyrus** (`UI/DocumentUi`): yellow reed paper built from frames, crossed fibres, uneven age, darker edges, a ragged nibbled rim; no stroke, no round stains; scaled down on small screens. The catacombs' pages stay older and browner with the title in the creepy face.
- **Five styles of the dead were offered** (`tools/BuildZombieStyles`, on the first blocky rig, with careful hands). **Kept: the plague Doctor and the Burned** (without the stake on his back: `Assets.Undead.undead_burned`, not spawned anywhere yet). The other four were removed from the place; the tool still makes them.
- **The Doctor:** one hat sitting on the mask (the shambler's own helmet and hair, models of their own, are stripped), leather gloves with real fingers, no shoulder balls.
- **The dead dress in rot** (`tools/DressUndeadRot`, generated `RotCloth` / `RotSkin` / `RotLeather`): every body in `Assets.Undead`; the developer approved it.
- **A real stride** (`Shared/Anim/ZombieAnims`, `ZombieAnimController`): sampled strides (heel strike, loading, push-off, swing), a jolt and a late head at each footfall, trailing arms, a stumble now and then; every body starts its walk at a random point and at a pace of its own, so a crowd never steps in time. Seen running in play without errors; not yet judged in motion by a person.

## Version 0.43.1 — The catacombs made sand, with marks that mean something, a dread of their own, and five zombie bodies to choose from

What the developer asked for (2026-11-02). 

- **Sand, not stone.** Walls, floor and ceiling use materials made with `generate_material` (SandWall, SandFloor, SandCeiling, SandMarble) and the dead lie as real skull and skeleton meshes (`generate_mesh`, kept in `ServerStorage.Assets.CatacombMeshes`, placed by `tools/PlaceBones`). The first try with a stone material, and the slabs stuck on the walls, were taken out.
- **Nothing on a wall without a reason.** The niches and bones that had been stuck to walls are gone. `tools/BuildCatacombsGlyphs` paints marks that mean something, drawn with frames (the engine has no hieroglyph font): an ankh over each pocket ("rest here"), an eye in the Doctor's study and the plague ward, tally strokes in the gaol, a sun at the head of the exit road.
- **Dread (`Client/Controllers/DreadController`, `Catacombs.Dread`).** A low drone below the ground; the lantern wavers all the time and, as the Doctor comes near, flickers hard and loses up to 40% of its reach; a heartbeat grows with his nearness (seen in play: 29 to 16 studs and a loud, quick heart at 14 studs). The lantern's reach is 29.5 (a very little less).
- **The letters.** Pages in the catacombs open dark: aged stained paper, the title in the creepy face in dried blood, the lines in a hand face that come up one by one (`style = "dark"`, set per trial by `pageStyle`).
- **The Doctor's mask** is now a mesh made with `generate_mesh` (a leather beak with brass lenses); the shambler's own dressing (the tabard star, the bone chain that read as a beard) is stripped; the square cape box is gone.
- **Camera** zoom-out limit is 23 (was 25).
- **Five zombie bodies to choose from** (generated meshes, published; seen in a still: a blocky R6 one, a rotting peasant, a plague victim, a mummy, an undead soldier). Asset ids: 127211790219051, 92386398019821, 84690361281786, 96896062235998, 126121812608499. Not in the game yet: the developer chooses.
- **Not done / not checked:** the Doctor's sounds and animations were not re-examined one by one; the crawlers still use the old body (a generated crawler failed moderation); the dark pages and the glyphs were seen in a still, not played by a person; the camera trouble in the Studio edit view could not be reproduced.

## Version 0.43.0 — The Catacombs (area 4): a mountain, a deep stair, a maze in the dark, a blind doctor

What the developer asked for (2026-10-31). Design and reasons: `docs/systems/Catacombs.md`. **Written, tested, and now BUILT in the Forgotten Lands place and
walked in play** (see "Built and walked" below); the first, frozen Studio was closed with the developer's leave and the place reopened.

- **Area 4 is now the Catacombs.** The Graveyard had the plainest trial of the nine, and the catacombs are what lies under a graveyard. Its old trial is
  kept in `configs/RetiredTrials.luau` (nothing reads it); `AreaService` calls the area CATACOMBS ("Do not run. Do not speak."); `Trials[4]` is one task
  (`catacombs`) and one deed (nine pages, the `letters` verb) with `ownsWaves`, so no wave comes in the yard above.
- **The floor plan (`configs/CatacombsMaze`, made once by a seeded design script, seed 7):** 22 by 18 cells of 10.5 studs, six halls (ossuary, plague ward,
  quarry, gaol, great crypt, the Doctor's study), a long path (194 cells from the stair to the farthest), an exit road behind an iron gate, a barricade
  and an iron door, seven crawl pockets and five crawl shortcuts, and 46 marked places (four key places, three axe places, three levers, nine pages, four
  ropes and bells, sixteen crawler nests, seven pockets). Passages are 7 wide and 7.6 high; crawls 3.4.
- **The rules, pure and tested (`Domain/CatacombMaze`, `Domain/Hearing`, `Domain/DoctorBrain`, `Tests/Catacombs.spec`, 13 specs; the whole suite is 312 pass in
  the Hub's Studio):** the plan as a graph (open, low and shut ways; shortest path; reach in studs; what the big one can walk without crawling); noise that
  carries ALONG THE PASSAGES and is stopped by a shut gate; what a foot makes (still 0, crouched 7, walking 36, running 52); the loudest remembered noise;
  and the Doctor's mind (his round, going to a noise, searching, a chase of a body he keeps hearing, a swing with a windup that can be stepped out of). The
  plan is checked: every cell reachable, the exit road behind the gate, everything to find outside it, and the pockets cannot be walked into.
- **The errand (`World/Trial/Catacombs`):** the table by the cave gives each player a lantern; the first body in the safe room at the foot of the stair
  wakes the place (the Doctor at the far side, the crawlers in their niches, in a number scaled by the party); three levers lift the gate, an axe (one of
  three places, rolled each run) cuts the beams (eight loud strokes), a key (one of four places, rolled) opens the door, four ropes ring bells far off to
  draw the Doctor, seven pockets hold a small cache; the first body at the top of the stair up ends the trial. Every loud thing is a noise he can hear, and
  every blow a player lands and every dead one going down is too (a sound plays for the second).
- **The Doctor (`World/Trial/Doctor`, `configs/Enemies.plague_doctor`, `configs/Catacombs.Doctor`):** blind, 6.9 high and 4.6 wide, 1500 health; walks the
  plan cell to cell at 6 / 10 / 13 studs a second by what he hears, cannot pass a crawl, strikes for 45 after a 0.9 second windup. His body is made from a
  shambler's by `tools/BuildDoctor.luau` (a plague doctor's coat, wide hat, long beak and two white lights for eyes).
- **The lantern (`World/LanternService`, `Items.lantern`):** a lantern model on the left hand with one shadow-casting light (30 studs), for everyone to see;
  kept to the end of the run (the forest will need it). **The dark (`configs/LightZones.Catacombs` / `CatacombMouth`):** no ambient light at all below the
  ground, a dimming at the cave mouth; the same for every player whatever their picture quality.
- **The dead come from several sides (`World/WaveService`, `configs/Waves.Defaults.Scatter`):** each unit of a wave now has an even chance (0.5; an encounter may set
  `scatter`) to appear at one of the area's OTHER spawn points (north, east, west) instead of its group's own, picked at random one by one, so a wave arrives
  from two or three sides and not in one clump. Safe by design: only the markers that already exist are used (no jitter that could land on a roof). Not seen in play yet.
- **Shift crouches (`CrouchController`):** hold Shift to crouch, let go to stand (C still toggles); the server still keeps you down under a low ceiling.
- **The tools (not synced; the result lives in the place):** `tools/BuildCatacombs.luau` (mountain, cave, barrier, painted STAY QUIET, table, two spiral
  stairs, safe room, mausoleum, the maze's walls, gate, beams, door), `tools/BuildCatacombsProps.luau` (chests, racks, levers, ropes and bells, tables for the
  pages, nests, hall dressing, eyes and a grin on walls, words in red, blood, the light zones), `tools/BuildDoctor.luau`.
- **Built and walked (2026-10-31, evening).** The three tools were run in the place, one part at a time, and every part was looked at: the **mountain** (a
  brown sandstone cliff in layers, 86 high, 1032 columns of terrain; an invisible barrier in front of it; the cave 9 wide; **STAY QUIET** painted 150 wide on a
  deep block of rock above it, readable from the gate; the table with the lantern and the note), the **two deep stairs** (66 steps down, 78 up), the **safe room**
  and the **mausoleum**, the **plan** (222 wall blocks, 78 crawl units, the gate, the beams, the iron door), the **props** (81 hall things, 93 along the
  passages, chests, racks, levers, bells), the **scares** (10 watchers, 28 words in red, 36 stains) and the **three light zones**. 2492 parts, all anchored, no
  script in them. The Doctor's body is in `Assets.Undead.plague_doctor`. Then a character WALKED it with the Studio's own play: the cave, the sill, the whole
  stair down, the safe room's crawl, 176 cells of the maze crouched, the stair up and the mausoleum; the three levers lift the gate (8.6 studs), the axe and
  eight strokes bring the beams down, the key opens the door, and the first body at the top ends the trial: `area 4 trial complete — gate rising`. The Doctor
  walks his round, found a crouching body in a passage, and strikes in his loop (windup, strike, recover); a crawler wakes, winds up and strikes at 4 studs;
  the HUD says "Take the lantern from the table and go down into the mountain", then "Find a way out in the dark: levers 0 of 3 | axe not yet | key not yet".
  The whole test suite is still 312 pass, 0 fail, in the Forgotten Lands' play.
- **Found by walking it, and mended** (none of these could be seen from the code):
  - **The stairs did not end at their doors.** Three whole turns brought the last step back to the top landing's side, so the doorway at the foot (west) was
    under six steps of the stair itself and could not be reached. Now the turns are 2.75 (down) and 3.25 (up), so the last step stands in the doorway.
  - **A pit between the cave and the landing.** The shaft's round cut takes the ground of the cave with it, and the doorway's sill was six studs too low. A
    stone sill now runs from the mouth to the landing (and another from the mausoleum's landing to the yard), level with them.
  - **Water in the maze.** Under the castle, from wall to wall between z -870 and -810 and deeper than y -58, a band of water lies in the terrain; the middle of
    the maze was full of it and the character was swimming. It is taken out of the plan's footprint (the tool does it now).
  - **The lantern went out far from where it was lit.** `DetailLodController` reads the place of a tagged light once, when it arrives, and cuts it when the
    camera is far from there: right for a lamp on a wall, wrong for a lantern that walks. The lantern's light no longer carries the tag.
  - **A blade's glow lit the dark.** The sword model has its own light. Below `Catacombs.DarkBelow` (y -20) `LanternService` now puts out every light on a body
    except the lantern's, and lights them again above it.
  - **Small things:** the painted words were tiny (a text is capped at 100 pixels: now 4 pixels to the stud, so they fill the slab), a cliff jag stood in front of
    a letter (the block is deep and its face stands 13 studs out), the Doctor's hat touched the ceiling (a lower crown), his beak dropped too steeply, his
    eyes were two specks (bigger, with a wider faint light), and his dressing flew 15 studs from the body (every joint must be switched off while the parts are
    moved one by one, not only the welds).
- **Found while doing it, earlier.** A test of mine looped for ever in a play session (a picker that retried until it found a different stop, with a test
  generator that always gave the same number) and froze the Studio of the Forgotten Lands: pickers get no retry loops. A frozen play session does not answer
  its Stop button; only closing the Studio ends it (the developer then gave leave to do that).
- **Not done:** the sounds are Roblox's own placeholders; a lantern that runs out of oil; more spawn points than the three markers an area has (the scatter above
  uses those three); the Doctor's chase through the maze, a crawler's chase through a corridor and the Shift key itself were not played by a person (the tests
  walked the route with the Studio's character; the key is bound to LeftShift and the toggle on C is as before); zombies that spawn in many more places over
  the whole game; the forest, which will need the lantern.

## Version 0.42.0 — A tiny health bar, a quieter SKIP, wider dead, and arrows that count

What the developer asked for (2026-10-31).

- **The health bar (`UI/HealthBar`, `Controllers/HealthController`, `configs/Hud`, `Shared/HealthColor`).** A tiny bar (92 by 11 pixels) in the
  bottom-left corner of every player's screen in the Forgotten Lands: a black outline, a fill that goes green, yellow, orange, red (blended
  between the four) as health falls, and the percentage in 9 pixel letters inside it (rounded up, so a sliver never reads 0). Roblox's own
  health bar is switched off in both places: the arrival scene switches every Roblox gui back ON when it ends, and `CoreGuiChangedSignal` is
  not open to game scripts, so the controller looks once a second and switches it off again (seen: still off after the scene). Not drawn in the
  Hub (nothing there can hurt you). `HealthColor.spec` tests the colours and the rounding.
- **SKIP (`UI/IntroUI`).** A small plate only as big as its one word: the word SKIP in bold cream letters (17 to 25 px, larger than before), on golden
  brown, with a thin gold edge that shines now and then, and a gold fill that rises while held. It says nothing else (no "hold", no vote
  words): a party's votes are shown as small dots under the plate. For the first 2 seconds it is fully there, then it fades to 40% (so it does not
  trouble the scene), is full while held, and comes back for a moment when a friend has held theirs. The hold of 3 seconds and the vote table are
  unchanged. Seen in a playtest.
- **The dead are about 7% wider, not taller (`tools/WidenUndead.luau`).** All ten bodies in `ServerStorage.Assets.Undead` were thickened sideways
  (widths +6.8%, heights +0.04 studs): the parts moved out from the middle by 7% sideways only, thickened along their sideways faces, the joints'
  C0 written again from where the parts now are (rotations of all 107 parts of a shambler unchanged to 0.000 degrees; joint error 0.000), the
  welds that hold helmets and plates switched off and on again, the invisible hit box left alone. Their heads and everything else are as
  they were: the developer is happy with the look and the `Head2` swap was cancelled. The result lives in the place, so it needs a Save.
- **Arrows that pass between the limbs now count (`World/ProjectileService`).** The trace was a thread, and a body is limbs with air between: an arrow
  that went between an arm and a torso, or by a shoulder, was a "miss" nobody could see the reason for. When the thread has not struck a body, a
  sphere of 0.9 studs is run along the same stretch against the bodies of the other side only, and counts if it finds one before any wall.
  Measured with an archer shooting a player whose thread-hit width was 2.0 studs: 8 of 8 arrows count out to 2.8 studs off the middle, 0 of 8 at 3.4;
  and with a wall in front, 0 of 8 (cover still works).
- **A first simple set of weapons (`docs/systems/Realism.md`).** A sword, a shield and a brigandine chest piece were generated beside the bow
  (all readable), and the rules for a weapon's hit shape and the design of skins and rarities were written. Not wired in.
- **Found while doing it.** `StarterGui.CoreGuiChangedSignal` cannot be connected from a game script (it needs a capability): poll
  `GetCoreGuiEnabled`. A `CanvasGroup` fades a plate, its edge and its word with one number. `Weapons.luau` still says "ranged is not
  implemented": the enemy archers' `ProjectileService` exists; a player's bow does not.

## Version 0.41.0 — Crouching, rooms that are dark, and the Kitchens' cellar: the first step of the bigger run

What the developer asked for (2026-10-30): start on the areas; a camera that zooms out less; "ducking through low passages, a maze, a mine, fear".
The design is `docs/systems/BigRun.md`; this is its first built slice, tested in Studio end to end except by eye (the PC was locked, so Studio
could not draw a picture: everything below was measured with rays, terrain reads and a character that walked it).

- **The camera stops at 25 studs** (`configs/Camera.MaxZoomOut`, was 30, the engine's was 128).
- **Crouching (`configs/Crouch`, `Domain/Crouch`, `World/CrouchService`, `Controllers/CrouchController`).** Key C (a picture button on a phone,
  a small ducking figure, gold-edged while crouched: `Icons.crouch`, `IconButton.setActive`). The body shortens to a BodyHeightScale of 0.5 for
  every player (measured on the tallest avatar scale: 5.15 studs standing, 2.97 crouched, so a 3.4 passage fits everyone and stops a standing
  body), the walk is half speed (a CLAIM on WalkSpeed, so the Brass Stirrup and the King's frost are not trampled), and `Crouching` is published
  on the Player for the hunters to come. **The server decides when you stand:** five rays straight up from the head; under a ceiling you stay
  down and a line says "There is no room to stand." A first version on purpose: a shorter, slower body. A real crouch (bent knees) is an animation
  for the animation pass. `Crouch.spec` tests the claim, the key gap and the room.
- **Light zones (`configs/LightZones`, `Shared/LightZone`, `Controllers/LightZoneController`).** A real ceiling stops the sun but not Roblox's flat
  ambient light, so a built cellar would still glow. A tagged, invisible box (`TLK_LightZone`, attribute `Profile`) turns the ambient light, the sky
  reflection and the haze down while a player is inside and gives the place's own values back when they leave, over a fade. Measured: ambient from
  (40, 41, 50) to (6, 6, 8), sky reflection 0.6 to 0.05. The same for every player whatever picture quality they chose (the fairness rule), and a
  spec checks a zone may change nothing but those properties. `LightZone.spec` tests the geometry (also a turned box) and which of two zones wins.
- **The Kitchens' cellar (`tools/BuildCellar.luau`, `Trial/Cellar`, a Deed of area 3).** An open stone stair beside the kitchen hall down to a locked
  door; behind it a larder (shelves, casks, hams, a table, a chest); then a LOW passage (3.4 high, two bends: you must crouch); then a flooded
  vault under the Dairy with a hoard on a dais and three mounds of rubble where the dead dig up through the floor. 252 parts, cut out of the
  terrain. **The errand:** five of the yard's seven buildings get a thing to search (a sack, a crock, a bucket, a cask; hold the prompt), one of
  them holds the key (rolled each run; some of the rest hold a bandage), the door opens for any hand, the larder's chest is the ordinary reward,
  and lifting the hoard's lid wakes the **Crawlers**, which come up behind you as much as in front (three, scaled by party and depth); when the last
  falls the hoard's prize drops for everyone. Never needed for the gate. First place the Crawler is used.
  `Items.cellar_key`, `Loot.deed_kitchen_larder` and `deed_kitchen_hoard`, `Gather.BUILDERS` (the props, shared), `TrialService.devHandle`
  (a development seam). Tested live: the stair walks down, the closed door stops you, a standing body stops at the low opening and a crouched one
  walks A, B, C into the vault, standing under the low roof is refused and in the vault allowed, the key is found, the door swings, the chest opens,
  four crawlers rise (one player, x1.3) and the deed completes when they fall.
- **Found and fixed while building it.** Smooth terrain reaches half a cell (2 studs) beyond a full cell toward an empty one, and a box that covers
  only part of a cell only lowers its fill: cutting the stair in one-stud slices cut nothing, and a ceiling at y -3 had terrain at -5 hanging
  through it. Cuts are now rounded out to whole cells with a cell of margin, ceilings sit at -6.3 (under where the ground hangs), the trench's walls
  are three studs thick on the outside. `Humanoid:PlayEmote` and a ProximityPrompt both need a rendering client, so a script cannot press a prompt
  while the PC is locked: the deed has a `dev` table for tests.
- **The realism test (`docs/systems/Realism.md`).** Five models made with `generate_mesh` to see what it can give for the weapons and the dead
  (kept in `ServerStorage.Assets.RealismTests` of the Forgotten Lands, not in the game): a vague prompt gave a broken bow and a cartoon head, a precise one
  gave a clean strung longbow and a realistic undead head with burial wraps (smooth, with a face). Nothing is wired into the game yet.
- **Not built yet:** the entering scene for the big areas (a banner and a change of light as the party crosses in), the mark (ping) key, the forest,
  the catacombs, the other big areas. `docs/systems/BigRun.md` §10 has the order.

## Version 0.40.0 — A loading screen with a real bar, a camera that stops at 30, a longer and livelier arrival scene, skip by holding, and graphics that work in the Hub

What the developer asked for (2026-10-30), built; and the design for the bigger run written down (`docs/systems/BigRun.md`).

- **The loading screen (`ReplicatedFirst/TitleScreen`, `ReplicatedFirst/Loading`).** Black, a castle drawn in gold from UI pieces (a keep with its flag
  and battlements, two towers with red roofs, the wall, a gate with its portcullis; the flag waves and two windows flicker), THE LAST KINGDOM under it,
  and a bar. The old card (a question and a PLAY button, a blur of the world) is gone: nobody presses anything, the screen leaves by itself when the
  bar is full. The bar is the real work: the game loaded (10%), then every picture, mesh, sound and animation the world uses, found by looking
  through Workspace, Lighting, SoundService and ReplicatedStorage, listed once each and fetched 24 at a time, six requests at once (to 80%), then the
  player's body and the ground round it (`RequestStreamAroundAsync`, to 95%), then two drawn frames. Limits so a bad connection is never a locked
  one: 25 seconds for the assets, 12 for the body, 8 for the ground, 45 for the whole screen; and at least 3.5 seconds so the name can be read. The
  line under the bar says where it is in simple words ("Opening the gates...", "Raising the walls...", "Lighting the torches...").
- **The arrival scene waits for it.** `Loading` sets `ReplicatedFirst:TLKLoaded`; the new `Controllers/LoadingController` turns that into
  `ClientReady` (new in `Net`); `IntroService` begins only when every player in the server has said so (30 seconds at most, `WaitForLoadingSeconds`),
  so nobody's first seconds of the scene play behind a loading bar.
- **Hold to skip (`UI/IntroUI`, `Intro.SkipHoldSeconds = 3`).** A tap does nothing: the SKIP plate fills with gold while it is held and sends the vote
  when full; let go early and it empties. The votes needed are the developer's table (`Intro.SkipVotes`, tested by the new `Domain/SkipVote` and
  `SkipVote.spec`): 1 player 1, 2 players 2, 3 players 2, 4 players 3, 5 players 3, 6 players 4, 7 players 5, 8 players 5, 9 players 6, 10 players 7
  (past ten, 70% of the party). The plate shows how many have held so far ("HOLD TO SKIP 1 / 3", then "WAITING 1 / 3").
- **The arrival scene looks like a film (`UI/IntroCinema`, `Controllers/IntroController`, `Intro.Beats`).** Beats now have a SHOT: the long look from a
  mark to a mark (as before), OVER THE SHOULDER of the one who speaks (their head low in the frame, the castle behind it), or their FACE, three-quarters,
  on a long lens with everything behind it soft. The speaker's Roblox head is in the dialogue box beside their name. The camera is hand-held (Perlin
  sway, a breathing field of view), a depth-of-field lens focuses differently for each kind of shot (`Intro.Focus`), a slightly cooler grade is laid
  over the scene, ash and a few sparks drift across the frame, and a double flash of lightning lights the hill at the line "Something is still moving
  behind those walls". The title card settles from a little too large and draws its gold rule from the middle. All of it is made when the scene
  starts and removed when it ends (counted: three effects in, three out). The depth blur is a post effect like the others, so Low and Medium switch it off.
- **The camera stops at 30 studs (`configs/Camera`, `Controllers/CameraController`).** Roblox allowed 128. Zooming IN is untouched. A number to tune by playing.
- **Graphics in the Hub (`Controllers/DetailLodController`).** The picture quality changed little in the lobby: only the castle's lights and fires carry the
  `TLK_Lod` tag, and the Hub has none. In the Hub the controller now takes every light and fire that is not on a character, as it arrives, re-reading its
  position each time (the train moves) and remembering what it was doing when it was cut. Measured in a Hub playtest: Low switches 50 of the 111 lights off
  by distance (High 20, Ultra 13) and Ultra gives 16 near lights their shadows (High and Low 0).
- **The settings cog in the castle.** It was already there (both places run `HudController`); the arrival scene hides it and gives it back when it ends
  (seen in the playtest). If it is missing from the published game, that place has not been saved with the 0.39.0 scripts yet.
- **Found and fixed while testing.** A portrait sized by a `UIAspectRatioConstraint` with a zero width was 0 by 0 (it is squared to the box in code now).
  The depth-of-field tween (0.9 s) left the first second of a face shot blurred by the lens of the shot before it (0.3 s now). The first shoulder shot put
  the speaker's hair against the lens (further back and lower now; a player's hat or wings can be any size). Roblox's `Humanoid:PlayEmote("point")` did
  not play for the speaker in a Studio playtest, so the gesture was taken out rather than left as a feature that does nothing. Preloading the Hub's door
  sounds prints two warnings ("Asset type does not match requested type"): the sounds' ids are wrong in the Toolbox model, not our code.

## Version 0.39.0 — Danger, the Settings panel, the Inventory tab, names over heads, the roll of honour, and gold as a coin

What the developer asked for (2026-10-30), built.

- **Colours.** Every button that was a bright red or a lime green is now a DEEP BURGUNDY or a DEEP FOREST GREEN with cream lettering (white
  with a breath of yellow, not gold): `Theme.Color.Bordeaux/BordeauxLight` darkened, a new `GreenTop` for the top of a green button and `Green`
  for its foot; the `green` and `danger` button variants write in `Theme.Color.Cream`; the title screen's Play button uses the same green.
  Red and green TEXT on a dark panel (a warning, "Ready", "Hard") keeps its readable tones.
- **Danger (`Shared/Danger`, `configs/Difficulty.Danger`, `docs/systems/Danger.md`).** One figure from 0 to 100, "+34 of 100 harder", made of the
  mode (Hard = 25) and the party's average level, kept small by a shield for new players (the third-weakest player decides: three or more
  rookies keep 15% of the veterans' points, fading to the full average from level 20; fewer than three are never shielded). It reaches the
  waves, the trials, the King and the pay through `Scaling.setRunDanger`, set by the new `World/RunDifficultyService` when a run begins.
- **Normal / Hard on the train.** A party of five or more plays Hard and Normal is shut to it; a smaller party may choose Hard
  (`berth.wantsHard`, `RequestTrainBoard(size, hard)`). The panel has NORMAL / HARD buttons, a Danger meter that warms from green to red with
  a line saying where the points come from, and previews the figure from your own level before anyone boards; aboard, the party card shows the
  figure the server worked out for who is really there. The whole panel is drawn about 10% smaller. The mode was only a label before: it is real now.
- **Experience for helping, not only for killing (`Domain/RunXp`).** Beside the dead, the chambers, the deeds and the victory, a run now pays an
  assist (3, a blow on an enemy someone else finished within 12 seconds), a fallen friend raised (40), and the minutes on your feet (6 a minute,
  60 minutes at most). A player who took no part (under 100 of damage, assists and revives together) is paid the shared prizes at 30% and no time.
  Assists, revives and active seconds are counted by `RunStatsService` (`DeathService.onRaised` is new) and kept in the statistics; the Roll shows
  ASSISTS and FRIENDS RAISED.
- **The roll of honour (`Domain/Mvp`, `UI/EndingUi`).** On a victory the closing card ends with the company in order of what each did: a name, a quiet
  line ("42 slain · 6 assists · 2 raised"), a thin bar, a laurel on the first place when there are two or more. Nothing punishes: falling does not count.
- **Settings (`Shared/PlayerSettings`, `configs/Graphics`, `Services/SettingsService`, `Controllers/GraphicsController`, `UI/SettingsUI`).** Low,
  Medium, High, Ultra and a shadows switch, kept in `profile.settings` (schema v6) and drawn in both places. A quality changes what the picture
  costs and never what can be seen. Shadows OFF means SIMPLE shadows (the walls and roofs keep casting, the small things stop), because turning the
  world's shadows off would light the dark rooms. `docs/systems/Settings.md`.
- **The buttons.** PROFILE (a head and shoulders) and SETTINGS (a grey cog) beside the chat, INVENTORY (a larger backpack) on the left edge, all drawn from
  UI pieces (`UI/Icons`, `UI/IconButton`) with NO words on them, on a black plate with a dark-grey edge, with hover, press and a sliding open and close. The Roll now opens in the castle too
  (`Services/ProfileService`, moved from `Hub`).
- **Names over heads (`Services/NametagService`).** The Hub: each player's nickname in a small cream serif with a brass rule (nobody sees their own).
  The Forgotten Lands: no name at all. Roblox's own overhead name is off in both.
- **The Inventory and the prizes of the road (`Hub/HubInventoryService`, `Domain/Prizes`).** The Hub's inventory shows the purse, the stash with a
  picture of each thing, the charm, and a CLAIM button for each prize of the road that is waiting; claiming puts gold in the purse and items in the
  stash, marks the level taken (`profile.prizes`, schema v6) and saves at once. `Experience.LevelRewards` is still empty, so nothing waits yet.
- **Gold is a coin.** `Icons.coin` in the pack, the inventory, the forge's purse and prices and the statistics tiles.
- **The Crawler (`Domain/CrawlerBody`, `undead_crawler`, Bestiary 5.2).** A legless dead that drags itself along on its arms, made at spawn from
  a shambler body: everything joined to a leg is found by following the joints out from the thighs and removed, the torso is laid down by the Root
  joint's C1 (so the standing clips still read), the head lifted, the arms turned to reach, two thighbones broken off at the hips. 36 health, speed
  8.5, notices you from 70 studs; it shares the shambler's attack clip. Tested live (it chases, attacks, dies and sinks) and by `CrawlerBody.spec`.
  NOT placed in any wave or area: where it first appears is the developer's call.
- **Found and fixed while testing.** A weak-keyed table of Instances loses its entries (the Lua proxy of an instance nothing else refers to can be
  collected), so the first GraphicsController stopped no shadows; its tables are strong now and pruned every 30 seconds. The title screen's Play
  button put cream text on a gradient plate (dark green on black, the same trap `Components.button` documents); its word is a child label now.
  `EndingController` dropped the roll of honour from the payload; it forwards it now. The profile buttons overlapped Roblox's chat button: they start
  at `GuiService.TopbarInset`. The train panel overflowed a short screen: it measures itself and shrinks to fit.
- **Other.** `DetailLodController` takes the quality's light distance and Ultra's near-light shadows; `PlayerCard` carries `assists` and `revives`.
  `Experience.Spec`-style tests added: Danger, Mvp, AssistLedger, Prizes, PlayerSettings, CrawlerBody (all pass in both places).

## Version 0.38.0 — The profile grows up: the Company number, levels to 100, Renown, statistics, and the train knows who is aboard

What the developer asked for in the profile (2026-10-30), built: the profile shows the level and the nickname, a unique ID for the
admin panel to come, a level cap of 100 that is easy up to 30 and hard after, a prize at every 5th level and a milestone at every
10th, the player's overall rating, their statistics, and all of it on the train.

- **The Company number (`Domain/PlayerId`, schema v5).** `TLK-03YB-HWSR-T`: the Roblox user id in Crockford base 32 with one check
  character. Made, not counted (no global counter, no DataStore call, the same in both places), given ONCE and stored in
  `profile.account` (`ProfileSchema.stamp` on every load: `{ id, userId, name, displayName, since, lastSeen }`), so it never changes even if
  the scheme does. `PlayerId.decode` goes back to the user id for the admin panel; a typed number is forgiven its case, spaces and O/0
  and I/L/1, and any single wrong character is refused. The nickname is the Roblox display name; a custom nickname is not built.
- **Levels 1 to 100 (`configs/Experience`).** The table is built from five numbers: 60 XP for the first level, +12% a level to level 30
  (about 12,900 XP in all), then +4% a level to 100 (about 597,500 in all; level 99 alone costs 24,000). Ranks change every tenth level
  (`configs/Profile.Titles`: Recruit, Footman, Man-at-Arms, Sergeant, Standard-Bearer, Knight-Errant, Banneret, Castellan, Marshal,
  Lord Marshal, Warden of the Last Kingdom).
- **The road and its prizes (`Domain/LevelMilestones`).** A prize stop at every 5th level, a milestone at every 10th, twenty stops in all,
  drawn on the Roll (gold reached, the tens larger, the next outlined, "still being forged"). What the prizes ARE is not decided:
  `Experience.LevelRewards` is empty. `RewardService` already reports the prize levels a gain passes (`Applied.prizeLevels`, logged), which is
  where handing them over will go.
- **A run now pays experience (`Domain/RunXp`, `configs/Experience.Sources`).** Before this, only the old placeholder missions paid XP, so no
  one could level in the real game. At the end of a run each player is paid for the dead slain by tier (2, 8, 60), each chamber cleared
  (30 + 10 x n), each deed (60) and, on a victory, 300. A wiped run pays all but the victory bonus (progress persists). The ending card
  says "Experience: +530 (level 7, Recruit)".
- **Statistics (`World/RunStatsService`, `Domain/PlayerStats`).** The run counts, per player, the dead by tier, the damage dealt (health actually
  removed), the times fallen, the chambers cleared and the deeds; at settlement they are added to `profile.stats` (kills, elite and boss
  kills, damage, falls, chambers cleared and the deepest, time in the castle, the fastest victory, gold brought home, xp earned) beside the
  runs won and lost. A deed is written at once to every player as the achievement `deed_<id>` (`TrialService.onDeed`), so a wipe cannot lose it;
  the page's "deeds done" now counts those (before, nothing ever wrote one).
- **Renown (`Domain/Renown`, `configs/Profile.Renown`).** The whole player in one number out of 9,475: Rank, Might, Victories, Depth,
  Deeds, Lore, The Star, Slaying, each part CAPPED so that no one thing makes a name (a billion kills are worth 500). Six bands from
  Unknown to Legendary, a bar for every part on the Roll. It sets nothing about difficulty: that stays Might alone.
- **The Muster Roll (`UI/ProfileUI`)** now opens with the portrait, the nickname, `@account` and the Company number, the rank, `LEVEL n OF 100`,
  the xp bar, the xp earned in all; then the road, Renown, Might, Arms, the record, a statistics grid (the dead slain, elite/boss, damage,
  times fallen, chambers, deepest, time in the castle, fastest victory, gold brought home, best run), the collection and the charm.
- **The train (`TrainService`, `UI/DepartureUI`).** Every member aboard comes with `{ level, title, might, renown }` from
  `ProfileService.brief`; the panel shows the name and, under it in a smaller hand, `Lv 12 · Sergeant · Might 5`, and for two or more the
  party's Might (the average, `TeamPower.partyRating`). It is shown, not yet used: the difficulty still scales by head count.
- **Found and fixed while testing.** A require cycle (TrialService -> Trial/Exit -> RunSettlement -> RunStatsService -> TrialService) failed four
  modules at load; RunStatsService now requires TrialService when it starts. A dead enemy is gone from the combat registry before
  `DamageDealt` fires, so kills were not counted until the target is taken from the damage pipeline's seam just before the blow.
- **Tests.** 223 specs pass in both places (41 new: `PlayerId`, `LevelMilestones`, `RunXp`, `PlayerStats`, `Renown`, `Experience`, more of
  `PlayerCard` and `ProfileSchema`); both projects build.
- **Seen (2026-10-30, real playtests).** Forgotten Lands: a harness script in the running game killed 40 dead with real blows, cleared chambers,
  fell once and ended the run as a victory: +530 XP (level 1 to 7, the prize at level 5 logged), kills 40, damage 2,400, downs 1, chambers 2,
  deepest 5, fastest win 20 s, one deed written and counted once; the test profile was put back. Hub: the Roll with the real profile
  (ID, nickname, level 1 of 100) and with a synthetic level-37 card (the road, Renown 4,418 "Renowned", the statistics); the train panel
  with the name and `Lv 1 · Recruit · Might 1`.
- **Not seen.** The Roll and the train on a phone; the train with two or more people; the ending card's new XP line (sent to the client,
  not looked at); a real full run that earns its XP by fighting (the harness did the killing); deeds from live chambers other than the one tried.

## Version 0.37.0 — The Muster Roll: every player's own page in the Hub

The first step of the profile work. The Hub now has a page for each player (key `P`, or the `ROLL` button in the corner), built from
that player's own profile, and it shows the numbers the difficulty already works from, so the fairness rules can be seen.

- **The page (`UI/ProfileUI`).** The portrait (the avatar's head), the name, a rank title from the level (`configs/Profile`: Recruit, Footman,
  Man-at-Arms ... Warden of the Last Kingdom), the level and an xp bar, the gold held. **Might** `n of 10` with its band (Raw, Blooded,
  Seasoned, Hardened, Veteran) and ten pips; what that means ("you strike 77% harder than a fresh blade, the dead grow only 39% for it,
  so you keep an edge of x1.28"); **Arms** (every weapon with its forging as pips, a locked one saying when it opens); **the record**
  (runs won and lost, the best run, deeds); **the collection** with pictures (pages copied, shards laid on the altar or the raised
  star, kinds stashed) and the **charm worn** with its picture.
- **Might is the rating that already existed.** `Domain/TeamPower.playerRating(levels, "Best")`: the best weapon forged, which owning more
  can never lower; the party is the average; the dead grow by half of the gain. The page only reads it (`Domain/PlayerCard.build`,
  pure, `PlayerCard.spec`). It was written and tested before and read by nothing; now a player can see it.
- **Server-authoritative and private.** `Hub/ProfileService` answers `RequestProfile` with `ProfileEvent` built from the profile of the
  asker. The request has no player id, so no one can ask for another's page; it is throttled and read-only.
- **Hub only.** `ProfileController` stands down in the Forgotten Lands (the same Client tree boots in both).
- **Docs.** `docs/systems/Profile.md` (what each number is built from, the four fairness rules, what is not built), the Progression and
  systems index pointers, the backlog (profiles and fairness: the developer's ideas still to be told).
- **Tests.** `PlayerCard.spec` (11 cases: new player, xp progress and the cap, Might as the best weapon, clamped levels from older
  builds, the half rule and the edge, a tier for every level, locked arms and a stable best arm, record and collection, the charm only
  while owned, the config). 182 specs pass in both places; both projects build.
- **Seen in the Hub (2026-10-30, a real playtest).** The panel with the test account (level 1) and with a synthetic card (level 6, +7
  sword, three pages, four shards, the veil): every section, the pictures, the X, `P` opening and closing, the corner button. Found and
  fixed on screen: "0% as hard" wording; tile captions cut; the best arm of a new player was a locked spear (it is the sword now);
  unlocked arms listed first.
- **Not built, waiting on the design talk.** Points as a separate score beyond Might; another player's roll; the party's rating on the
  train; a crest per rank; weapon pictures on the arms. Not seen: the Roll on a phone.

## Version 0.36.0 — The charms work: the Veil, the Stirrup and the Lantern

The Reliquary let a player wear a relic from the stash, and five of the six did nothing. Three of them now do what their words say.

- **Mourner's Veil.** The first blow of a run that would have killed the wearer leaves one breath instead (`Charms.lastBreath`, a damage
  modifier on the combat pipeline in `CharmService`). Once per player per run: spent until `DeathService.onRunBegin`; the spending is the
  Player attribute `VeilSpent`, so leaving and coming back does not mend it. The player sees a banner with the veil's picture,
  **THE VEIL HOLDS**, and a breath of gold across the view (`UI/CharmCue`, the `CharmEvent` remote).
- **Brass Stirrup.** Five quiet seconds (no blow given or taken) and the wearer walks 8% faster, until the next blow. The charm takes a
  *claim* on the Humanoid's `WalkSpeed` and gives it back (`Charms.calmSpeed`); it never writes over a speed somebody else set in between.
  The King's frost, which does set the speed, now marks the Humanoid `SpeedHeld` (the stirrup stands back) and starts from the
  `BaseWalkSpeed` the stirrup publishes while it holds a claim, so the two cannot fight or leave a player stuck fast or slow.
- **Hollow Lantern.** The dead notice the wearer from a fifth less distance (`notice` 0.8). `EnemyBrain` takes an optional `noticeScale`
  and uses it only for taking a target in (Idle and Return), never for the leash or the attack range, so a unit already on you
  behaves as ever. `EnemyAIService` weighs each hostile by distance / scale, so in a party the dead turn to the unlit player first.
- **Data.** `configs/Chapel.luau → Charms` now says, per charm, `Mods` (RunModService mods set at the gate by `RunKitService`) or `Pending`;
  `RunModService` gains `calmSpeed`, `notice`, `lastBreath`. The Signet (parry) and the Sexton's Key (locked caches) stay `Pending`,
  as before, because the parry and the caches do not exist.
- **Pictures.** The pack (`B`) opens with **Charm worn**: the charm's card (name, picture, rank) and its state, READY or SPENT for the
  veil, WORN for the others (`ItemCard` gained `Status`). The three item tips no longer say "not yet wrought".
- **Tests.** `Charms.spec` (the veil's rule, the stirrup's claim: taken, kept, given back, never over somebody else's; the config), and
  three `EnemyBrain.spec` cases for the lantern. 171 specs pass in both places; both projects build.
- **Seen in the Forgotten Lands (2026-10-30, a harness script in a real playtest, since removed).** Veil: a blow of 500 dealt 99 and left 1
  health, `VeilSpent` went true and the banner came up; the second blow killed. Stirrup: 16 became 17.28 half a second into a calm, went
  back to 16 on a hit and was 17.28 again five seconds later; with `SpeedHeld` set it stayed at the King's 16 and then 8; a speed of 10
  set by something else was taken as the base (10.8). Lantern: a shambler (radius 110) 100 studs away walked 20.4 studs in 4 s without
  the charm and 0.0 with it, and 17.4 at 80 studs. The pack's "Charm worn" card (READY) and the banner were seen on screen.
- **Not seen.** The handover from the Hub's Reliquary through `RunKitService` (it sets the same mods; read, not played end to end); the
  stirrup's 8% by feel; the lantern in a crowd with two players; a veil saving a real hit in a real chamber.

## Version 0.35.0 — The UI gets its colour: warm palette, red ways out, green ways forward, X windows, and a picture of every item

- **Palette (`UI/Theme`).** The blue-grey navy surfaces are now walnut and leather browns over warm black; gold is brighter, with a golden
  brown (`Bronze`) between it and the walnut; text is beige; the muted grey is a warm sand that reads on dark brown; the steel blue of the
  stat lines is tan. Buttons were being darkened twice (a dark background multiplied by a gradient); the background is now white so the
  gradient shows as written: every button is livelier. The old names are kept (`Navy` is the walnut), so every screen restyled at once.
- **Two colours with a meaning, never swapped.** Every way OUT is **bordeaux red** (`Variant = "exit"`: the Dialogue's LEAVE, the train's
  LEAVE, the new X); every way FORWARD is **green** (`Variant = "confirm"`: DEPART NOW, CREATE and JOIN PARTY, the Forge's buy buttons, the
  Chapel's TAKE, MAKE and LAY A SHARD). Gold-brown is the neutral action (WEAR, READ, CONTINUE). `Components.setVariant` repaints a built button.
- **The X.** The Forge, the Chapel and the pack have a small red square X in their top-right corner (`Components.closeButton`) and no
  "leave" button under the list; the Dialogue and the train keep their red button.
- **Panels fit the screen.** The Forge, the Chapel and the pack are as tall as the window allows (94%/78%) and their list scrolls inside:
  a panel taller than the window took no clicks in its list (found with a real mouse in the Hub).
- **A picture of every item (`UI/ItemArt`, `UI/ItemCard`, `configs/ItemArt`; `docs/systems/ItemArt.md`).** Twenty AI-generated meshes
  (Studio `generate_mesh`): the name, the picture (a ViewportFrame), how many, the rank, and a small arrow that opens a box with what the
  item is FOR, a TIP and its line of flavour (`Tip` is new in `configs/Items`, written for every banked item and the pages). Shown on the
  pack in a run (replacing the text rows) and on the Chapel's new **Stash** tab (two cards across), and as a thumbnail on the Tithe's shelf
  and the Reliquary's charms.
- **The Chapel has a fifth table, the Stash** (a storeroom: an iron-banded chest with its lid open, sacks, crates, a lantern; ring
  `chapel_stash`), and **has moved**: a column on the east side of the plaza facing the spawn, beside the path to the train (`BuildChapel`
  rotates the whole row, `FACING`). Nothing overlaps a building (checked with a part query).
- Seen in Studio: the Chapel's Tithe and Stash tabs after the restyle, the Forge, the Dialogue, the train's party screen, the
  pack in the Forgotten Lands (clipped by the short window), and a contact sheet of all twenty meshes. Not seen: the Reliquary, Altar and Journal tabs
  after the restyle, the Forge in a window tall enough to show all its rows after the resize, the pack's X.

## Version 0.34.0 — The Hub spends the stash: the Chapel (Tithe, Reliquary, Star Altar, Journal)

- **The Chapel (`Server/Hub/ChapelService`, pure rules in `Server/Domain/Chapel`, `configs/Chapel.luau`).** Four tables, one screen
  (`UI/ChapelUI`, four tabs, the forge's look), opened by four rings in the Hub (`configs/Interactions`: `chapel_tithe`,
  `chapel_reliquary`, `chapel_altar`, `chapel_journal`, models `Lobby.Chapel.<Name>`). Server-authoritative: the client sends
  `{action, id}` (`RequestChapel`) and is sent the whole state back (`ChapelEvent`); every change is saved at once, because the world
  loads the profile at the next boarding.
  - **The Tithe:** 60 bone dust for one of **today's shelf** of three (the same shelf for everyone all day, by UTC day number): hearty
    dish, oil pot, arrow bundle, bandage, tallow, grave silver. A pick that is a consumable goes to the **kit** (carried into the next run);
    grave silver stays in the stash for the Reliquary.
  - **The Reliquary:** the one **charm**, any relic of the six in the stash, worn run after run (`profile.loadout.charm`; Saint's Medal
    puts a bandage in the pack at the gate, the other five can be worn and do nothing yet, and the panel says so); and the **Blessed Edge**
    (1 Hollow Ember + 2 Grave Silver, one at a time): for the next run only, blows land 10% heavier (`RunModService` source).
  - **The Star Altar:** one star shard at a time, nine in all (`profile.altar.offered`); the ninth raises the Falling Star
    (`achievements.falling_star`, and a `FallingStar` attribute on the player in the Hub and the world, for the tabard later).
  - **The Journal:** the pages (`configs/Pages`, five of them, one for each Deed that is a place with a paper: the Sexton's Ledger, a
    Smith's Tally, the Clerk's Muster, the Marshal's Dispatch, the Chancery's Last Page), in the castle's order; a page not yet found
    shows only where it was written. They are new `page_*` items given by the deeds of chambers 4, 5, 7, 8 and 9 (`configs/Loot`,
    `configs/Items`), banked in the stash and never lost, even on a wiped run.
- **The gate hands it over (`Server/World/RunKitService`).** When a player's profile is in, in the Forgotten Lands: the kit goes into the
  pack, the charm's gift with it (a Saint's Medal: +1 bandage), the blessing becomes a run mod, and `kit` and `blessing` are cleared and
  saved on the spot (the charm stays on). Anything unused is banked back at the end of the run like everything else.
- **ProfileSchema v4:** `loadout = { kit, charm?, blessing? }` and `altar = { offered }`; v1 to v3 profiles migrate.
- **`tools/BuildChapel`** (run in the Hub place, Edit mode) builds the four tables: an alms table with a bowl of bone dust, today's three
  plates, candles and a hanging sign; a stone table with a glass casket and an ember, two candelabra and a cloth; the altar on three steps
  with a stele of nine niches, a shard hanging in light and two braziers; a lectern with an open book, quill, ink, a stool and a
  bookcase of rolls. The rings are drawn round whatever the models are, so the models can be dragged anywhere.
- `Chapel.spec` (12 specs: the daily shelf, the price, refusals that change nothing, charm, blessing, the ninth shard, the journal, what
  the next run is handed once, and a check that the config names only things that exist and every page is given by a deed). 157 specs pass.
- Verified in a Studio playtest of the Forgotten Lands with a copy of ChapelService booted there: every action through the real remotes
  (tithe, a pick not on the shelf, forge twice, three charms, nine shards and a tenth), the panel rendering the state, and then a fresh
  join receiving the kit (two arrow bundles and the medal's bandage), the blessing (x1.10 damage), the kit cleared and the charm kept.
  Not seen: the Hub itself (the models were built and looked at in the Forgotten Lands and removed; the Hub place has not been opened
  with this code), and the panel at full height (the Studio viewport was 394 px tall).

## Version 0.33.0 — Closing the run: the camp, the bank, the prisoner's due, the wipe

- **The run is settled (`Server/World/RunSettlement`, pure rules in `Server/Domain/Settlement`).** When the party leaves by the arch
  (`Trial/Exit`) or is wiped (`DeathService.onRunOver`), each player's pack is turned into their profile and emptied, the profile is
  saved, and a card shows what they carry home. **Won:** every banked thing goes home: gold becomes `profile.currency`, the rest the new
  `profile.stash` (ProfileSchema **v3**, a table of counts; v1 and v2 profiles migrate to an empty stash); the quest things (keys, the
  scribe's key) are never banked. **The prisoner**, if he is still alive at the end (`RunModService` flag `prisonerAlive`), pays every
  player +5% of their gold (`Loot.Rules.PrisonerGoldBonus`). **Wiped:** the castle keeps three quarters of the gold
  (`Loot.Rules.WipeKeepsGold` = 25% kept); the star shards and the pages come home all the same. The profile's stats count runs won,
  runs wiped and the best run's gold. It happens once per run; the party is sent to the Hub only after the card has finished (the server
  works out the card's length), and a Play Again cancels a way home still pending and re-arms the settlement.
- **The ending card** gets a ledger: "You carry home", a gold line and one line per kind of thing. The Won card says the prisoner's bonus
  in brackets; the Wiped card ("The Run Is Over", "The castle keeps what it keeps") says what was kept of what.
- **The camp (`Server/World/CampService`, `configs/Camp.luau`).** When a gate of chambers 1 to 8 goes up (`AreaService.onCleared`),
  3.6 s later a camp is lit in the passage mouth, against the wall toward the middle of the castle: a ring of stones with a fire (flame,
  light that comes up over a couple of seconds, smoke), a tripod and a steaming pot; a bench with a vice, hammer, saw, thread, cloth, iron
  bars and a lantern on a post; an iron-banded chest; a bedroll, a sack, a crate. **The fire heals** whoever stands within 13 studs, 3 a
  second. **The bench** (E; the panel `CampUi`, four rows with what each costs and what you have, a Make button): Bandage (3 grave cloth),
  Arrows (2 fletching + 1 rusted iron into an arrow bundle), Oil pot (2 tallow + 1 rusted iron), Torch (1 tallow + 1 grave cloth into a lit
  torch for 45 s). The server checks the distance to the bench, the needs and the room; the panel closes on E, Esc, a click outside, the
  walk away, or the ending. **The chest** gives one Sound find per player per camp (`Loot.camp_chest`). **The place is saved:** a fallen
  player wakes at the last camp lit (`DeathService.setRespawnPoint`), not at the castle's gate. A new run (Play Again) strikes the camps.
- Code: `BackpackService.reset`; `DeathService.onRunOver`/`onRunBegin`/`setRespawnPoint`; `AreaService.onCleared`; the net events
  `CampEvent` and `RequestCraft`; client `CampController` + `UI/CampUi`; `Settlement.spec` (6 specs: won banks all but the quest items,
  the prisoner's +5%, the wipe rule, whole gold, apply into the profile, v2 to v3). 145 specs pass.
- Verified in a Studio playtest: the bench makes bandage, torch and oil pot and refuses what it cannot (not enough of a thing, out of
  reach); the panel renders (and scrolls in a short window); a Won settlement banked 200 gold + 10 (the prisoner), the materials, and left
  the key; a Wiped one kept 25 of 100 and the star shard and lost the rest; a second settlement is refused; the fire healed 15 in 5 s; the
  profile survived a restart (DataStore backend). Not seen: the camp's look at full size (the Studio viewport was 394 px tall) and the
  respawn at the camp.

## Version 0.32.0 — Chamber 9, the Keep Steps: the King, the keep, the scribe, the way out (every chamber is now built)

- **The King (`Trial/King`).** One body, one health bar, a nameplate that says "The King" with two lines on its bar where he changes
  face; three faces, and they cannot be skipped (`KingFloor` on the model is a combat modifier that clamps every blow to the line, and
  he takes nothing while he changes face): **The Crowned** (shield on the arm, the sword; at 80% a horn and two spearmen out of the dark),
  **The Archer King** (the shield goes to his back, the bow into his hand; he leaps up to the landing at the head of the Steps and rains
  arrows on the court: a ring of pale frost shows where each one will land a second before it does, every second volley is an aimed
  shot that cover can stop; climb at him and he sidesteps across the landing), **The Hollow** (the seams of the plate open on a cold
  light, the shield is left, a great sword in two hands, faster; rings of frost grow over the court and slow whoever stands in them).
  He does not fall: at the bottom he kneels (the kneeling clip, held), and the prompt is a held **Release him** (5 s, banked, summed
  across players). The light goes out of his eyes, two points of the crown fall, and he pays the_king's table.
- **EnemyAIService can be taken over** for a while: `hold`, `tune` (speed, damage, windup, ranges, bow or sword) and `hooks` (what the
  windup and the strike DO while the brain keeps the telegraph, the facing and the animation); and the client takes an `AttackKind`
  attribute so one body plays three attack clips (bash, draw, sweep).
- **Bodies (`BuildUndead`).** `the_king` (blackened plate edged in gold, a crown on a bare gaunt head, bordeaux cloak with ermine, five
  sets of arms toggled by name: sword, shield on the arm, shield on the back, bow, great sword) and `undead_scribe` (an ink-stained
  robe, a cap, spectacles, a satchel of rolls, a quill).
- **The keep door (`Trial/Unseal`).** The bar is lifted out of its staples, tips and falls to the landing; the two oak-and-iron leaves swing
  in on their hinges one after the other (slow to start, a settle, dust at the foot); a line of pale chevrons comes up along the court
  and the Steps toward the door and pulses toward it. Done when somebody walks in.
- **The scribe (`Trial/Scribe`).** The only living thing in the keep. A conversation of nine lines over his head (the King, the well,
  the bells, the Company's names, the child's drawing, the way out), only while somebody is within 34 studs, never hurried, never twice;
  then the key (`keep_key`, carried). He gives another to whoever asks if the first is lost.
- **The way out (`Trial/Exit`).** The marshal's little door in the west of the hall: a held "Unlock" with the key; the leaf swings in; behind
  it three flights of nineteen steps, the wall-walk round the top of the keep, and an arch with a light in it. A held "Leave" in the
  light; the screen closes when every living player has it and stands there (`EndingEvent` → `EndingController`/`EndingUi`: a title in
  gold, four lines, "To be continued"), and ten seconds later the party is sent back to the Hub.
- **`tools/BuildKeepInterior`** builds all of the keep's inside: six pillars, the long table with chairs and candles, the hearth, banners,
  sconces and braziers, the scribe's desk and shelves, the stair tower and its partition and door, the wall-walk with railings and corbels,
  the arch, and the two leaves of the keep's own door. Checked with the pathfinder: hall to vestibule, vestibule to the head of the
  stair, the whole walk to the arch (each leg a route).
- **Deeds:** three papers (the Chancery's last writ, the Treasurer's reckoning, the words cut in the King's bench) pay a star shard
  and a brass stirrup.

**Checked in a playtest** (real prompts and keys): the fight through all three faces (the damage clamp at each line, the face changes, the
leap to the landing, the marked volleys and the aimed shots, the frost zones and the slow, the kneel), the banked "Release him" hold,
the keep door opening (leaf 104°, bar on the landing, eight chevrons), the scribe's whole dialogue and the key, the Unlock with the key
spent and the leaf opening (-102°), the Leave prompt, the ending card. **Not seen by eye after the first minutes**: Studio stopped
rendering during the playtest (the capture came back flat), so the Archer King's rings, the Hollow's seams and frost, the opening of the
doors, the hall and the stair tower with its lights, and the ending card have not been looked at; neither the sidestep nor the horn's
guard arriving, two players, the end of a real run.

## Version 0.31.0 — Chamber 8, the Inner Ward: the cut, the surges, the Hollow Knight, the mangonel

- **The cut (`Trial/Dig`).** The arch over the passage is down. Hold E at the face of the trench and the party swings a miner's pick
  (the chamber 5 pick; without it, bare hands at under half the speed): the stones in front of you are flung to either side, one by one;
  **let go and they roll back**, as far as the last timber frame set. Five lengths of twelve stones, a frame at the end of each of the first
  four (they drop in with a bounce and a cloud of dust), a roof of fallen masonry over it all. One length is packed hard (rolled; bigger,
  darker stones; half speed). A second pair of hands is worth half a first. A blow taken **staggers** the digger for 0.7 s. The sword is
  sheathed while you dig (WeaponVisualService) and drawn again after. The heap is the progress bar: nothing on screen.
- **Surges (`Trial/Surge`, a pressure kind).** One mass of the dead sent once, after a warning line and a delay, from named markers;
  heavy groups (`flat`) scale with the party only. The cut starts one on every frame set (the noise carries): shamblers and runners,
  spearmen and archers, a Hollow Knight with shamblers, two knights, a gravedigger and runners. `TrialService` passes `note` to pressures.
- **The Hollow Knight (`undead_knight`).** A new body (full plate over mail, a great helm with a crest and a visor slit that is not dark,
  the star on a torn surcoat, a great sword across the body), 300 health, `Armour = 0.4`, a one-second windup into a wide **sweep**
  (`ZombieAnims` "sweep": the body winds right behind the sword, then unwinds across the front). `ArmourService` is one modifier on the
  combat pipeline: damage x (1 - Armour x (1 - pierce)); the forge's **Weight** temper now carries `pierce = 0.6` (RunModService).
  Verified: 100 damage becomes 60 against plate, 84 with the Weight temper.
- **The mangonel (`Trial/Mangonel`, a deed).** The camp's counterweight trebuchet has lost its arm. Lift the arm into the axle, wind the
  windlass (ratchet clicks, the weight rising), bring a stone from the heap (one in the hands at a time), load the sling, pull the pin: the
  arm whips over, the stone leaves the sling at the top of the throw and comes down on the densest cluster of the dead 40 to 150 studs in
  front of the engine (190 damage at the centre, half at the rim, radius 15). The first throw pays a prize.
- **Three papers (`letters`, a deed).** The Marshal's order of the day, the surgeon's tally, the Marshal's unsent letter to the King.
- **`WorkPoseController` (client).** The body of a person at work: the server sets an attribute on the character (`WorkPose`, `WorkAt`,
  `WorkHit`); every client poses the arms, waist, hips and knees on the Motor6Ds after the engine's animation step (the pick goes up over
  the shoulder, comes down, the hips drop with it, a spit of grit at the face on every blow, a nudge to the camera, a flinch when hit), and the
  local player turns to face the work. The forge's hammer and the woodyard's axe will be more entries in the same table.
- **The north spawn of the Ward** moved behind the fallen tower (`Encounters.area_8`): the marker stood at the mouth of the trench.

**Checked in a playtest** (real prompts and keys): the trench dug end to end and the gate raised (4 frames, the packed length, slip-back
to the last frame, the surge notes), the plank-and-brace frames seen from inside, the knight walking, winding up and striking, the armour
numbers, the whole mangonel (arm lifted, wound, a stone taken, loaded, the pin pulled; five dummies in a row killed at the target).
**Not checked:** the pose of the digger from the front (the camera in a trench is cramped), the sweep from the front, two players in the
cut, a surge arriving mid-dig on a real run, the mangonel when two people use it at once, the third and fourth stones, phone performance.
No sounds yet (pick on stone, the windlass's click, the throw): there is no audio in the project to take them from.

## Version 0.30.0 — Chamber 7, the Rows: the prisoner, and three letters

- **The rescue (`Trial/Rescue`).** A villager is bound to the chair in the tavern (a living body, three coils of rope round
  him). Untie him with a held 20 seconds, **banked** across breaks and summed across players (two untie him twice as fast), the
  ropes falling away third by third, the prompt's ring always set to the time that remains. He is then a real unit
  (`prisoner_villager`: Players side, 90 health, does not fight) that follows the party; the task is done when he stands within 28
  studs of the passage out, alive. If he dies a second prisoner is found tied to the chair after 18 s, and a third; when those are
  spent the way opens and the bonus is lost. `RunModService` has **party flags** now: `prisonerAlive` is the +5% gold for the
  whole team at the end of the run (nothing settles the run yet, so the bonus is recorded, not paid).
- **The letters (`Trial/Letters`, a deed).** Three parchments in three houses (the clerk's last entry, a widow's letter to a man in
  the north, a child's drawing of the falling star), each opening as a page; all three read pays a Star Shard and a Mourner's Veil.
  `Read.place` is now the shared piece that lays a readable page on a table.
- **Followers cannot be lost (`EnemyAIService`).** A unit with `Follow` that is more than 80 studs from every player for 9 s, or that
  has wanted to walk and not moved for 6 s with nothing to fight, is put back beside the party. The test that found it: the freed
  prisoner stepped out of the tavern and stood on a stone corner block from which there was no route.
- **Indoors.** `EnemyService.spawn` and `spawnStatic` take an optional `floorY`: a ray dropped from above a room lands on its roof
  (the prisoner appeared eleven studs up in the first test).

**Checked in a playtest** (real prompts and keys): the chair with its ropes and the bound prisoner, the 20 s hold, his freeing,
the walk to the gate (after the fixes: he was put back beside the player when lost, and the trial completed with the flag
set); all three letters read and the prize in the pack. **Not checked:** the ropes falling away mid-hold by eye; the
death-and-second-prisoner branch; two players untying together; the dead going for him in a real fight; the new stuck rule
(only the far-away rule ran). The bound figure stands (there is no sitting clip yet) and shows the zombie idle.

## Version 0.29.0 — Chamber 6, the Great Hall: a pause, the doors, and the siege

- **The pause and the horn (`Trial/Siege`).** Walking into the hall no longer starts a wave. The trial gives 75 s (with a
  warning at thirty and at ten, in the world's terms: torches gathering, then moving), then a horn, then the chamber's
  encounter: three waves of spearmen, archers and the heavy ones (`configs/Encounters` `area_6`, rewritten for it).
  `ownsWaves` in the trial tells `AreaWaveService` not to start the old entry wave for this chamber.
- **Boarding (`Trial/Board`).** The hall's four `BoardPoint` doorways each take up to six planks, one per hold, built up
  from the sill; four seal a door. Planks are the ones carried from the woodyard (chamber 5); two racks of eight stand in
  the hall for a player who skipped it. Boarding is a deed (nothing waits on it); the gate rises when the siege is cleared.
- **A barricade is something the dead attack.** Each is a combat entity on the players' side with 150 health a plank (600
  sealed). The dead's rule is "go for the nearest thing that is not one of us", so they go for it: spearmen thrust, archers
  shoot, the heavy ones lean on it; when its health is gone it breaks (planks fly) and can be rebuilt. New in
  `EnemyAIService`: `approachPoint`: a model with `ApproachA` / `ApproachB` attributes is walked to by a standing place
  on one of its faces, not by its middle (a wall has no route to its middle), so the dead can besiege a door.

**Checked in a playtest** (real prompts, the keyboard tool): the racks and nail prompts, four planks sealing a door (600
health), all four doors sealed; at the horn 33 enemies came and the west door took 300 damage in about six seconds and broke
while the others held; the siege cleared in three waves (33, 31, 49 dead for one player) and the trial completed.
**Not checked:** the dead pouring through a broken door and the fight inside the hall by eye; arrows on boards; a second
player; whether 75 s is enough to fetch planks from the yard and nail four doors (probably not all four: that is the
intended pressure, and the racks make two possible); whether 113 dead for one player is too many.

## Version 0.28.0 — Chamber 5, the Smithy: the forge, the door that is burned, the woodyard, the mine

The third data-driven trial and the one the design calls the spike. Two jobs in any order, two deeds.

- **The forge (`Trial/Forge`).** Pump the bellows (hold E, again and again) to raise the hearth's heat; it bleeds away
  from full to cold in 55 s. Above the round's line (.70, .76, .82) the anvil takes a blow (hold 1 s); each blow costs
  38% heat. Three blows, then a **temper** at one of three stations, one per player: **Edge** +18% damage,
  **Point** +3 studs of reach, **Weight** +40% damage and a 35% slower swing. The coals brighten and the flame and
  light rise and fall with the heat, so the fire is the gauge (no number on screen).
- **`RunModService`** is new: per-player damage / reach / swing-time multipliers for the run, set by `set(player,
  source, mods)`, read by `MeleeCombatService` (the only edit to combat: three numbers around the weapon stats). The
  temper is its first source; relics and oaths will be others.
- **The door (`Trial/Burn`).** A timber door (16 planks, three iron straps, bracing) is built across the passage in
  front of the portcullis. Oil jars from the oil store (far west; two fit in your hands) are poured on it; an unlit torch
  from the rack is lit at the forge and burns 50 s (the carry to the far east is the clock, through the dead); held to the
  soaked door it catches, burns plank by plank and falls, and the gate rises.
- **Deeds.** `Trial/Chop`: the axe in the stump, six dead trees that fall over and give planks (the stack gives four more);
  12 planks pays a Sound-tier prize and the planks are carried to the Great Hall. `Trial/Mine`: eight veins in the
  adit, each rolled for whoever prises it (gold, iron, rarely silver); one hides the **pickaxe**, carried to the Inner Ward.
- New items (all carried, never banked): oil jar, unlit torch, axe, plank, pickaxe. `Torch.give` no longer empties
  your hands (a jar of oil stays when you take fire).

**Checked in a playtest** (real prompts, the keyboard tool): the forge through three rounds, the temper (Point: reach +3
confirmed in `RunModService`), oil jars, the torch from the rack, lighting it, soaking the door, the door catching and
falling, the axe, four trees and the planks deed with its prize, a vein opening and paying gold; the trial then completed.
Bugs found by playing, all fixed: (1) the forge's prompt text was rewritten every frame with the heat, which cancelled the
player's hold (a long hold needs a still prompt); (2) the anvil prompt was withdrawn the moment the heat crossed the line,
cancelling a blow already going down (now a 10% hysteresis); (3) the temper stations stood on top of the torch-lighting
prompt and the nearest prompt won; (4) the door's straps and braces did not fall with its planks.
**Not checked:** the pickaxe turning up (it is one of eight veins); a tree's fall seen by eye; the door burning seen
mid-burn (the capture came after); a second player; how the 55 s decay and the 50 s torch feel with real spearmen and
archers on you. Note: a ProximityPrompt's distance is measured from the player's camera in this engine build as well as
the character; keep MaxActivationDistance generous (>= 10) or a default camera will lose the prompt.

## Version 0.27.0 — Chamber 3, the Kitchens: the recipe, the pot, the five

The second data-driven trial, and the first that uses most of the verbs.

- **Read.** A parchment glows on the kitchen hall's table. Taking it up opens a page (`DocumentUi`, `DocumentController`,
  remote `DocumentEvent`): parchment on a dark veil, ink letters, the writer's name; it closes on Esc, E, a click, or
  the button. The recipe is rolled per run: four of seven ingredients (`Trial/Recipe`), so the same chamber is a
  different errand each time.
- **Gather.** Each ingredient is a small prop (sack, ham, herbs, bucket, crate, cask, crock) placed by looking, near the
  part of the kitchens it belongs to (`Trial/Place`, the winch's floor-and-clearance idea made shared). Carried as quest
  items: no pack place, never banked.
- **Cook.** Put them in the pot in the kitchen hall; it then simmers for 30 s **only while a player is within 22 studs**
  (steam sinks and the clock waits otherwise), and the smell draws the dead (`Trial/Tide`, started by the "simmer"
  signal, stopped when the phase ends). Then it gives five ladles of broth.
- **Feed.** A pen of stakes and rails is built at runtime on open ground (a gap faces the pot); five of the dead stand
  in it as brainless static bodies (`EnemyService.spawnStatic`: no combat entity, so they cannot be killed or chase).
  A ladle to each cures it: the body is swapped for a real `cured_villager` (or `_bow`) and it speaks.
- **The cured** look alive: `EnemyService.livingTint` turns the skin to a living tone and hides the curse's marks (eye
  glow, neck cords, veins, blotches). They are Players-faction, fight the dead, and **follow the party**: a new AI
  option `Follow` (`EnemyAIService`) makes a unit with nothing to fight walk to the nearest player and stop 9
  studs short (checked: two archers ran 150 studs to catch up and stood 9-12 studs away).
- **TrialService** learned: `ctx.shared` (a bag the tasks share), `ctx.hint` (a task's own top line), `ctx.signal`
  (starts pressure on an event), `untilPhase` (pressure that ends with a phase), `devDone` (a test hook).

**Checked in a playtest** (real prompts held with the keyboard tool; a temporary test script, removed): read → page
opens; gather four → phase advances; add to the pot → it simmers, enemies stream in; the pot waits while the player is
dead or away and resumes; five ladles; all five cured; the trial completes and the gate rises; followers catch up. No
console errors. A bug found by playing: one penned slot named `undead_shambler_scullion`, which is a body, not an enemy id,
so it had no body and swallowed a ladle: fixed, and a slot with no body now never spends one.
**Not checked:** the cooked broth's look, the pen in daylight, the cured at close range in the real fog, a second
player, how fast the cured die (the waves and the tide keep coming; they died in about half the runs).

## Version 0.26.0 — Spoils, the backpack, and the first data-driven trial (the Graveyard)

Design first (`docs/systems/Trials.md`, `docs/systems/Spoils.md`), then the first slice of each, checked in
a playtest.

**Spoils.**
- `configs/Items` now holds the catalog of what the dead leave: seven materials, four consumables, six
  relics, the star shard, the torch; each with a rank (Worn / Sound / Hallowed / Relic), a use line, a
  flavour line and a pickup look. `configs/Loot` holds the ranks, the rules and the drop tables (the
  dead by enemy id; containers; deed prizes).
- `Domain/LootTable` is the roll: gold scaled by depth and party, independent material chances, Sound and
  Hallowed rolls with **pity** (30 kills without a Sound-or-better drop forces one; 120 without a
  Hallowed upgrades the next Sound). Simulated 2000 kills: 3.2% Sound, 0.8% Hallowed, longest dry spell 30.
- `Domain/Backpack` + `BackpackService`: a pack of 16 places per player per run, gold as a counter,
  quest items carried in the hands (no place, never banked); `bankable()` says what survives a won or a
  wiped run (banking itself is not wired yet). New remote `BackpackEvent`.
- `LootService`: every kill is rolled for each player within 70 studs and the drops are **personal**: a
  part per drop with an `Owner`, hidden by `LootController` on every other client. They pop, lie, slide
  to the owner at 9 studs and are taken at 3; a full pack leaves them (and says so); they fade after 90 s.
- `BackpackHud`: the pickup log bottom right (rank-coloured, a Sound find also gets its flavour line),
  a gold line, and the pack panel (button, or `B`) where every row says what it is for.

**Trials.**
- `Domain/TrialRun` (pure, spec-tested): phases in order, tasks `all` / `any` / `count`, deeds that never
  gate. `configs/Trials` is the data; `TrialService` runs it (grace, tasks, pressure, the top line, the
  gate) and each verb is a module under `Server/World/Trial/`.
- **Chamber 4, the Graveyard, is the first trial.** Carry fire from the chapel altar to four braziers; a
  torch burns 25 s (its flame is the clock), lights one brazier and is spent, and a lit brazier is itself a
  source. Each section's graves keep giving up the dead (`Rising`: six graves a section, a pulse every 9 s,
  capped, scaled by party and depth, every fourth pulse a Gravedigger) until that section's brazier burns.
  The deed — toll the belfry bell — brings the hardest hour and pays Grave Silver and a Saint's Medal.
- Chambers 1 and 2 are untouched (their own services still call `AreaService.clear`).

**Checked in a playtest** (real server modules; a temporary test script, removed): 139 specs pass; a kill
rolls drops for the player, the magnet and the take work, the log, the gold line and the pack panel draw;
the real prompts gave a torch (hold E at the altar) and lit brazier 2 (hold E), then the other three; the
trial completed and the gate rose; the bell brought its answer and its prize fell. No errors in the
console. **Not checked:** the dead climbing out of graves was seen only in counts, not by eye; the
torch in the hand and the brazier flame were seen once (the flame was too tall: 13 → 9); phone frame rate
with a full chamber; the camera keeps losing the player in the dark chapel shot.

Notes: the pickups are server parts with per-client hiding; at 90 pickups the oldest goes. Roblox's
`Humanoid.Health = 0` does not kill a combat entity: damage it through `CombatService`.

## Version 0.25.0 — The dead are in the game: bodies, motion, and attacks you can read

Until now no zombie body and no zombie animation had ever been in the game (the unit was a red box).
Now:
- **Bodies.** `EnemyService` clones a sculpted body from `ServerStorage.Assets.Undead` when the unit's
  config names one (`Body` in `configs/Enemies`: the shambler picks a guard or a scullion, the others
  one each; the King wears the shieldman as a placeholder). Units with no `Body` (the cured villagers,
  the training dummy) keep the box. The body is tagged `TLK_Undead`, Atomic for streaming, and carries a
  gait `Variant` 1–3 for life.
- **Field kit.** The fine kit (80k–420k triangles a body) is too heavy for a wave, so the game uses the
  same shapes at twice the voxel size (`tools/BuildUndeadKit` `QUALITY = "field"`; 8k–70k triangles a
  body, 82–118 parts). The fine kit is not kept in the place; rebuild it with `QUALITY = "fine"` for
  close-ups (it takes several minutes, in batches).
- **Attacks are windup → strike → recover** (`EnemyAIService`, numbers in each enemy's `AI` block:
  `Windup`, `Strike`, `Recover`). The body stops and faces you, keeps turning for the first 65% of
  the windup, then locks; damage lands at the strike on whoever is still within reach and in front.
  Step out and it hits air. The first time it sees you it stops and cries out (0.9 s) before it chases.
  Shambler 0.8/0.15/0.6, runner 0.45/0.2/0.5, gravedigger 1.1/0.18/1.3 (stuck), pikeman 0.8/0.14/0.7,
  archer 0.9/0.1/0.5, King 0.9/0.2/0.8.
- **State on the model.** The AI writes `State` (Idle, Walk, Run, Aggro, Windup, Strike, Recover,
  Death), `Seq`, `Move`; `EnemyService` writes `HitCount` and `Fall`. Nothing is sent per frame.
- **Motion.** `Shared/Anim/ZombieAnims` authors the clips in code (idle, three walks, run, aggro, flinch,
  three deaths, six attacks built from the unit's own timings) in the same style and angle convention as
  the sword's; `Client/Controllers/ZombieAnimController` plays them on every tagged body, only within 170
  studs of the camera.
- **Death.** A killed body is not deleted: it falls one of three ways, lies 3.2 s and sinks. It leaves the
  combat registry at once, so nothing targets it.

Checked in a playtest (the real server modules, a harness script that was removed afterwards): spawn,
Idle → Aggro (0.9 s) → Walk, Windup → Strike → Recover cycles on every type, the player taking damage and
dying to four shamblers, kills producing the three falls with the body lying on the ground, the sculpted
spade, spear, bow and shield on the right bodies. Not checked: flinch seen with eyes, frame rate on a phone.

Notes: the dead notice you from further than I assumed (the wave starts from the east side of the
chamber, x = 157); `DetectionRadius` is unchanged. In the Studio MCP, `require` from `execute_luau` gives a
SEPARATE copy of every module (its AI never runs); drive the real game from a script placed in the
place, as the temporary harness did.

## Version 0.24.0 — The dead, the company's arsenal, and how they move: design, and a first line-up

**Design, before code** (the developer's order: look and animation first, mechanics after):
- `docs/systems/Bestiary.md` — *the dead keep their stations*: every enemy is a person of the fallen castle
  (cook, sentry, sexton, guard) doing their job wrongly. The curse has three tells (grave-wax skin, the
  Hollow Light in the eyes, frost breath) and the dead move out of rhythm. Asterfall's device is a falling
  star on bordeaux and gold. Roster: the five built types kept, five proposed (Shieldman, Sexton, Cinder,
  Hollow Knight, optional Hound), each asking the player a different question; chamber *dressings* so no
  two are alike; the King in three phases, ending in a release, not a kill (Story §8).
- `docs/systems/Arsenal.md` — movement (sprint, roll, kick, stamina), guard/parry/riposte, poise and
  finishers, damage *styles* (slash/pierce/crush against armour), nine more weapons and shields built
  around the four that exist, ranged, armour, and the run: forge tempers, spoils of the dead, Oaths,
  mastery, deeds, records. The sword stays the developer's two cuts and a guard.
- `docs/systems/Animation.md` — the sword work's rules promoted to house rules, the attribute protocol
  that drives the dead's clips, the clip catalogue, hit-feedback numbers, effects, sound list, budgets and
  the order of work with a "done when" for each step.

**Built:** `tools/BuildUndead.luau` builds seven undead masters (104–156 parts each) into
`ServerStorage.Assets.Undead` and stages a line-up outside the gate for a picture. v2 (the realism pass): round
limbs and ball joints, a real skull (cheeks, sockets, teeth, hanging jaw), fingers, exposed ribs, veins, decay,
torn strips for every hem, cloak and tabard, riveted and weathered metal, poses baked into the joints and the
body grounded on its lowest foot. A playtest proved that the developer's `SwordAnims` clip drives this rig
unchanged. **Nothing in the game uses these bodies yet:** `EnemyService` still spawns the red box, and no
zombie animation exists (the only animation in the game is the sword's).

**The fine kit (v3):** `tools/BuildUndeadKit.luau` sculpts 21 pieces from small cubes (0.02–0.03 studs;
~400k cubes in all) and fuses them by material into UnionOperations that keep every cube's colour: four heads,
three helmets and a coif, sword, spear, longbow, arrow, kite shield, spade, brigandine, hauberk, pauldrons,
vambraces, greaves, quiver. The bodies wear them. Heavy in triangles (80k–420k a body): a lighter field
version is the next step before the dead fight in waves (see `Bestiary.md` §10).

## Version 0.23.0 — Streaming and detail LOD: the nine chambers fit on a phone

The place was ~64k parts, ~495 lights and ~430 emitters with StreamingEnabled off: every client
downloaded and drew the whole castle. Measured in a playtest:
- **Streaming on** (`Workspace.StreamingEnabled`; a script can switch it on but cannot set the
  radii, so the defaults stand: 128 min / 1024 target, which a phone lowers by itself). A client at
  the hill held ~15k parts, at the gate ~34k, against 64k. Every building (each direct child Model of
  `Decorations.AreaN`) is **Atomic**, so a house arrives whole, never a floor without its wall; the
  Shell and the arrival pad are **Persistent**.
- **`tools/OptimiseCastle.luau`** sets all of that and tags lights and emitters `TLK_Lod`. Run it
  again after any build tool (it only sets properties and tags; MODE "undo" reverses it).
- **`Client/Controllers/DetailLodController`** switches tagged lights (120 studs) and emitters (150
  studs; x0.7 on a phone) off beyond that distance from the camera. At the gate the client held 262
  lights, 47 of them lit, and 239 emitters, 53 emitting. Mechanics that light or douse a fire set the
  attribute `LodWant` on it (see the controller's header). The red light in the last tower and the
  smoke seen from the hill are under `Surroundings` and are left alone.
- `IntroService`: when the party is put back at the gate, the body stays anchored until
  `Player:RequestStreamAroundAsync` says the ground there has reached that client (it was 800
  studs away a moment before); all players are placed at once.

Checked after the change: 111/111 stairs and ramps, 29/29 upper floors and decks, 27/27 spawns and
every chamber's way through still route (the server sees the whole world, streaming or not); the
playtest boots clean (14 client, 32 server modules), the intro runs, area 1 starts its first wave;
every script in Studio equals the file on disk (136 of 136).

## Version 0.22.0 — The Rows, the Inner Ward and the Keep Steps: all nine chambers built

**Chambers 7–9 rebuilt** by `tools/BuildWards.luau` (sections Area7–Area9). Every chamber of the
castle is now built by the one tool; see `docs/systems/ChamberThemes.md` for what stands in each.
- **7 The Rows**: two streets of seventeen houses, each written out by hand and none alike — eaves or
  gable to the street, one storey or two, jettied or not, thatch or shingles, washed in seven
  colours — with trade signs on iron brackets, water butts, dead flower boxes and bunting; the
  market square with its roofed cross, stalls and stocks; the market hall (stone arcade, guild room
  above) and the tavern, where the villager is tied to a chair; gardens, a privy, a hen house.
- **8 The Inner Ward**: the last line — palisade, gate, two breaches, a firing step you can climb,
  stakes, braziers; the field hospital, the command tent and its map, stands of spears, a broken
  mangonel, a burning cart; the marshal's house with a fighting deck; a pyre; and the tower that
  came down across the yard, its top the only high ground, reached by two slopes of rubble.
- **9 The Keep Steps**: the keep (68 × 56, parapet 72, turrets 84) with its door shut and barred at
  the head of a great flight of steps; kings in stone, a dry fountain, the guard's last ring, the
  royal carriage on its side; the treasury, the chancery, the guardroom, a knot garden gone brown.
- The places the area mechanics need are named: `PrisonerChair` (7), `PassageRubble` (8),
  `KeepDoor` (sealed) and `ScribeSpot` (9). The keep has no stair inside: nothing reaches the
  wall-walk until the ending opens it.
- Library: houses take a limewash colour (their gables follow it) and can hang their door on the
  right post (a door in an end wall must not lie across the stair foot); trade signs, bunting,
  flower boxes, the market cross, stocks, the prisoner's chair, tankards; palisades, stands of arms,
  a mangonel, cots, rubble slopes, a fallen tower; statues, a fountain, a knot garden, the keep and
  its great stair.

**Fixed while building**: a tavern table behind each door made a funnel the pathfinder would not
pass (the left half of the floor was cut off); a sack at a stair foot; a paving edge 0.12 proud of
the keep stair's head shut the landing off (the same kind of lip as the gallery's). A rolled drum of
the fallen tower may sit a little untrue: the walking surface is an invisible deck over it.

**Verified in Studio**, all nine chambers: 111/111 stairs, ramps and door steps and 29/29 upper
floors and decks route from the yard; 27/27 spawns reach their objective; every chamber's entry →
passage is open, and in chamber 9 the way up to the keep's landing. A playtest boots clean (32
server / 13 client modules). Place ~64k parts, ~490 lights.

## Version 0.21.0 — The Graveyard, the Smithy and the Great Hall; the dead get upstairs

**Chambers 4–6 rebuilt** by `tools/BuildWards.luau` (sections Area4–Area6), the same way as 1–3 —
see `docs/systems/ChamberThemes.md` for what stands in each:
- **4 Graveyard**: a stone chapel used as a mortuary, its churchyard (broken wall, lychgate, old
  graves, table tombs, a broken cross, a family vault), the new field of graves dug too close, some
  open, a pit dug into the terrain with the shrouded dead in it, a burning pyre, the sexton's house
  and his coffins, a charnel house, a timber belfry you can climb.
- **5 Smithy**: a stone forge open in six bays with two hearths and two stacks, the armoury with a
  loft, the smith's house, a mine cut into a rock hill in the terrain (adit on timber sets, rails,
  tubs, gold in the walls), the oil store, a rack of unlit torches, dead trees with an axe in a
  stump, a saw pit and sawn planks, a bloomery and a smoking charcoal clamp.
- **6 Great Hall**: a 120 × 46 stone hall with an open timber roof (arch-braced trusses, slates, a
  louvre over the hearth). The road runs through its screens passage, under a minstrels' gallery
  you can climb; dais, high table, cloth of estate, chandeliers, banners, tables thrown over and one
  still laid. Solar wing, buttery, the court of the last feast under pavilions, the lord's garden.
- **The places the area mechanics need are built and named** (not the mechanics): four unlit
  grave braziers, the forge with its bellows and anvil, the torches, the oil, the choppable trees,
  the planks, and a `BoardPoint` in each of the hall's four doorways (AreaPlan.md lists them).
- New in the building library: stone walls with double doors, pointed (lancet) heads, open bays,
  archways and any thickness; stone gables; several chimneys to a roof; buttresses, quoins,
  flagstones; graves in five states, headstones, coffins, shrouds, tombs, crosses, churchyard walls,
  a lychgate, a bell, dead trees; forge hearths, a grindstone, a weapon bench, mail on stands, sword
  and torch racks, oil jars, stumps, mine tubs, rails, timber sets, a bloomery, a charcoal clamp;
  trestle tables, benches, banners, chandeliers, sconces; terrain dug (a pit) and heaped (a hill).

**The dead can now reach every upper floor, not just the top of the stairs.** A new check stands
on each upper floor (`UpperProbe` / `DeckProbe`) instead of on the stair head, and it found that in
every cottage the flight ran into the end wall: whoever climbed it stood on the top step with
nowhere to go. Fixed in all six areas:
- house stairs are steeper (43°; the pathfinder climbs 45°, not 48°) and every one now arrives on a
  landing at least 2.6 wide; the narrow two-storey houses are 2 wider (18→20, stone 22→24), and
  the builder warns if a house is too short for its stair;
- door leaves swing right back against the wall (155–165°): a leaf standing square into a room cut
  a cottage in half; stone doors hang on the inside face;
- a 0.22 lip at the gallery's stair head, an anvil 1.6 inside a forge bay (the area-2 forge bay that
  never routed), a barrel rolled in front of a bay and a shelf in a doorway were all removed.
- Verified in Studio: 62/62 stairs, ramps and door steps and 15/15 upper floors and decks in
  chambers 1–6 route from the yard; 18/18 spawns reach their objective; entry → passage open in all
  six chambers. A playtest boots clean (32 server / 13 client modules). Place ~52k parts, 390 lights.

## Version 0.20.0 — A bigger castle, and the first three chambers built to be believed

**The castle is 25% bigger both ways** (300 × 1800 → 376 × 2250; chambers 200 → 250 deep).
- `configs/Castle.luau` (new) holds the numbers. `tools/BuildBattleground` (new MODE "resize"),
  `tools/BuildLand`, `tools/BuildSurroundings`, `AreaService` and `WinchService` all read them; no
  copy of the castle's size is kept anywhere else.
- Resize keeps everything: walls whose length changed are rebuilt (in runs of ≤1000 — a part longer
  than 2048 is silently clamped, which left holes the first time), every tower, passage, marker,
  building and light is moved whole. The moat, reeds, mist and the smoke moved out with it; the old
  moat inside the new walls is filled (`BuildLand` MODE "castle").
- The old chamber tools (`BuildChambers`, `LightCastle`, `CleanSlate`) refuse to run on the resized
  castle instead of building in the wrong place.

**Chambers 1–3 rebuilt** by `tools/BuildWards.luau` (new) — see `docs/systems/ChamberThemes.md`:
- A building library made the way buildings were made: stone plinths with quoins, timber frames
  (sill, posts, rail, braces, close studding upstairs), daub panels set back from the frame, jettied
  upper floors on joists and a bressumer, thatch 2.6 thick with a rolled eave, a sedge ridge and
  hazel liggers, plank doors on strap hinges, mullioned windows with shutters, rubble-stone walls
  with dressed jambs and oak lintels, chimneys, fighting decks, lean-tos, open sheds, ruins.
- Generated PBR materials (`TLK_Thatch2/3`, `TLK_Daub`, `TLK_OakBeam`, `TLK_OldPlanks`, `TLK_Rubble`,
  `TLK_Charred`, `TLK_Shingles`, `TLK_Hay`, `TLK_Burlap`, `TLK_YardMud`, `TLK_Cobbles`) and textured
  mesh props (barrel, cart, anvil, sacks, firewood, trough, crate, table, bed, cauldron, shelf, bread
  basket) in `ServerStorage.Assets.Props`. Mud and cobblestone terrain use the generated textures.
- New roads painted into the terrain, cobbles with mud verges, grass along the walls; torches on the
  walls again; braziers, hearths, glowing windows, smoke from chimneys and burnt buildings.
- Area 1 ~4.5k parts, areas 2 and 3 ~2.7k each. Place total ~39k parts.

**The dead can follow you up.** Every raised floor is reached by a flight whose walking surface is an
invisible ramp, every doorway has steps with a ramp under them, and:
- `EnemyAIService` now follows the floor (each step finds the surface under it: up 2.2, down 40), takes
  a route instead of a straight line when the target is on another level, gathers underneath when
  there is no route, routes with a 1.0 radius (at 2.4 or 1.6 the pathfinder judged every door and
  stair impassable), and turns at waypoints within 2 (at 4 bodies met stairs from the side).
- Verified: all 32 doors, stairs and decks in chambers 1–3 route from the yard; a playtest had four
  of the dead climb the watch platform and reach the player on it. Every route from the entry to the
  passage, and from every spawn to every objective, is open.

## Version 0.19.1 — Both places caught up, and published for testers

Both places were brought level with the repo and **published** (2026-10-18) so testers can play.

- **Kingdom Hub**: 20 shared scripts were behind the repo — 12 stale (Net, Scaling, Encounters, Enemies,
  Difficulty, Missions, Look, EnemyBrain, CombatController, MissionController, Mission.Types, the
  EnemyBrain spec) and 8 missing (Intro, IntroController, IntroUI, AreaController, AreaHud, ObjectiveHud,
  WeaponAnimController, Shared.Anim.SwordAnims). Now 120 of 120 match disk.
- **Hub bug fixed**: `StarterPlayerScripts.Client` held a second, older `Core`, `Controllers` and `UI`
  folder (left by an old sync), so two `Bootstrap`s ran and every client controller booted twice.
  The stale copies are gone; one Bootstrap runs.
- **Forgotten Lands**: `Interactions` and `DialogueUI` were older than disk (no voiced lines) and
  `Look` was missing. Now 134 of 134 match disk.
- The Studio edit camera was left `Scriptable` by the screenshot work in both places (only selecting
  worked); it is back to `Fixed`.
- Verified: `rojo build` clean for both projects; a playtest of each place boots with no script errors
  (Hub: 18 server / 13 client modules; Forgotten Lands: intro → area 1 → wave 1).

## Version 0.19.0 — A castle with people's things in it, and fire

The nine chambers were bare yards with no light in them at all — not one Light instance inside the
walls.

**The chambers are furnished again** (`tools/BuildChambers.luau`, `Battleground.Decorations`, ~4.2k parts):
the guardhouse and barracks of the Outer Ward, the stables and farrier's, the bakehouse and ovens, the
chapel and its graves, two forges and the smith's house, the Great Hall, seven houses in the Rows, the
fallen tower in the Inner Ward. The tool was reused, with four changes:
- the stone road is NOT drawn (`DRAW_PATH = false`; two parts roads were taken back in Aug 2026). The
  route is still computed, and every building keeps off it;
- the markers are READ from each chamber (spawns, objectives, Checkpoint, Storyteller) instead of the old
  assumed positions, plus the arrival pad, the winch, and the throne room;
- every footprint is tested against the towers and walls, so nothing is built through a tower;
- big buildings are placed as rectangles (`placeRect`) on a grid search: as circles the Great Hall, the
  fallen tower and three of the Rows never fitted beside the road. The hall is 64 x 44 now (was 64 x 90),
  the fallen tower 70 long, and the house plaster darker (it read as fresh whitewash).

**Light** (`tools/LightCastle.luau`, `Battleground.Lighting`, ~2k parts, 150+ lights, none with shadows):
- torches on the walls (cast at the stone, so each bracket sits on it), a torch either side of every
  passage so the way on is the brightest thing in a room, four braziers per chamber off the centre;
- ~22% of the towers' window openings glow ember (`MODE = "undo"` puts them back);
- a fire inside half the houses, a fire pit and two chandeliers in the Great Hall, candles on the altar;
- torn banners on the walls, ash falling through every room, and battle clutter — bones, blades,
  arrows, shields, helms, scorch marks — more of it the deeper you go;
- chamber 9 is the throne room: a dais against the back wall, an empty throne, a red carpet, two kings
  in stone, fires burning red and the back wall washed red.

Checked: nothing solid stands on any enemy spawn; a Studio playtest runs intro → skip → area 1 →
barricade → wave 1 (15 enemies) with no new errors. The place is now ~29k parts, 164 lights.

**Tooling**: tools are no longer pasted into Studio. A tiny local server (node, 127.0.0.1 only) serves
the repo's text files and the command bar loads them with `HttpService:GetAsync` + `loadstring`, with
`HttpEnabled` switched on only for that one call and straight back off.

## Version 0.18.0 — The Forgotten Lands get a horizon, and an arrival

The castle stood on a flat plate of earth that ended 900 studs out, under a red sky, ringed by a thin
turquoise ditch. It now sits in a land.

**Look** — new preset `ForgottenDusk` (`configs/Look.luau`): Look A an hour later. Cold blue-grey haze,
a heavy cloud deck, a moon, and only a bruise of red where the sky meets the hills. Water is black and
still. `ForgottenBaseline` is the exact old look, kept as the undo. `tools/ApplyLook.luau` now also sets
the terrain's water (`Water` section).

**Land** (`tools/BuildLand.luau`, terrain only, nothing inside the moat touched):
- The moat is rebuilt as one ring, 80 wide (was 44): mud bank, a shallow shelf, deep black water at y −6.
- Ground out to 4.8k × 6.3k studs. Flat by the moat, rolling hills from 100 out, mountains 1.3k–1.9k out
  all the way round, so the world ends in rock and haze. Rock and slate on the heights, dead grass, earth
  and mud patches below.
- A hill 800 studs in front of the gate, with a clear sight line to it, and a paved road down to the bridge.

**Surroundings** (`tools/BuildSurroundings.luau`, `Workspace.Gameplay.Surroundings`, ~5,000 parts, none
collide — it is all behind the castle wall):
- Moat: stone revetment with coping, buttresses and a green waterline; reeds; sharpened stakes on the far
  bank; a sunk cart, a half-sunk boat, a fallen tree, floating planks and barrels; mist lying on the water.
- Bridge: stone, two arches on cutwater piers, then the drawbridge left down, planks missing, chains
  running up into the gatehouse. Two braziers at its foot and two torches at the gate: the first warm
  light in the world.
- Outside: a burnt village (seven cottages, a well, two still smouldering), an old battlefield (rows of
  graves, weapons left standing in the earth, a trebuchet that never fired, torn banners), a gallows,
  ~240 dead trees in patches, rails ending at a broken buffer stop, and a wayside shrine whose candles
  are still lit.
- Smoke rising inside the walls, and one red light in the highest tower of the last chamber.

**The arrival scene** — new: `configs/Intro.luau`, `Server/World/IntroService`,
`Client/Controllers/IntroController`, `Client/UI/IntroUI`; remotes `IntroEvent`, `RequestIntroSkip`.
- On arrival the party stands on the hill and sees the castle: title card, letterbox, six shots from
  camera marks (`Surroundings.Intro.Cam1..6`, movable in Studio), and six lines. Each line is said by a
  player in the party, shown by their display name on a gold plate above the text; the order is shuffled
  per run, and alone the one player says them all.
- Skip is a vote (more than half; alone, one press). Sized for a thumb (48 px), text scales with the
  screen.
- Then black, everyone is on the arrival pad, and the run starts. Bodies are taken up the hill the moment
  they appear, so chamber 1's barricade and waves only arm once the scene is over. `ChapterService` now
  waits on `IntroService.whenFinished`.
- Verified in a Studio playtest (solo): scene starts, lines show under the player's display name, the
  camera changes shots, the scene ends on time, then area 1 → waves → chapter start, in that order.
- First look with screenshots (`assets/Images/Reference/forgotten-lands-exterior_2026-10-18.jpg`), and
  what it changed: the haze hid the castle from the hill entirely (density 0.44 → 0.3, haze 2.4 → 1.5);
  the cloud deck sat on the mountains like a lid (cover 0.74 → 0.6); the ground and moat went pure black
  (outdoor ambient and exposure lifted); the water now reflects the sky. The talking shots were turned
  round — from the front the castle is behind the camera — to over-the-shoulder shots, with a cold moon
  fill on the party. The braziers were too small to read: bigger, brighter, shadowless.

## Version 0.17.2 — The veteran speaks in short breaths

- The Storyteller's speech is now ten single sentences (`configs/Interactions.luau`), each replacing
  the last on screen, instead of four long paragraphs. Holds are shorter to match.
- `DialogueUI` reads any line that has no `Sound` aloud with Roblox's built-in text-to-speech
  (`Dialogue.Voice`: VoiceId, Pitch, Speed; `Enabled = false` turns it off). The text paces itself to the
  voice. A line with its own recording still wins. Verified in Studio that the voice loads
  (2.4 s for the first sentence); how it *sounds* is not verified.
- The built-in voices are a stand-in. The intended voice — an old British veteran — is now recorded:
  ten clips (`assets/Audio/Storyteller/veteran_01..10.mp3`, ElevenLabs voice "Veterans Voice, Rblx",
  model eleven_v4, one file per sentence, in the order of `Lines`). Uploaded through the Asset Manager
  (creator = the experience's group) and wired into each line's `Sound` in `configs/Interactions.luau`.
  All ten load in Studio with the expected lengths. How they sound in the scene is not verified yet.

## Version 0.17.1 — The camp is closed

Nothing stopped a player leaving the Hub. The chain-link fence is 9.6 studs tall (a jump and a
stack of crates clears it), and on the north side there was no fence at all, only the railway
and a plain a thousand studs wide. Nothing here touches gameplay code, and the fence itself is
untouched.

- **`tools/BuildBoundary.luau`**: an invisible wall, 50 studs high and 4 thick, in
  `Lobby.Invisible.Boundary`, on one closed outline read from what is already there: the fence's
  three sides on the fence's own lines; the gaps beside the train on the north, closed at the
  fence's ends; and a pocket round the train and the four wagons, 6 studs (about 1.7 m) outside
  them, so the rake stays in the playable area and a player can still walk round its ends. The
  walls stand outside the outline, so nothing sticks into the camp. 35 pieces, about 1,000 studs
  of wall. `preview`, `build`, `verify` and `remove`; move the fence or the train, run `build`
  again, and the outline follows.
- **The wall does not touch the camera.** It is `Transparency 1` and `CanQuery false`: Roblox's
  default camera only pulls in for opaque, collidable parts it can raycast to, so the player can
  zoom out past the wall. Only the character is stopped. The chain-link's own parts are opaque and
  collidable, so on the three fence sides the *fence* still pushes the camera in, as it always did
  (left as it is, on purpose).
- **Checked three ways.** `verify` samples 12,880 points along the outline: no gap, nothing
  protruding into the camp, every piece invisible, collidable, not queryable and anchored. In a
  real playtest a character was ordered to walk out through every side, the corners and both ends
  of the train pocket, and to keep jumping the whole way: all 13 stopped inside, and the two bare
  north shoulders (no fence there) show the barrier stops a body on its own.
- **A palisade was tried and rejected.** A wall of sharpened logs (1,781 parts) replaced the
  chain-link briefly. It was too tall and not wanted, so the chain-link was put back exactly (82
  segments, same positions, checked) and the tool was deleted.
- **Not verified:** the camera in a running client. The Studio window was not rendering during
  the playtest, so the camera never moved; only Roblox's rule for it was checked.

## Version 0.17.0 — The Hub gets a look

The game was playable and looked like a prototype: a pale sand "road" across a flat plain,
under a flat blue sky, in lamplight that did not exist in play. Nothing here touches gameplay.

- **`configs/Look.luau` + `tools/ApplyLook.luau`**: how a place looks — lighting, atmosphere,
  sky, clouds, post-processing, the colour of each terrain material — is now **data** with
  named presets, baked into a place at edit time. Zero cost while the game runs. `Baseline` is
  the Hub as it was; `DarkRealistic` is the locked base look; `StylizedDarkFantasy` is kept as
  a reference. `Lighting.Technology` cannot be touched by a script and is left alone.
- **Look A locked** after an A/B test on four fixed cameras. Overcast, cold, desaturated; warm
  light only from fire. The doubled Bloom is gone. The rules, palette and ground vocabulary are
  the Style Bible in `docs/systems/Presentation.md`.
- **`tools/PaintGround.luau`**: the terrain was a flat slab of `Ground` with the roads as one
  layer of `Sand`, whose rippled texture read as desert whatever colour it was given. Colour
  cannot fix a texture, so it changes the *material* of the top layer: paving on the roads
  (285 of their 308 voxels), mud at lane edges and shores, weeds along the fence, patches of
  grass and stone beyond it. Heights and the authored road shape are never touched. It has
  `preview`, `apply` and an **exact `restore`** (the road positions are recorded on the
  terrain).
- **`tools/PreviewRuntimeLights.luau`**: the lamps are hand-placed at stock strength
  (lantern posts 2.4, range 24) and `LightService` retunes them only when the game runs
  (0.8, range 40), so the Studio view overstates every lamp two to three times. The tool
  stamps the runtime values on for judging and restores the originals exactly on `off`.
- **Not done, on purpose:** the placeholders (train wagons, chain-link fence, flat horizon),
  set dressing, VFX, and the Forgotten Lands look. They are in `docs/Todo.md`.

## Version 0.16.0 — A sword you can see

- **`Server/World/WeaponVisualService`**: the player was punching. Combat has been
  numerically correct since the vertical slice and has never had a weapon on screen —
  you could not read your reach, tell whether a swing came out, or tell you were armed.
  The equipped weapon is now built from parts (hilt, binding, pommel, crossguard, fuller,
  twin edges, point) and welded to the right hand, with a `Trail` on the blade that is
  off except during the strike.
- **The swing is procedural.** Roblox animations need an uploaded asset id and this
  project has none, so the right shoulder's `Motor6D.C0` is driven through wind-up →
  strike → recover in ~0.47s. C0 rather than the Animator's `Transform` channel for two
  reasons: server C0 changes replicate and `Transform` does not, and because the joint
  is `Part0 * C0 * Transform * C1⁻¹` the offset composes **on top of** the idle/walk
  animation instead of fighting it. `GRIP` is the single constant to adjust if the
  sword sits wrong in the fist.
- **The winch is a HOLD, not a tap.** No more banked notches: hold E and the gate climbs
  at 1/14 per second, let go and it falls at **×1.5** from that same frame, with no
  grace. Fourteen unbroken seconds gets you through, so the room has to be cleared
  enough to give you fourteen — and every second spent swinging costs a second and a
  half of height. Each extra pair of hands adds half a pair's worth.
- **Highlights no longer draw through walls** (`DepthMode.Occluded`). Nine boxes lit up
  through the stables from the doorway is not searching, it is reading a map.
- **Enemies notice you from across the room.** Detection radii were 40–60 in chambers
  300×200 studs with spawn markers up to 150 away, so the dead stood where they spawned
  and were never seen. Shambler 45→110, runner 60→130, heavy 40→100, spearman 55→120,
  archer 85→145, King 120→200, with leashes at roughly twice that so they follow you
  through the arch instead of turning round in the doorway.

## Version 0.15.0 — The dead, in every room

Areas 1 and 2 both played correctly and both played wrong: you cut three ropes, found
a handle, wound a winch, and nothing ever came. Every line written into those mechanics
— progress is kept when you break off, the winch slips while you fight — assumes there
is something to break off *for*.

- **`Server/World/AreaWaveService`**: walk into a chamber, that chamber's encounter
  starts (after a 3s breath). The waves are **pressure, not the lock** — clearing them
  opens nothing, the room's own puzzle does, and you may leave the moment it is done.
  Entering chamber N stops chamber N−2's encounter and despawns its stragglers, so the
  thing chasing you through a doorway keeps chasing you and the thing three rooms back
  does not.
- **`configs/Encounters`** +`area_1` … `area_8`: 3–5 waves each, obeying
  `Difficulty.Areas[n].Unlocks` as the single source of truth for which enemies exist
  yet — shamblers alone in the Outer Ward, runners from the Stables, the heavy at the
  Graveyard turn, spearmen and archers at the Smithy spike. Counts are the BASE for one
  player; the curves do the ramp.
- **The depth curve is finally read.** `Scaling.forArea(index)` + `Scaling.combine`, and
  `WaveService.Context.areaIndex`. `Difficulty.Areas` has been sitting in the config
  written and unused since 0.8.0 — party size and depth now multiply, which is the whole
  reason they are two tables.
- Chamber 9 is deliberately absent: the King is not a wave table.

**Known**: `Difficulty.Areas[n].EnemyDamageMult` is still applied nowhere — count and
health scale with depth, damage does not. It needs `EnemyService.spawn` to carry a
damage multiplier the way it already carries a health one. **Also**: the Chapter 1
mission's `chapter_one_ambush` still fires in chamber 2 on top of `area_2`, so that room
currently gets both.

## Version 0.14.0 — Area 2's winch

- **`Server/World/WinchService`**: the portcullis out of the Stables is down and the
  winch has lost its handle. Nine search points — crates, barrels, bales, sacks,
  chests — are scattered around the stables **at runtime**: the service raycasts for a
  floor, rejects anything above ward level (a ray dropped over the stables lands on the
  roof), rejects anything overlapping existing geometry, and keeps 20 studs off the
  measured road. One holds the handle and which one changes every run.
- **The gate is the progress bar.** `AreaService.setOpenFraction(index, f)` (new) lets a
  mechanic drive the grille directly. Turning the winch raises the real portcullis a
  fraction at a time and letting go lowers it — no bar on screen, and the slip-back
  hurts in a way a number could not. GAIN 0.075 per hold, SLIP 0.022/sec, 0.7s grace.
- **Solo-first**: alone and unbothered it is ~20 seconds of work; a ten-second fight
  costs about three holds. A `ProximityPrompt` is held per player, so two people on the
  same winch produce two turns where one produced one — faster, never the difference
  between possible and not.
- **Plain words** everywhere on screen: "Look around", "Keep going", "Kill them all",
  "Cut the ropes — 2 left", "Find the winch handle", "Turn the winch". The prompt on the
  barricade says Rope, not Lashing.
- **`tools/SurveyArea2`** replaces `tools/BuildStables` (deleted). It measures rather
  than computes: the real road in ten z-slices, the real bounds of the user's own
  `Horse Stable`, and everything else standing in the chamber. The stable range I built
  from `BuildChambers`' constants landed on the road; every position in `WinchService`
  came from this survey instead.

## Version 0.13.0 — The HUD gets quiet, the world gets loud

Playtest feedback, applied. The screen was shouting and the props were greyboxes.

- **Bug**: `ArrivalService` asked `GameService.getPlaceRole()` in **Init**, and the Loader
  runs Init alphabetically — so it asked before GameService had answered, got `Unknown`,
  and did nothing. No log line, and the player kept spawning inside the gatehouse. The
  check is gone: `Server/World` only syncs into the Forgotten Lands, so the file existing
  IS the place check.
- **No more waypoint beams.** `Server/World/Beacon` is deleted. A pillar of light over
  the objective turns a castle into a checklist, and the gold read as neon. The area name
  says where you are, one line at the top says what to do, and the world has to carry the
  rest.
- **`AreaHud` v2** — bottom left, bare screen: white name, 2px black outline, nothing
  else. No panel, no status, no "locked". Two labels swap so a room's name can leave while
  the next arrives, with a hairline rule sweeping under it.
- **`Client/UI/ObjectiveHud`** (new) — one small white line at the top, typed a character
  at a time, no panel behind it. Sources push and clear by name and the newest live one
  shows, so an area mechanic can take the line and the mission's line comes back when it
  finishes. `Net` +`ObjectiveHint`; objective defs gain a short `hint`.
- **`AreaService.onEnter(index, fn)`** — the invisible barrier. An area's content starts
  when a player first walks into it, once per run. No trigger part: the position poll
  already knows, and it catches players who spawn past a line, are put down by a
  checkpoint, or clip a corner at speed.
- **The barricade is built like a barricade.** Rope is now turns of cord passing right
  around the beam — eight tangent segments per turn, jittered, nine turns per lashing,
  falling three at a time as it is cut — with frayed tails and an eight-segment iron ring.
  Boards get a facing plank, six nails each and a split end. The lashing's height is
  DERIVED from its board instead of hand-written; the first version had one wrapping thin
  air a stud above the plank it was holding. The highlight is a pale warm edge, not gold.

## Version 0.12.0 — Area 1's mechanic, and somewhere to land

- **`Server/World/ArrivalService`**: the place had **no SpawnLocation at all** — deleted
  by hand at some point, most likely, since it is invisible and non-colliding. Roblox's
  fallback is to drop the character near the world origin, and this map's origin is the
  middle of the gatehouse arch, so the player spawned standing on the gate every time
  with nothing in the log to say why. The spawn is now created at boot from the pad's own
  geometry, so it cannot be deleted again, and the service sweeps the landing box and
  names anything solid standing in it.
  (The previous guess — the fallen gatehouse doors — was wrong; `FixArrival` reported
  `z 8 -> 8`, i.e. it moved nothing. The doors are better placed now regardless.)
- **`Server/World/BarricadeService`** — Area 1 per `systems/AreaPlan.md`: heavy timber
  lashed across the portcullis, **three bindings, three cuts each**, `ProximityPrompt`
  hold-to-cut. Each completed cut is banked and a turn of rope falls away, so breaking
  off to fight costs at most the 1.6s in progress — never the binding. Solo-first: three
  bindings, one pair of hands; more players is faster, never *possible*. Cut all three
  and the timber comes down and `AreaService.clear(1)` raises the gate.
  Each binding wears a `Highlight` (AlwaysOnTop) so it is findable through the timber,
  and the barricade carries a beacon counting down the bindings left.
- **`AreaService`** exposes `passageOf(index)` / `gateModel(index)` so a mechanic can
  build onto the gate instead of keeping its own copy of the castle's dimensions.

## Version 0.11.1 — Wayfinding, and two things the first playtest found

The castle's first real playtest failed on one thing, and it was not combat: the
player did not know where to walk.

- **Bug (silent, and the cause of most of it)**: `MissionRuntimeService` assigned
  `objective.def.position` — which configs write as a marker NAME — straight to
  `Part.Position`, throwing `Vector3 expected, got string` on every objective and
  leaving Chapter 1 with no waypoint at all. It now goes through `Markers.resolve`,
  the same call `ObjectiveTrackers` already used.
- **`Server/World/Beacon`**: a reusable "go here" — a 70-stud neon shaft, two ground
  rings pulsing outward, rising motes, a point light, and a nameplate that draws
  THROUGH walls (`AlwaysOnTop`), so it survives a building being in the way. All
  parts are `CanQuery = false`: a waypoint must never eat an arrow or a sword swing.
  Objectives label it by kind (`GO HERE` / `SEARCH` / `HOLD HERE` / …).
- **`AreaService`** lights a `THE WAY ON` beacon in front of a passage the moment its
  chamber is cleared, and puts it out on `lock`. Deliberately dark while locked — the
  objective owns the player's eye until it is done.
- **Bug (arrival)**: the two gatehouse doors were placed 30 and 46 studs *past* the
  gate, flat across the arrival pad, so the player spawned standing on one. Moved
  into the archway where "off their hinges in the passage" actually means it.
  `tools/BuildBattleground` carries the new numbers; **`tools/FixArrival`** applies
  the same move to an existing place without a rebuild, then sweeps the spawn box
  and names anything else standing in it.

## Version 0.11.0 — Area gates & the corner HUD

The nine decorated chambers become a **run**: the way forward is shut until the room
is done, and the player can always see which room that is.

- **World**: `Server/World/AreaService` builds a real portcullis into each of the first
  eight passages — bars, spikes, ties, guide runners, a threshold sill, and chains that
  shorten into the masonry as the gate rises. The lift is a ~3s smoothstep with a
  decaying judder, not a tween of a part sideways. The visible grille is non-colliding;
  an invisible slab inside it does the stopping, because 2.5-stud bar gaps do not stop a
  Roblox character.
- **API**: `clear(index)` / `lock(index)` / `isCleared` / `areaOf(player)` / `resetAll()`.
  The service owns the gate and the HUD and deliberately **not** the win condition —
  each area's mechanic calls `clear` when its own puzzle is done.
- **Client**: `Client/UI/AreaHud` (bottom-left panel: chamber number, English name, one
  status line; gold rule open, bordeaux shut, a single gold flourish when the gate goes
  up) driven by `Client/Controllers/AreaController`, which stands down outside the
  Forgotten Lands.
- **Contract**: `Net` +`AreaEvent`.
- **Geometry**: `AreaService` duplicates `tools/BuildBattleground`'s numbers (gap width,
  springing height, span underside, passage inset, the east/west serpentine). Changing
  one now requires changing the other.

Nothing calls `clear()` yet — the per-area mechanics land next. `DEV_OPEN_ALL` in
`AreaService`, or `require(...AreaService).clear(n)` from a **server** command bar,
walks the castle in the meantime.

## Version 0.10.0 — Death System

Death = WHAT HAPPENS WHEN YOU FALL. A foundational death/revive loop wired into the mission
run. Placeholder feedback (prints), no UI/camera polish:

- **Contract**: `Shared/Death/Enums` (Choice: Lobby/Revive/Wait; Status); `Net` +`DeathEvent`
  / `RequestDeathChoice`.
- **Domain (pure, tested)**: `DeathGroup` — wipe / reviver-available / waiting-group rules
  (`DeathGroup.spec`).
- **World**: `DeathService` owns respawn (`CharacterAutoLoads` off in the World) + death status;
  detects death via `CombatService.EntityDied` (once per life); drives PARTY-AWARE choices
  (solo: Lobby + Revive; party: also Wait), the spectate window, free teammate proximity revive,
  self-revive (gold, anti-P2W: cost / cooldown / reduced HP), and run-over.
- **Integration**: `MissionRuntimeService` registers the run's players (`DeathService.beginRun`,
  guarded against re-entrant/stale fails via a run id) and fails the mission on a run-over. There
  is NO auto-restart — players respawn idle and a manual Play Again (`RequestPlayAgain`) restarts
  the chapter. Self-revive spends gold from the persistent profile.
- **Client**: minimal `DeathController` (prints choices, keys 1/2/3).
- **Content/config**: `Economy.Revive` + `Settings.Death`; dev starter gold
  (`Settings.Dev.StarterGold`) so solo self-revive is testable.

Resolves slice tech debt: player death now has real consequences and choices. Robux revive,
diegetic UI, and real Hub teleport are follow-ups.

## Version 0.9.0 — Progression & Rewards + Persistence

Progression = WHAT THE PLAYER EARNS. A real reward pipeline over durable saves; missions and
encounters now grant currency and XP. Placeholder values, no UI:

- **Domain (pure, tested)**: `Progression` (XP -> levels from the Experience curve, +
  `Progression.spec`); `ProfileSchema` v2 adds `xp`/`level` with a v1->v2 migration
  (`ProfileSchema.spec` extended); `DataStoreStore` — a real DataStoreService-backed `Store`
  (pcall + retry).
- **Service**: `RewardService` grants currency + XP (via Progression) into the persistent
  profile — server-authoritative, with level-ups.
- **Persistence**: `SaveService` injects `DataStoreStore` when enabled + available
  (`FeatureFlags.UseDataStore`), else keeps the in-memory mock (Studio without API access) —
  same `Store` interface, no other change. Load/save/autosave/close lifecycle already existed.
- **Content**: `configs/Experience` (XP curve, MaxLevel 10), `configs/Economy` (`gold`);
  Chapter 1's mission and its `Clear` objective carry real `reward` values.
- **Integration**: `MissionRuntimeService` applies a mission's `reward` on completion AND any
  objective's `reward` on objective complete (so encounters reward too); results stream to the
  `MissionEvent` feed and print via `MissionController`.

Resolves slice tech debt: rewards are real (currency + XP into the profile) and persistence is
a real DataStore backend, not a mock. Cross-place session locking remains tracked tech debt.

## Version 0.8.0 — Encounter / Wave System

A reusable, data-driven encounter framework: the Mission System decides WHEN an encounter
starts, the Wave System decides HOW it runs. Placeholder content, no UI/VFX:

- **Data**: `configs/Encounters.luau` (spawn points + waves + groups) and `Shared/Wave`
  (Enums, Types); `configs/Difficulty` (player-count scaling) and `configs/Waves` (global
  defaults) filled; `configs/Enemies` +elite (`undead_brute`) +boss (`fallen_champion`).
- **Domain (pure, tested)**: `EncounterRun` — sequential/parallel wave progression, wave
  clearing, completion/fail (+ `EncounterRun.spec`).
- **World runtime**: `WaveService.startEncounter(id, ctx)` spawns via `EnemyService`, tracks
  deaths via `CombatService.EntityDied`, advances waves (rest between), applies difficulty
  scaling (count + health + elite substitution), and cleans up. `Shared/Scaling` reads
  `configs/Difficulty`.
- **Integration**: new `Clear` objective (`encounterId`) -> `ObjectiveTrackers.Clear` ->
  WaveService; wave/kill progress streams to the `MissionEvent` feed. `EnemyService.spawn`
  gained a health-scaling argument.
- **Chapter 1** moved from a flat 3-dummy spawn to a real 2-wave encounter
  (`chapter_one_ambush`, with an elite in wave 2).

Clean seam for level design: drop encounters into `configs/Encounters.luau` and reference them
from missions — no new code. Resolves the "objective spawns call EnemyService directly" debt.

## Version 0.7.0 — Mission & Objective System

Data-driven missions, objectives, and chapters replace the hardcoded Chapter 1 slice — the
former slice is now content, not code. Placeholder text only, no UI/VFX/polish:

- **Data**: `configs/Missions.luau` (ordered objectives + narrative + symbolic reward) and
  `configs/Chapters.luau` (ordered mission ids); shared contract in `Shared/Mission` (Enums:
  Reach/Kill/Survive/Defend/Escort/Interact; Types).
- **Domain (pure, tested)**: `Objective` and `MissionRun` (sequential activation, completion,
  failure) + specs `Objective.spec`, `MissionRun.spec`.
- **World runtime**: `MissionRuntimeService` (mission -> live run, drives a `Match`, streams a
  `MissionEvent` feed), `ObjectiveTrackers` (Reach/Kill/Survive/Interact full; Defend/Escort
  foundational with a neutral NPC), `ChapterService` (auto-plays a chapter; flag `EnableCampaign`).
- **Integration / refactor**: `MissionService` loads + validates the configs (and chapters);
  `EnemyService.spawn(enemyId, position)` generalised from the hardcoded dummy; `Net`
  `SliceNarrative` -> `MissionEvent`; client `NarrativeController` -> `MissionController`.
- **Removed** the hardcoded slice: `ChapterOneSliceService`, `ChapterOneSliceFlow` (+ spec),
  `configs/ChapterOneSlice.luau`, `NarrativeController`. Chapter 1 plays identically, from data.

Resolves slice tech debt: objectives are data (not baked into an orchestrator) and the run
uses the `Match` lifecycle. Reward stays symbolic until the Progression milestone.

## Version 0.6.0 — Chapter 1 Vertical Slice (integration)

The first playable end-to-end loop, proving the foundations connect. DEV/TEST scaffolding
and placeholder text only — no new gameplay systems, no UI/VFX/animations:

- **ChapterOneSliceService** (`Server/World`, Forgotten Lands only): an ORCHESTRATOR over
  existing public APIs (never their internals). Per-player flow: Spawn -> Story Intro ->
  Exploration -> Lore -> Objective -> Undead Encounter -> Combat -> Reward -> End.
- **Pure state machine** extracted to `ChapterOneSliceFlow` (`Server/Domain`) — ordered
  states + legal single-step transitions, validated on every advance. Spec:
  `Tests.ChapterOneSliceFlow.spec`.
- **Exploration**: visible placeholder markers + server-side distance detection.
- **Encounter**: reaching the objective spawns scripted undead via the existing
  `EnemyService` (reuses the `training_dummy` block); the always-on test dummy is now off.
- **Completion**: encounter deaths tracked through `CombatService.EntityDied` -> symbolic
  reward -> end -> marker cleanup. The intro is start-once and survives respawn.
- **Networking / config**: one server->client remote `SliceNarrative` (client
  `NarrativeController` prints beats — no UI); `configs/ChapterOneSlice.luau` (placeholders)
  + `Settings` flag `EnableChapterOneSlice`.

No existing system was modified beyond additive hooks (a `Net` remote, `Settings` flags).
Slice hardening (real reward, multiplayer, Match/Mission integration) is tracked in `Todo`.

## Version 0.5.0 — Phase 5: Enemy AI Foundation

The enemy AI architecture (foundation only — no waves, spawning system, pathfinding, bosses,
abilities, or optimisation):

- **EnemyBrain** (`Server/Domain/AI`): a pure, testable state machine — Idle → Chase → Attack
  → Return → Dead — deciding state from perceived distances only. Easy to extend.
- **EnemyAIService** (`Server/World`): drives each enemy per `Heartbeat` — perceive (nearest
  player via `CombatService`) → decide (brain) → actuate. Movement is simple **kinematic**
  (`PivotTo` toward target/spawn, no pathfinding). Attacks go **through the existing
  `CombatService.applyDamage`** — no duplicate combat logic.
- **Config-driven**: detection / attack / leash / arrival radii, move speed, attack cooldown
  and damage come from a new `AI` block in `configs/Enemies` (placeholder tuning). Nothing is
  hard-coded.
- **EnemyService**: one additive `EnemyAIService.attach(...)` call on spawn (no-op for enemies
  without an `AI` block). The dummy rig is unchanged.
- **Tests**: `EnemyBrain` spec covering every transition.

`CombatService` is untouched; enemy damage reuses the same authoritative path as the player's
melee. The training dummy now detects, chases, and attacks the player (and is still killable).

## Version 0.4.0 — Phase 4: Inventory & Equipment Foundation

The item / inventory / equipment base, wired into the combat slice (no UI, loot, crafting,
shops, or balancing):

- **Items config**: `configs/Items.luau` — the item catalog (structure/metadata). Weapon
  items link to their combat stats in `Weapons.luau` via `WeaponId`.
- **Domain**: `Inventory` (item instances, uids, capacity) and `Equipment` (per-slot equipped
  instances) — pure classes in `Server/Domain/Inventory`.
- **Services** (`Server/Services`, shared): `InventoryService` (fleshed out from its skeleton
  — add/remove/get, item-id validation) and new `EquipmentService` (equip/unequip, plus
  `getEquippedWeaponId` for the combat layer). Per-player in-memory state; profile
  serialization is a deferred follow-up.
- **Shared contract**: `Shared/Inventory` `Enums` (ItemCategory, EquipmentSlot) and `Types`.
- **Combat connection**: `MeleeCombatService` now reads the attacker's **equipped** MainHand
  weapon (no hard-coded `starter_sword`); `PlayerCombatService` grants + equips a starter
  weapon on entering the World (dev flag). Weapon stats still come from `configs/Weapons`.
- **Tests**: `Inventory` and `Equipment` domain specs.

`CombatService` and the authoritative combat flow (validation, hit detection, `applyDamage`)
are unchanged — only the melee weapon *source* moved to equipment.

## Version 0.3.1 — Phase 3: Combat Vertical Slice

Wires the combat foundation to real gameplay end-to-end (player swing → server validation →
enemy damage → death). No inventory, AI, waves, VFX, animations, or balanced values:

- **Player → CombatEntity**: `PlayerCombatService` (World) registers each player's character
  as a CombatEntity on spawn; `HumanoidAdapter` mirrors the authoritative `Health` onto the
  character's `Humanoid` (Health stays source of truth).
- **Enemy → CombatEntity**: `EnemyService` (World, generic for undead/animals/bosses/NPCs)
  spawns and registers enemies; ships a TEST training dummy behind `EnableCombatTestDummies`.
- **Server-authoritative melee**: `MeleeCombatService` validates the swing (attacker alive,
  per-player cooldown), performs server-side range + arc hit detection, and applies damage
  via `CombatService`. The client sends only intent + aim — never targets or damage.
- **First remotes**: `Shared/Net` declares `RequestMeleeAttack` (client→server, validated)
  and `CombatEvent` (server→client feedback); `CombatController` (client) sends the intent.
- **Additive only**: `CombatService` gained one read accessor (`getAllEntities`); `Net` now
  waits for the Remotes folder on the client so lookups are replication-safe.
- **TEST placeholders**: `starter_sword` (Weapons), `training_dummy` (Enemies), and the
  `Combat` block/flags (Settings) — not balanced values.

`ZombieService` untouched (stays the future undead-content layer over the generic `EnemyService`).

## Version 0.3.0 — Phase 3: Combat Foundation

The server-authoritative combat core for the Forgotten Lands (no weapons, enemies, or
balancing values — foundation only):

- **CombatService** (`Server/World`, Forgotten Lands only): the single authoritative damage
  entry point. Owns an entity registry (id ↔ entity, model ↔ entity for hit lookup),
  validates every hit (alive / i-frames / faction), resolves through the pipeline, applies it,
  and emits `DamageDealt` / `EntityDied` signals.
- **Damage system**: `DamagePipeline` — a pure, ordered modifier chain (empty by default) so
  armor, resistances, crits, and abilities extend it later without touching the core.
- **Entity / target handling**: `CombatEntity` — a generic combatant (players, undead,
  animals, bosses, NPCs, traps all share it) with faction, stats, and i-frames; instance→entity
  resolution walks a hit part up to its registered model.
- **Health system**: `Health` — server-authoritative current/max with clamping, latched death,
  and `Changed` / `Died` signals; decoupled from Humanoids/replication.
- **Shared contract**: `Combat.Enums` (DamageType, Faction, CombatState) and `Combat.Types`;
  plus a minimal `Core/Signal` primitive.
- **Config structure** (schemas only, no values): new `Combat.luau`; enriched `Weapons.luau`
  and `Enemies.luau` schemas (generic — enemy *archetype* is data, not a faction).
- **Tests**: `Health`, `CombatEntity`, `DamagePipeline` specs via the existing runner.

No new remotes this phase — the client-facing bridge is added with the HUD/VFX feature. No
Phase 2 systems changed.

## Version 0.2.0 — Phase 2: Core Systems

The server/client backend framework is implemented (no gameplay content yet — see the
reserved skeletons at the end):

- **Boot framework**: a shared, two-phase (`Init` → `Start`) `Loader` that boots modules
  deterministically and isolates failures; a scoped `Logger`.
- **Server core**: a place-aware server `Bootstrap` that boots the shared Services plus the
  place-specific `Hub`/`World` folder, and a per-player client `Bootstrap`.
- **Player & persistence ("Save Architecture")**: `PlayerService` (join/leave lifecycle +
  runtime `PlayerSession`), `DataService` (in-memory profile cache), `SaveService` (autosave +
  save-on-close over a pluggable `Store` — an `InMemoryStore` mock, so **no real DataStore is
  touched yet**), and a versioned `ProfileSchema`.
- **Run frameworks**: `PartyService`/`Party`, `MatchService`/`Match` (validated lifecycle
  state machine), `MissionService`/`Mission` (empty registry by design), and `TeleportService`
  (safely no-ops while the places are unpublished). `GameService` detects Hub vs. Forgotten
  Lands at runtime.
- **Shared contracts**: `Net` remote registry (zero remotes declared by design), the typed
  `Config` accessor, `Constants`, and `Types`.
- **Reserved skeletons for later phases**: `InventoryService`, `QuestService`, `ZombieService`,
  and the `Input` / `Camera` / `UI` / `Audio` client controllers.

Both places build cleanly (`rojo build default.project.json` and `world.project.json`).

## Version 0.1.0 — Phase 1: Design & Structure

- Authored the Game Design Document and the Architecture document.
- Applied the dual-place Rojo structure: `default.project.json` (Kingdom Hub) and
  `world.project.json` (Forgotten Lands), sharing `scripts/Shared`, `scripts/Modules`, and
  `configs`.
- Added the `configs/` data-driven balancing scaffold (schema skeletons documented in their
  headers; no balance values yet).

## Version 0.0.1

Project initialized.

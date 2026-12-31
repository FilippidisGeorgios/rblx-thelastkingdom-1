# The Pest House (area 1)

The first place every player sees: one long low house from wall to wall, where the sick were shut in. A torch in your left hand, and the last nurse. **She fears fire. Do not let yours go out.**
When the bells rang she went from bed to bed, put out the candles so that the sick could sleep, and tucked them in ([Story.md](../Story.md) §3). She still does.
Decided in [designs/pest-house.md](../plans/designs/pest-house.md); how a place with a hunter is made in general: [Hunters.md](Hunters.md).

## 1. What happens

1. **The yard.** A torch burns in a ring beside the door of the house, and beside the torch, on the boards of the wall, stands in chalk what a boy of eight wrote for his father: the rule, three strokes, a lamb (`Chalk` in the config, `Shared/World/ChalkHand`). E: *Take the torch*. The door opens for whoever carries one, and falls shut behind them.
2. **The washing room.** A fire on the hearth, basins, aprons on hooks, a tub of new torches, the page on a stand. The torch does not burn down yet.
3. **The corridor**, 122 long, thirty candles. The farthest pair goes out; then the next, one every half second, towards you, each with a small breath. Between the last pair that burns and the dark she stands, veiled, tall as the door. The dark stops at the edge of your torch. **Your flame leans away from her.** You take a step: *she takes one back.* She goes backwards before you to the end, round the corner, and your flame stands up straight. From now on the torch burns down, and she may take you.
4. **The great ward.** Beds behind curtains, somebody in some of them. Far in the north an iron basket: the first fever fire. It gives light over half the ward and a whole new flame, and those who lie awake there draw their blankets over their heads.
5. **The linen room.** A maze of hanging sheets. They swing when you brush by. Once, in the light of your own torch, something tall goes beside you on the cloth; it stops when you stop, and then it goes on alone.
6. **The still room.** Shelves like walls; the third fire stands at the far wall, under a boarded window. You light it. A breath later the window bursts in: wind, every flame out, that one too, and the shut door beside it flies open. *"One candle still burns."* **Run.**
7. **The cold room.** 130 studs between covered biers, through patches of moon, to one candle as small as a star. She is behind you. The torch lit there throws her back; the last basket goes up beside it, and she is gone for good.
8. **Quiet.** Candles burn again all over the house, four lamps over the last door. In the corner a child's cot; on its board in chalk NELL, in it, tucked in, a lamb of rag with one singed ear; beside it a framed picture (`song`), and over its foot, before the eyes of whoever lies there, a small nailed-up window: under it his father stood in the snow. Touch the lamb: "Papa..." The last door opens to the gate and the camp.

**The sleepers** (seven of the common dead) lie in beds, under sheets, behind the shelves, on biers. One gets up beside somebody who stands in the dark. In a ring of light he stops, brings both arms before his face and stands so.

**Who dies** wakes alone for nothing, at once, by the last fire that burns, or in the yard, with a burning torch ([DeathSystem.md](DeathSystem.md) §7.1). What is lit stays lit. After the wind, when nobody is left standing, the ember of the third fire takes again by itself, and there they wake: before the open door, and this time with a flame.

## 2. The files

| File | What it holds |
|---|---|
| `configs/PestHouse.luau` | every number, word and measure: rooms, doors, what stands where, torch, fires, candles, the Nurse, the wind, the cloth. The builder, the server and the screens all read it |
| `configs/Trials.luau` `[1]` | the row. Without it the old barricade works as before |
| `Shared/World/PestPlan` | where one can stand and the ways through the house: round furniture, round rings of light (pure) |
| `Shared/World/TorchFlame` | the clock of a torch: how much is left, how bright, how it dips, who may take fire from what. One answer for server and screens (pure) |
| `World/TorchService` | the torch in the left hand: gives it, burns it down, lights it again |
| `Domain/NurseBrain` | what she decides (pure) |
| `Trial/Nurse`, `Trial/PestHouse` | her body in the world; what is done in the house |
| `Shared/Anim/NurseMotion`, `Controllers/NurseController` | how she moves: no steps, she leans into her way, gown and veils come after |
| `Shared/Anim/FlameBend`, `Controllers/FlameController` | every flame: which way it leans, how small it is, how it gutters |
| `Shared/Anim/SheetSwing`, `Controllers/LinenController` | sheets, curtains, blankets, the wind, and the shadow that is not yours |
| `Domain/DeathGroup` | who is alone, and what waking costs |
| `tools/BuildPestHouse.luau`, `tools/BuildNurse.luau` | build the house and her body in Studio (Edit). `BuildPestHouse("undo")` puts all the old things back |

Shared files that learnt something: `ZombieAnims`/`ZombieAnimController` (`Guard = "face"`: both arms before the face), `LightZoneController` (a zone may change its `Profile` while it stands), `PromptController` (`Needs`: an E only for whoever can use it), `LanternShadeController` (your own hand beside the flame is not white), `GlintController` (a friend's torch is a point from 90 studs), `CaughtController`, `LanternController`, `ShieldService` (the shield hangs on the back while the torch is held).

## 3. The numbers that make it fair

- **A torch holds 25 s** (Hard 20). It burns 1 a second, 3 while you run ("the wind eats it"). It stands still until she has stepped back in the corridor, and always in the yard and the washing room. Its light is 18 wide and shrinks from a third on to 9.
- **Rings.** She is never inside one: 9 round a torch, 22 round a fire. A burning candle holds nobody off, but lights a torch: 54 of them, there is always one near. One within 10 of her goes out.
- **A torch dips before it dies**: once in 1.4 s of real time, also for whoever runs; the last dip is the end. Never more than two hard changes of light in a second ([Fear.md](Fear.md) 7).
- **In the dark** she comes after 4 s, at 9, growing to 17. A player runs 24 and walks 16. She takes nobody before the first step in the corridor, nobody in a ring, and never through a wall.
- **She keeps her distance** while you have light: she stands at the edge for a few seconds and goes away again. She is never seen to appear: where she sinks and where she rises nobody looks.
- **After the wind** she starts some 36 studs behind and keeps the pace of the way that is left: whoever goes gets there, whoever stands is taken after ten seconds.
- **Any flame lit over her** burns her: gone for 10 s. After a catch 12 s.
- **Friends.** Every ring holds for everybody. A friend's torch gives fire (E on the friend), but only as much as it has itself.
- **Nothing waits** for a second pair of hands, and nobody is shut out: the front door opens again for whoever stands before it with a torch.

## 4. What the server says and the screens draw

A state is an attribute, a moment is an event. Nothing goes over the wire for a flame that leans or a sheet that swings.

- Every flame (tag `TLK_Flame`): `Lit`. Which one leans where, each screen works out from where she is.
- The house: `Wind`, the moment the window came in. A sleeper that lies awake: `Drawn`, the moment the blanket goes over him.
- `HeldTorch` in the character: `TorchLit`, `TorchLeft`, `TorchFull`, told twice a second; the seconds between are reckoned on the screen.
- The Nurse: `Hunts` (55, or 0: she is not there), `Takes` (whom she has: the player's id). Her place comes ten times a second.
- A sleeper: `Guard = "face"` in the light. A prompt: `Needs` = `torch`, `flame`, `fire`, `any` or `friend`.
- The zone of the last room gets another `Profile` when the last door opens: one sees far again.

**The compass is never explained.** Every flame within 60 studs of her leans away from her, 55 degrees when she is near, and trembles under 20. Held torches, candles, fires, the hearth and your friends' torches all say the same at the same moment. No note and no word speaks of it.

**No false hands.** The torch is held by the avatar's own hand, low at the left edge of the picture; the stick runs out of the picture where the arm would begin.

## 5. How it is tried without Studio

| Command | What it asks | How long |
|---|---|---|
| `node tools/luau/checks/pesthouse_house.js --say` | builds the house: parts, lights, triangles, does everything touch what holds it (by true shapes), do no two faces flicker, can one get everywhere, does "undo" give all back | 15 s |
| `node tools/luau/checks/pesthouse_play.js [scene ...]` | the real server: `corridor fires gust runner bed last two marks wakes` | 90 s |
| `node tools/luau/checks/pesthouse_play.js whole careful 3` | from door to door by somebody who knows nothing of it, three seeds: time, deaths, flame left at each fire. Also `runner careless lost stander careful,friend` | 30 to 60 s each |
| the same with `danger=100` at the end | the hardest run there is: she a tenth quicker, a flame 20 s (Hard with new players is 26) | |
| `node tools/luau/checks/pesthouse_screen.js` | the whole real client: `compass clock prompts nurse linen shadow blankets dark arms` | 20 s |
| `node tools/luau/checks/pesthouse_screen.js tapes` | what the server really did, given to the real client: `corridor ward gust caught sleeper last` | 15 s |
| `node tools/luau/checks/pesthouse_film.js corridor out.png` | the same as pictures from the player's eyes (`FRESH=1` after a change of the server or the house, `LIFT=1.6` to see into the dark) | 10 to 60 s |

Specs: `PestHouse`, `Nurse`, `NurseMotion`, `Torch`, `DeathGroup`, `BareHands`, `Dead`.

In a running Studio (`tools/play`, docs/Pipelines.md §9): `_G.area(1)`; `_G.dev(1,"house","state")`; `"light","ward"|"linen"|"still"|"last"` (a fire burns; `still` brings the wind); `"candle","c08a",false`; `"risen"`. `god` on = nobody is there for her. `_G.prompts()`: which E can nobody ever see.

Measured (31 December 2026), from the arrival to the open door; the deaths in brackets, one number for each seed:

| Who | An ordinary run | The hardest there is (`danger=100`) |
|---|---|---|
| reads and walks | 5:02, 4:53, 5:05 (0, 0, 0) | 5:10, 5:28 (0, 0) |
| runs | 3:52, 3:52, 3:58 (0, 0, 1) | 3:28 (0) |
| never reads | 5:22, 5:19, 4:45 (1, 0, 1) | 3:37, 4:54 (1, 3) |
| has lost his way | 7:12, 6:06, 10:42 (1, 1, 2) | 5:50, 5:09 (2, 1) |
| stands about | 9:33 (0) | 7:43 (0), with new players |
| two friends | 4:48 (0 and 0) | 5:28 (0 and 1), with new players |

Whoever reads and walks has 16 to 18 s of flame left at the first fire, 12 to 18 at the second, 13 to 21 at the third (in the hardest run 13 to 15, 8 to 15, 9 to 16), and is about 11 s in the dark after the wind. They see her 10 to 27 times: fewer than five, or 40 s in the dark at a stretch without her, the check calls a fault of the place, as it does a death too many.

## 6. What was decided on the way

- **She must be seen at the edge of the light, never in it.** First she stood 11 to 20 off; now the corridor's dark stops at the torch's ring and she stands 20 off, 3.4 behind the edge, one step nearer if you stand seven seconds, never nearer than 12.5.
- **She comes nearer unseen.** 34 studs away in black nobody knew she was there. Whoever has been in the dark and is farther than 46 of way from her finds her 24 to 54 off a breath later, never before their eyes.
- **She thinks in ways, not in straight lines.** Near over a wall may be 200 studs to go. Of her dark places she takes one from which it is no long walk to you (`Walk`, 90); what is farther she does not walk when nobody looks: she is there a breath later, and stands there for a few seconds.
- **The fires you light cut the house in two.** Each of them stands in a way through it, and she goes through no light. So every burning fire makes another side (`PestPlan.sides`); when nobody is left on hers, she goes unseen and comes up on yours. A friend's torch is no such light: whoever stands behind it is safe as long as it is there.
- **The third fire counts** though the wind takes its flame: to be told "3 of 4" and then "2 of 4" was a punishment for doing it right.
- **After the wind one wakes by the third fire**, not by the second. Before, whoever did not know the way had a whole dark room more to cross after every fall: in a Hard run a simulated player who had lost his way died there seven times. Now one to three times, and nobody walks the same room again and again.
- **A touch is a touch.** She took only the one she had come for: who ran into her in the second his flame was out went through her. Now whoever comes to her without fire is hers, whatever she was doing.
- **The door to the cold room is shut** until the wind throws it open: before, one walked past the third fire and found the candle first.
- **The moon.** Black from wall to wall the cold room was not frightening, only nothing: one did not see that one was running. It has a blue haze of its own (`PestMoon`), before which posts and biers stand black. The corridor has its own air too (`PestCorridor`), or one would not see its end.
- **The castle's wall torches** have no shadows and shone into the house through its walls. Five are drawn in by the builder (`RangeWas` keeps what they were).
- **The shadow on the sheet** is made of her own cloth, flat and black. Who has seen her in the corridor knows whose it is. Once for each player, on their own screen only.
- **Waking.** Alone: by the last fire that burns, or in the yard. With friends as everywhere.

### What was learnt

- **"No deaths" was too good to be true.** One player who had lost his way walked eleven minutes in the dark and nobody came. She stood behind the first fire, wanted to come every tenth of a second, found no way, and gave up; in the ordinary runs a quarter of her dark places lay on that wrong side too. A second trap: a gap between two sheets in which no knot of her net lies, and she never got out of it. A check that only counts deaths calls an absent hunter a fair one: count how often she was seen, too.
- **The first area begins before the run does.** What the run says when it begins (how hard it is, where one wakes) comes later than the first errand of area 1, and the friends come in later still. Whoever asks once at the start gets the old answer: her pace and the number of sleepers are asked when they are needed, and where one wakes is said again (`DeathService.onRunBegin`).
- **Who tests a screen must tell it everything.** At first the pictures of the catch showed only her apron: nobody had passed `CaughtEvent` on to the offline screen, so the camera of the catch had never run. A check that leaves out one message shows something no player will ever see.
- **A server offline has no walls** for a ray unless they are given to it (`tools/luau/boxes.js`): an E "through the wall" was a wall that was not there.
- **The corridor is longer than what streaming promises** (64 studs; it is 122): on a small phone its far end, or the zone that makes it dark, might have come in bits. Every piece of the house (shell, doors,
  candles, fires, each room) is an Atomic model now: there whole, or not there. `OptimiseCastle` does that only for the direct children of an area.
- **Chalk wants something dark under it.** On the pale plaster beside the door the rule was all there and nobody would have seen it by the light of a torch. That bay of the wall is boarded now, and it can be read from the yard.
- **A box is not a shape.** The check said that everything stood on something, and it laid a box round every thing to say so. The cloth of a cot sags half a stud between its rails: thirty pillows, all the
  blankets and whoever lay under them hung over it, the first page of the game over its stand, a kettle on no hook. `tools/luau/hangs.js` asks the surfaces themselves.
- **Two faces in one plane flicker**, in Roblox and nowhere offline: a grainy strip in one picture of the outer wall gave it away, and then there were 270, the worst in the corridor, where the
  shut doors stood in the same plane as the boards of the wall. `tools/luau/planes.js` asks for it now. (Do not let `SeamAudit.mend` loose on this house: it shuts every slit under half a stud,
  and those between boards, flags and the leaves of the doors are meant.)
- **Cloth and joints in the same moment.** Joints and the welds of cloth must be written together, before the physics of a picture, or a veil hangs one picture behind its head.
- **A dip by the flame's own seconds** was three flashes in half a second for whoever ran. What flickers goes by the real clock.
- **A hidden face looks at nobody**: the look of the dead turns the head after the pose, and pushed it out from behind the arms.

## 7. What only a running Studio can show

Not one of these has been seen in Roblox yet (31 December 2026). In this order:

1. Edit mode: `BuildPestHouse`, then `BuildNurse` (it needs `dead_starved` and `living_woman` on the shelf), then `OptimiseCastle` as after every builder. Each says in one line what it did.
2. The yard, from (0, 5, -70) looking north: does the house shut the yard, is the torch the first thing one sees.
3. Play, `configs/Testing.GetUp = false` (else a tester gets up where they fell and never sees the waking). The corridor from (-26, 5, -103) looking west: how bright are thirty candles with five lights; is she there before one is told.
4. The own torch: is it low enough, does the hand hold it, does the flame lean plainly. And `_G.prompts()`, once in the house: the offline tool does not know the inside of a mesh.
5. A lit room: `Fire` 34 wide, 2.6 strong; not white.
6. The wind, and the cold room behind it: does one see posts and biers, and the candle.
7. The catch: her face from 3.8 to 1.8 studs.
8. Two players: a friend's torch as a point of light, fire given with E.
9. A phone: 2137 parts (179 of them the chalk and its boards), 575,000 triangles (the ward has most: 214,000; what stood in area 1 before had 619,000) and 11 lights (the hearth, the torch by the door, four fires, five shared ones in the corridor); in no room more than one of them with shadows, in the corridor none. If it is too much: the hanging cloth is one model of 3010 triangles, sixty-nine times (`CLOAK` in the builder);
   a sheet made for it, of some 400, would take away a third of the whole.

Sounds that are wanting and have a stand-in: her humming, a small bell, wind, a window that breaks, wet linen, a child's "Papa".

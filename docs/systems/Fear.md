# Fear: what frightens in the Catacombs and in the King's Wood

The developer, 28 December 2026: "ten times more frightening, the Catacombs and the wood", "jump scares, things that spring at your
screen, sounds, from where you do not expect it", "those faces on the walls were more frightening: put them on the walls again",
"hard for the nerves, not through numbers". And on 30 December: **never again realistic blood**.

So: few of the dead, one hunter who is really there (docs/systems/Catacombs.md, Forest.md), and beside him some forty small and
great things that are NOT there, each a few seconds long, most of them once in a visit.

## What holds for all of them

1. **Nothing here hurts, blocks, takes a key or turns the view.** It is on one player's own screen; the server knows only how often
   each has come. Nobody else sees it; a friend who asks "did you hear that?" did not.
2. **The real one always wins.** Near the hunter, in the hunt after the third lever, in a fight, with a hand at a lever, over a page,
   in a panel, fallen: nothing false happens, and what is running ends at once and is put away.
3. **Never his signs.** No heart, no slow heavy step, no roar, no pair of small pale points in the distance, no bell. Whoever hears
   those is right to run.
4. **Nine tenths is small.** A scrape, a step, a breath. A great one comes twice or three times in ten minutes, and never where one
   has just been. Before it the place goes silent for some seconds; and that happens without anything coming too.
5. **The second time is another.** `w.seen` tells how often this player has had this one (kept in the profile): every fright has at
   least one other ending.
6. **No blood, no wounds, no noose, nobody hanging, no child's body.** The child is only heard. Near the eyes only `dead_guard` (a
   clean skull) and `dead_buried`.
7. **For eyes and ears:** never more than two hard changes of the light in a second, never dark for longer than 1.2 s, no sound
   louder than 0.6 (its row's volume times the clip's own peak), and with "less motion" (`w.calm`) the picture is not thrown and the
   light changes softly.
8. **Unseen is unmade.** A body is put down only where nobody looks (or in the dark), and goes away in the same way.

## Where it is

| What | Where |
|---|---|
| The numbers, the kinds, the places for faces, the sounds | `configs/Frights` |
| When something is to come (the clock of dread, the hush before it) | `scripts/Shared/Fear/Director` |
| What happens when, inside one fright | `Fear/Reel` |
| What a fright is given (`w`), and what many need | `Fear/Fright` |
| One fright, one module | `Fear/Frights/<Name>` |
| Bodies that only this player sees, a hand out of the ground, lights, crumbs, copies of things | `Fear/Shades` |
| The face that lies in a wall; the one at the end of a passage | `Fear/WallFace`, `Fear/FarFace` |
| The light that fails, with its limits | `Fear/Dark` |
| The sounds, at a place, on a thing or at one ear | `Fear/Voice` |
| What lies round the eyes: free ahead, the walls, an opening | `Fear/Sense` |
| All of it running: facts, reasons, one at a time, threads beside | `Client/Controllers/FrightController` |
| How often each has come | `Server/World/FrightService`, `Server/Domain/FrightMemory`, profile field `frights` (v10) |
| The tests | `Tests/Fear.spec`, `Tests/Frights*.spec` with the made-up place `Tests/FrightStage` |
| A walk of some minutes with the game's own client | `node tools/luau/checks/frights.js 5 1` |

**To see one in Studio:** in play, on the client, `game.Players.LocalPlayer:SetAttribute("PlayFright", "dark")` in the place it belongs
to; `SetAttribute("FrightLog", true)` prints what comes, what is in the way, what found no room.

## How one is written

A module answers `begin(w, spot)`: a `Reel`, or nil when there is no room for it here (then nothing has been touched). One that belongs
to a place answers `spot(w)` too: "has my place just come before them?", asked five times a second, so it must be cheap; its field
`key` names the place. `w` (type `Fright.World`) is the only way out to the game.

```lua
function X.begin(w: Fright.World): Reel.Reel?
	local a = w.around                          -- what lies round their eyes
	if a.ahead < 8 then return nil end          -- no room: nothing has been touched yet
	local s = w.shades.body("dead_guard")
	if not s then return nil end
	local r = Reel.new()
	r:always(function() w.shades.away(s) end)   -- FIRST what puts it back: it runs however this ends
	r:at(0, function() ... end)                 -- once
	r:during(0.2, 1, function(k) ... end)       -- at every picture; k 0..1
	r:when(1, 6, looksAtIt, function() r:cut() ... end, function() ... end)
	r:ends(8)
	return r
end
```

- Every number of a time or a distance that somebody may want to turn stands at the top of the module or in its row (`With`).
- `r:always` BEFORE anything is put into the world. After `r:cut()` write at least one cue, or the reel is over.
- Bodies: `put` (where nobody looks), `go` along points, `face` (before the eyes, called at every picture: they walk), `cry`, `act`,
  `away`. Fields: `looks` (its head follows the player, as far as a neck goes), `stare` 0..1 and `tilt` (its face straight to their
  eyes, laid to one side: these bodies stoop, and without it one sees the top of a head), `bow`, `lean`, `hands`, `open`, `real`,
  `onStep`.
- A head that leaps at them: two or three pictures at 2 to 3 studs (so that it is known for what it is), then at 1 stud within a tenth of
  a second, and it shakes there for a sixth; a light under its jaw (`w.shades.glow`), 0.95 below the eyes and half a stud before it.
- Things of the place: `w.find("Halls.Shroud_Linen")` (a path in the area's own folder). They are never changed for good:
  `w.shades.copy(thing)` for one that moves; or change it on this screen and put it back in `always`. What a fright makes itself
  (parts, plates) it puts into `w.shades.folder()` and destroys in `always`. What the place has not: `w.thing("StagSkull")`, `"Rope"`,
  `"Scarecrow"`, `"Lantern"` (configs/Frights.Shelf): copy it.
- Points of light far off: a small unseen anchored part with the attribute `Glint` ("lantern" with a PointLight in it, "beast" amber
  eyes, two parts to a pair), and THEN the tag `TLK_Glint`; `GlintShut` = true shuts an eye. It needs up to 0.2 s to appear.
- The screen: `w.sheet()` is the page or the map they hold (a layer over it: a Frame that clips, ZIndex 8), `w.lids(0..1)` their eyelids.
- In the wood a fire's mark (`Marks.Fire_orchard`, `_camp`, `_hollow`) carries `Catches` for the five seconds in which it grows, then
  `Burns`. A lever, a chest or a gate that was used carries `At` or `Turned` on its mark.
- `w.others()`: where friends stand. `w.hunter()`, `w.hunting()`: the real one, his place and his model.
- `Fright.sees`, `Fright.unseen`, `Fright.stand`, `Fright.side`, `Fright.turned`, `Fright.strike` (the blow all great ones share).
- A thread (`Thread = true`) runs for minutes beside the others and asks for its loud moment: `w.loud("leap", reel)`.
- One that the server tells (`Told = true`): something real goes with it (he stands behind whoever reads the board; he is after them on the last road). The server sends
  `FrightEvent {name = "fright", kind = "board"}` to the player; it takes the place of whatever runs, unless something of its row is in the way, and `begin(w, message)` is given the message.
  No dice, no place. `FrightEvent {name = "hush", seconds = 2}` is only a silence.
- `w.word("Run.", 1.3)`: one large word on the screen. There is one in the whole game.

**Look at it** before it is called done: `tools/luau/theatre.js` films it from the player's eyes in the real place, with the real
bodies (tools/luau/README.md). LightsOut looked well in every number and showed the top of a head.

**Its test** (`Tests/Frights<Letter>.spec`): `Stage.rules(name, make, each?, most?, leaves?)` asks all of the rules above of it, with
and without less motion, ending by itself and broken off at twelve moments; and then what THIS one is for: that the head is where it
should be, that it does not come while they look.

## When

`Director`: forty seconds of peace when the place is entered. Then dread fills, in 110 seconds among friends, in 73 alone, quicker for
one who stands or creeps, and a quarter quicker after the second lever. Small ones come almost from the start, middling ones from three
tenths, great ones from seven tenths on, if the dice will: before a great one a hush of 2.5 to 6.5 seconds. One hush in five ends in
nothing, and one in three lets it come only when the sounds are back. What has come spends the dread and is followed by peace. After the
real hunter was near (34 studs), after a fight or a fall there is peace for 10 to 45 seconds, and half of the dread is gone.

What belongs to a place comes when the place does (`Chance`), or is dealt when the Catacombs are entered (`Card`) and then comes for
certain when its place does. Of two that share a place only one is dealt (`Deal`).

# tools/luau: the game's code without Roblox

Runs the Luau of this repository in Node 24, offline: no Studio, no packages, nothing to download. The code is turned
into JavaScript, the tree of a place is built from its Rojo project file, and a stand-in plays the engine: instances,
signals, services, vectors and frames, and a clock that moves only when it is told to.

    node tools/luau/specs.js                        all specs of scripts/Tests, in both places (about 2 seconds each)
    node tools/luau/specs.js world Sword --quiet    one place, specs with this in their name, only what fails
    node tools/luau/run.js world my.luau a b        one file inside a place (--client --boot --boxes --seconds=5)
    node tools/luau/selftest.js                     checks the tool itself: run it after any change in this folder
    node tools/luau/checks/tombs.js --say           builds the Catacombs offline and measures them (15 seconds)
    node tools/luau/checks/huntsman.js              the Huntsman on the server: does he move only while nobody looks (10 seconds)
    node tools/luau/checks/huntsman_screen.js       the same on a player's own screen; `film <folder>`: a strip of each of his stills
    node tools/luau/checks/yards.js                 the Drowned Yards: every leap, plank and mark at both heights of the lake (10 seconds)
    node tools/luau/checks/yards_play.js run slow   its trial played with the real hunter, scene by scene (all of them: 30 seconds)
    node tools/luau/checks/yards_climb.js 12        does everybody get out of the water, wherever they fall in (50 seconds; also: 7)
    node tools/luau/checks/yards_screen.js          the whole of a player's screen in the yards, told what the server would say (5 seconds)
    node tools/luau/checks/journey.js               the train that remembers: a run that begins at a camp, one that is ridden again (10 seconds)
    node tools/luau/checks/drowned_look.js          the Drowned One's movements as strips, from its side, from above, from your eyes
    node tools/luau/checks/pit.js                   the Great Pit as it is built: its road, the ride, where his light never falls, what can be climbed (60 seconds)
    node tools/luau/checks/pit_play.js alone ride   its trial played by somebody who pushes, hides and breaks out, scene by scene (all of them: 3 minutes)
    node tools/luau/checks/pit_screen.js            the whole of a player's screen in the pit, told what the server would say (45 seconds)
    node tools/luau/checks/overseer_look.js         the giant's movements as strips, with the numbers of his hands and feet

From a script of your own:

    const { open } = require('./tools/luau/place.js');   // its options and methods are told there
    const place = open('world', { side: 'server', boxes: true });
    place.boot();                                        // the game's own scripts start
    const player = place.addPlayer({ name: 'Edda' });
    const Enemies = place.require('ServerScriptService.Server.World.EnemyService');
    const [id] = place.call(place.get(Enemies, 'spawn'), 'undead_shambler', place.make('Vector3', 0, 3, -60));
    place.run(5);                                        // five seconds of game time
    console.log(id, place.get(player, 'Character', 'Humanoid', 'Health'), place.output);

## The saved place, its earth and a camera

- `saved.js` brings things of a saved place (`backups/`) into the offline one: `saved('ForgottenLands').into(place, 'ServerStorage.Assets.TombKit')`.
- `earth.js` is its terrain: `earth('ForgottenLands', { x: [..], y: [..], z: [..] }).under(place)`; tools read, write and fill it, rays meet it.
- `shapes.js` gives the real triangles of our own meshes (rays can meet them: `kit.solid`), `look.js` takes a photograph of all that,
  on the processor.
- `checks/` holds one check to a builder tool: it runs the tool offline and measures what came out. `checks/frights.js 5 1` lets
  somebody walk five minutes through the Catacombs with the game's own client running, and tells which frights came, and when.

## The theatre: a film strip of a fright

    node tools/luau/theatre.js dark strip.png at=28,-796 look=180 from=1.4 to=1.9 every=0.05
    node tools/luau/theatre.js shoulder strip.png at=-36,-764 look=0 to=3 do="hold Lever_lever_ossuary @0.2; let @1.7"

The real place, built by its tools, the game's own client in it, the game's own bodies (`bodies.js`: skinned, bent by the same joints)
seen from the player's eyes with the game's own light and dark; beside the strip it prints what was said and when. Five to ten
seconds. `bright=1` shows where things are. Three play at a time on this computer; a fourth one waits. As a module
(`theatre({ area }).film({...})`) it films several scenes with one start. The meshes of the bodies lie outside the repository
(`%TEMP%/film`: bodies.json and mesh/*.npz, made by tools/film; another folder: the environment variable TLK_BODIES).

Property values are set from node with `place.set(thing, 'CFrame', place.make('CFrame', x, y, z))`.

## What it does not do

- **No physics.** Nobody walks or falls by himself, and a part that is moved does not take along what is joined to it
  (`place.solveJoints(part)` does that when asked). A ray meets nothing, unless the place is opened with `boxes: true`
  (every part is its box, meshes too), an earth lies under it, or a script puts its own function into `place.hooks`.
- **No picture and no sound.** Nothing is drawn or laid out in rows, the size of a text is an estimate, and every sound
  and animation lasts one second.
- **Only what Rojo knows.** What lives in the Studio file alone (`Workspace.Gameplay`, `ServerStorage.Assets`, the
  lobby) is not there unless `saved.js` brings it, so services that look for it warn or wait.
- **One side at a time.** A server and a client are two places that do not hear each other: what goes over a remote is
  noted in `place.sent`, and `place.fire(signal, ...)` plays the other side.
- **No web.** Data stores live in memory; shops, groups and `LoadAsset` give an error.
- **Not every method.** One that nobody wrote gives nil and is named at the end of a run (`--strict` makes it an error).

A spec that passes here must still pass in Studio once: the quirks of the engine are not here.

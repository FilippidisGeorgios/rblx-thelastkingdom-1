# How an area with a hunter is made
For whoever designs or writes the next one. Everything here was copied from the code and from the saved place on 2026-12-30; where this page and the code disagree
the code is right, and this page is to be mended. The two areas of this kind are the examples: the **Catacombs** (area 4, the Doctor, [Catacombs.md](Catacombs.md))
and the **King's Wood** (area 6, the Huntsman, [Forest.md](Forest.md)).

Folders in short: `World/` = `scripts/Server/World/`, `Trial/` = `scripts/Server/World/Trial/`, `Domain/` = `scripts/Server/Domain/`, `Services/` =
`scripts/Server/Services/`, `Shared/` = `scripts/Shared/`, `Controllers/` and `UI/` = those of `scripts/Client/`. Lengths are studs, speeds studs a second. A player
stands 5.2 high (crouched 4.0), walks 16, crouches at 8, runs 24 for six seconds (15 to get the breath back), rolls 20 in 0.58 s for 1.5 of them, jumps 3.8.

**The law of these areas** (the developer's own order; `docs/plans/PartTwo.md`):

1. One area, one hunter, one rule, in one line a child can say. The whole place is made for that rule.
2. The rule is shown once before it can kill. Afterwards every death can be told in two words: "I ran."
3. He is never hurt, never killed, never stopped by a blow. His touch is death at once, and it costs little (3.7).
4. Whoever comes in sees at once what to do: one work in three steps (levers, fires), then out. Hard for the nerves, not by numbers. No errands, cooking or escort.
5. Seven to ten of the dead in the whole area, those of the deeds counted, the hunter not (`scripts/Tests/Dead.spec.luau` holds it).
6. No realistic blood, no gore, no wounds, no nooses, nobody hanged. No child is seen to be hurt or to die; nobody is seen to die.
7. Everything is medieval: fire, rope, iron, wood, stone, water. No electric thing, no gun, no modern toy.
8. Plain English for a twelve-year-old who is learning it: "area" and "room". Letters are three short lines; pictures tell the story.
9. Nothing is uploaded without the developer's word (the account has been moderated once). Build from the shelf first (5.3).

## 1. The pieces, and who owns what
| Piece | File | It holds | Today |
|---|---|---|---|
| the row | `configs/Trials.luau`, key = area | the tasks and their order, the line at the top, deeds, pressure | `[4]`, `[6]` |
| numbers and words | `configs/<Place>.luau` | every number and word of the place, and `contains(p)`: is this point in it. A maze has its plan in a second one, written by a tool | `Catacombs`, `Forest`; `CatacombsMaze` by `tools/catacombs_plan.js` |
| the trial, server | `Trial/<Place>.luau` | page, levers, gate, the dead, who is out; tells the hunter what was done; calls `ctx.done()` | `Catacombs`, `Forest` |
| the body, server | `Trial/<Hunter>.luau` | one model: birth, eyes and ears, walking, the catch, its attributes; ten ticks a second | `Doctor`, `Huntsman` |
| the brain, server, pure | `Domain/<Hunter>Brain.luau` | what he does next, from what he is told. No Instance, no clock, no rays, no players | `DoctorBrain`, `HuntsmanBrain` |
| shared truth | `Shared/` | whatever server and screen must answer alike | `World/Sight`, `World/CatacombMaze`, `LightZone`, `PromptRule`, `Scaling` |
| the screen, client | `Controllers/`, `UI/` | how he looks, sounds and feels for this one player. Never who is caught | `HuntsmanController`, `DreadController`, `CaughtController` |
| the builder | `tools/Build<Place>.luau` | makes the place and its marks, in Studio, in Edit mode | `BuildTombs`, `BuildForest` |
| the proof | `scripts/Tests/<Hunter>.spec.luau`, `tools/luau/checks/<place>.js` | the brain alone; the whole thing played in the saved place | `Huntsman.spec`, `checks/huntsman.js` |

```
gate of area n-1 rises     AreaService.clear(n-1): 26 studs in 3.2 s; 3.6 s later CampService lights the camp in the passage (whoever falls wakes there)
 |  a body enters area n   AreaService.onEnter(n), asked every 0.35 s; the height does not count: a cellar is its area. AreaController writes the name;
 |                         AreaWaveService sends configs/Encounters.area_n, unless the row says ownsWaves
 |  4 s of quiet           TrialService begins, once in the life of the server
 |  create(), start()      the tasks of the first phase, then the deeds, then the pressure, then the line at the top
 |    the trial <-> him    the trial tells him what was done (a lever, a fire); ten times a second he looks and listens -> brain:update() -> PivotTo, attributes, Catch
 |    every screen         poses him from State, Seq, Move; beats the heart; holds the small frights back; plays the catch (1.05 s)
 v  ctx.done()             stop() at once; then the next phase, or the end: stop() again, the line goes away, AreaService.clear(n)
gate of area n rises
```

The server speaks to the screens in two ways only. **Attributes** on models and players: one who joins late has them too. **Events** of `Shared/Net`: only whoever is
there hears them. So a state is an attribute, a moment is an event.

## 2. What is there to use
### 2.1 The engine: `World/TrialService`
A new kind of task is one line in its table `TASKS` (`vault = require(script.Parent.Trial.Vault),`) and one file `Trial/Vault.luau` with
`create(ctx: any, def: any)`, which gives back `{ start: () -> (), stop: () -> (), progress: (() -> (number, number))?, dev: any? }`. `def` is the task's own row.
The row of an area in `configs/Trials.luau`:

```lua
[3] = {
	ownsWaves = true, -- nobody of configs/Encounters comes here
	phases = { { id = "vault", hint = "Pull the lever", mode = "all", tasks = { { id = "vault", kind = "vault" } } } }, -- mode: "all", "any" or "count" (+ count = n)
	pressure = {}, -- { id, kind = "rising" | "tide" | "surge", from = "start" | a phase's id | "signal:<name>", untilPhase = a phase's id?, ... }
	deeds = { { id = "pages", kind = "letters", prize = "deed_vault_pages", letters = Pages } }, -- (each letter: at = "Decorations.Area3.Vault.Marks.Paper1", title, sign, lines)
},
```

| `ctx` | What it does |
|---|---|
| `area: number`, `folder: Folder`, `shared: {}`, `trial: any` | the area; `Workspace.Trials.Area<n>` for prompts and small things; a bag for all tasks of this trial; the whole row |
| `hint(text: string?)` | your line at the top instead of the phase's, until the phase is done; `nil` gives the phase's back |
| `progress(cur: number, total: number)` | fills the `%d of %d` of the phase's line |
| `note(text: string, seconds: number?)` | a short line over it, 3 s if you do not say |
| `signal(name: string)` | starts the pressure rows whose `from` is `"signal:<name>"` |
| `done()` | the task is over. Your `stop()` has run when it comes back |
| `warn(text: string)` | to the log, with the area and the task |

Outside: `TrialService.onDeed(handler: (number, string) -> ())`, `isRunning(area: number): boolean`, and for tests `forceComplete(area: number)`,
`devDone(area: number, id: string)`, `devHandle(area: number, id: string): any?` (your `dev` table: `.dev.hunter`). Kinds there are: light toll read gather cook feed
forge burn chop mine board siege rescue letters dig mangonel king unseal scribe exit cellar catacombs forest pesthouse supper home breach ram; pressure: rising tide surge.

**Traps.** `stop()` is called twice: it must bear it. The folder is never destroyed: what you put in it stays, so `stop()` switches your prompts off. Deeds are not
stopped when the gate opens. Nobody catches an error in `create` or `start`: the line, the deeds and the gate never come. So ask for every mark first, and if one is
missing `ctx.warn` and `ctx.done()`: **never shut the party in**. Never call `AreaService.clear` yourself. The old works of areas 1 and 2
(`World/BarricadeService`, `World/WinchService`) begin in their own `Start()` and stand still while those areas have a row in `configs/Trials`;
their waves are `configs/Encounters.area_1` and `area_2`, which `ownsWaves = true` keeps away.

### 2.2 For the trial: `Trial/`
| Module | Signatures | Mind |
|---|---|---|
| `Util` | `Util.find(path: string): Instance?` · `Util.position(instance: Instance): Vector3` · `Util.prompt(parent: Instance, at: Vector3, name: string, action: string, object: string, hold: number, distance: number): ProximityPrompt` · `Util.flame(parent: BasePart, size: number, lightRange: number): (Fire, PointLight)` | `find` looks under `Workspace.Gameplay.Battleground` and says nothing when there is nothing. The prompt sits in its own unseen part called `name` (the prompt itself is `Prompt`): never put an E on the model |
| `Read` | `Read.place(ctx: any, path: string, title: string?, sign: string?, lines: () -> { string }, onRead: (Player) -> (), spot: { top: Vector3?, yaw: number?, cut: boolean? }?): ProximityPrompt?` | lays a letter on the model's part `Top` and makes it readable; `cut = true`: the words are cut into the thing, nothing is laid. Two prompts a hand apart flicker: put the page at the far end |
| `Letters` | the deed `kind = "letters"`: `letters = { { at, title, sign, lines, cut? } }`, `prize` = a table of `configs/Loot` | its last note speaks of the Rows, wherever it is |
| `Fixture` | `Fixture.ready(thing: Model, kind: string, hinge: CFrame, full: number, sound: string?)` · `turn(thing: Instance?)`, and `rest`, `strike`, `open`, `shut` likewise · `unlock(leaves: { Instance? })` · `fall(piece: BasePart, to: CFrame)` | things that move by themselves on every screen: lid 1.75 s, lever 1.3, door 3.1, gate 3.3, bell 9, rope 4. A gate or a door needs `ready` first: `full` = studs up, or degrees. Lever and Chest of TombKit are ready, but a copy must take its `Hinge` along (`model()` in BuildTombs does) |
| `Cue`, `Catch` | `Cue.play(at: Vector3, cue: any)`, cue = `{ Id, Speed?, Volume?, Reach?, From?, To? }` · `Catch.free(player: Player): boolean` · `Catch.take(by: Model, sourceId: string, player: Player, kind: string): boolean` | one sound at a place for everybody, heard to `Reach` (80) studs · the touch of a hunter, 3.4 |
| `Horde` | `Horde.new(area: number, warn: (string) -> (), changed: ((number, number) -> ())?): Horde`, then with a dot `.send(groups: { Group }, around: Vector3?): number`, `.alive(): number`, `.fallen(): number`, `.near(at: Vector3, reach: number): boolean`, `.stop()`, `.leave()` | groups `{ id, count, full?, from, spread? }`, `from` = "North", "East", "West" (6) or a point; with `around` they climb out of the ground 44 to 62 studs off |
| `Torch` | `Torch.give(player: Player, seconds: number): boolean` · `isLit(player: Player): boolean` · `remaining(player: Player): number` · `consume(player: Player)` · `onExpired(fn: (Player) -> ())` | a stick in the right hand that burns down (light 18). It gives no light in the Catacombs and the wood (`World/LanternService` puts it out there) |
| `Light` | the task `kind = "light"`: `braziers`, `sources`, `torchSeconds`, `holdSeconds`, `sourceHoldSeconds` | carry fire from flame to flame; a lit one has `Lit = true` and is a source itself. Whole, and used nowhere: the Pest House has a torch and fires of its own (`World/TorchService`, `Trial/PestHouse`) |
| `Rising`, `Tide`, `Surge` | pressure kinds: graves by `Section` until its brazier is `Lit`; a trickle; one rush | they count for the 7 to 10 |
| `Place` | `Place.floorAt(x: number, z: number, ignore: { Instance }?): number?` · `Place.isClear(at: Vector3, radius: number, ignore: { Instance }?): boolean` · `Place.find(zone: { x0, x1, z0, z1 }, count: number, radius: number, apart: number, avoid: { Vector3 }?, ignore: { Instance }?, rng: Random): { Vector3 }` | bare spots in the open yards only: its ray comes from y 60 and it knows no floor below y -4 |

### 2.3 From the rest of the server: `World/`
| Module | Signatures | Mind |
|---|---|---|
| `EnemyService` | `EnemyService.spawn(enemyId: string, position: Vector3, healthMult: number?, floorY: number?, standing: Model?): string` · `despawn(id: string)` · `kill(id: string)` · `spawnStatic(enemyId: string, position: Vector3, facing: Vector3?, floorY: number?): Model?` | under a roof or under ground give `floorY`, or he is put on the roof. The body is a child of Workspace itself, its pivot 2.5 over the floor whatever its height. `spawnStatic` = a body with no life in it: a statue, one who sits. `Cured = true` in the row of `configs/Enemies` makes a living person of it (`Domain/LivingBody`; `villager_npc`, `scribe_npc`) |
| `CombatService` | `CombatService.getEntity(id: string): CombatEntity?` · `getEntityByInstance(instance: Instance)` · `applyDamage(request: DamageRequest): DamageResult` · signals `DamageDealt`, `EntityDied` | `:connect(fn)` gives back the function that disconnects. On a hunter: `entity:grantInvulnerability(math.huge)` and `entity.onSlay = function() end` |
| `EnemyAIService` | `tune(entityId: string, t: Tune)` · `hold(entityId: string, held: boolean)` · `setHooks(entityId: string, hooks: Hooks?)` | for the common dead only: `{ detection = 14, leash = 70, spawnPosition = … }`. A hunter's row has no `AI`, so this service leaves him alone |
| `AreaService` | `onEnter(index: number, fn: (Player) -> ())` · `areaOf(player: Player): number?` · `hasEntered(index: number): boolean` · `isCleared(index: number): boolean` · `setOpenFraction(index: number, fraction: number)` · `gateModel(index: number): Model?` · `passageOf(index: number): Vector3` (the middle of its gate out) | outside the walls it knows only the wood: a place outside them needs a line in its `areaAt` |
| `LanternService` | `LanternService.give(player: Player): boolean` · `has(player: Player): boolean` · `flameOf(player: Player): Vector3?` · `setBelt(player: Player, on: boolean)` · `display(parent: Instance, at: CFrame): Model` | first given in area 4. It never burns down and nobody can put it out or cover it. On the body: `HeldLantern` (attribute `OnBelt`) with `LanternLight` |
| `CrouchService`, `Services/MovementService` | `CrouchService.isCrouched(player: Player): boolean` · `MovementService.breath(player: Player): number` · `spend(player: Player, cost: number): boolean` · `stopRun(player: Player)` | a ceiling of 4.3 lets only the crouched through; the breath is what they run and roll with |
| `LootService`, `BackpackService` | `LootService.grant(player: Player, tableId: string, at: Vector3)` · `BackpackService.add(player: Player, itemId: string, count: number, quiet: boolean?): number` · `count(player: Player, itemId: string): number` · `remove(player: Player, itemId: string, count: number): boolean` | the dead leave nothing: things come from chests and deeds. A carried thing is a row of `configs/Items` with `Category = "QuestItem"`, `Banked = false` |
| `MeleeCombatService`, `ProjectileService` | `MeleeCombatService.Rang` fires `(player, hit)`, `hit.at`, `hit.kind` · `ProjectileService.onLanded(handler: (at: Vector3, sourceId: string, struck: any?) -> ()): () -> ()` | blows on walls and arrows that land: noise for one who hears |
| `DeathService` | `isAlive(player: Player): boolean` · `onRaised(handler: (downed: Player, reviver: Player) -> ())` · `setRespawnPoint(point: CFrame?)` | the camp of a passage sets that point itself. In a check of yours, where its `Start` has not run, `isAlive` says false: ask `humanoid.Health > 0` |

### 2.4 Pure helpers and what both sides share
| Module | Signatures | Mind |
|---|---|---|
| `Domain/Hearing` | `Hearing.footstep(noise: any, speed: number, crouching: boolean, airborne: boolean?): number` · `distance(maze: any, noise: Noise, listener: { c, r }): number?` · `besideHim(noise: any, distance: number): boolean` · `newMemory(forgetSeconds: number)`, `hear`, `recall` | loudness = studs ALONG THE WAYS of a `CatacombMaze`; walls and the shut gate stop it. In open ground measure straight |
| `Domain/Pace` | `Pace.next(now: number, full: number, dt: number): number` | speed grows from a fifth to the whole in half a second: nobody starts like a cart |
| `Domain/HuntsmanWays` | `behind(world: World, stand: Vector3, fire: Vector3, far: number, def: any): Vector3?` · `peek(trunks: { Trunk }, prey: Vector3, him: Vector3, def: any): Peek?` · `step(feet: Vector3, dir: Vector3, long: number, goal: Vector3, glows: { Vector3 }, ring: number): Vector3?` · `still(rows: { any }, far: number, last: string?, used: { [string]: boolean }, roll: number, trunk: boolean?): any` | from where one comes up behind somebody whose hands are full; half behind a trunk; a step that never goes into a fire's ring (a nurse can use it); which pose this time. `World` = three functions of yours: `{ ground, free, seen }` |
| `Domain/HunterGlow` | `HunterGlow.put(model: Model, spec: Spec)`, `{ Range, Brightness, Color, Eyes }` | a pale light before his face, and eyes that shine to `Eyes` studs. Any other light on a body is put out in the dark places |
| `Domain/PropModels` | `place(name: string, parent: Instance, foot: CFrame, height: number, from: string?): Model?` · `piece(kit: string, name: string, at: CFrame, parent: Instance, scale: number?): BasePart?` · `glow(adornee: Instance): Highlight` | from the shelves (5.3), in the game. `glow` is the one sign for "you can touch this" |
| `Shared/World/CatacombMaze` | `CatacombMaze.new(plan: any, layout: any): Maze` · `:path(from: Cell, to: Cell, crawl: boolean?): { Cell }?` · `:reach(a: Cell, b: Cell, crawl: boolean?): number?` · `:centre(c, r): (number, number)` · `:cellAt(x, z): Cell?` · `:hall(id)` · `:setShut(id: string, shut: boolean)` | a grid of cells `{ c, r }` from 0, east and south; a way may be `Low` (only crouched). It knows ONE gate, `"gate"`, and begins with it shut |
| `Shared/World/Sight` | `Sight.has(see: See, eye: Vector3, look: Vector3, him: Vector3): boolean` · `Sight.marks(at: CFrame, head: Vector3): { Vector3 }` | level only (who looks at their feet still faces him); the ray to one of the four marks is yours to cast |
| `Shared/Scaling` | `many(group: { count: number, full: number? }, playerCount: number): number` · `paced(speeds)` · `forPlayers(playerCount: number)`, `forArea(areaIndex: number)`, `combine(a, b)` → `enemyHealthMult` | there is no `Domain/Scaling`. `full` = how many for eight players |
| `Shared/Net`, `Shared/Config` | `Net.getEvent(name: string): RemoteEvent` · `Config.get("Vault")` | a new event is a new name in `EVENT_NAMES` first |

### 2.5 On the screen: `Controllers/`, `UI/`
| Module | Signatures | Mind |
|---|---|---|
| `ZombieAnimController` | `hold(model: Model, seconds: number)` · `stand(model: Model, stand: Stand?): boolean` · `placed(model: Model): (CFrame?, Vector3, number)` | poses every model tagged `TLK_Undead` from its attributes; `stand` takes one body out of its hands (3.6), `nil` gives it back |
| `ViewController` | `jolt(pitch: number, roll: number)` · `throb(degrees: number)` · `kick(offset: Vector3, seconds: number)` · `lids(cover: number)` · `watching(): Player?` · `setFree(reason: string, on: boolean)` | first person always. Never turn the view for them |
| `ScreenEdges`, `Rumble` | `ScreenEdges.layer(name: string, color: Color3, depth: number)` → `.all(strength: number)`, `.set(t, r, b, l)` (four numbers) · `ScreenEdges.still(): boolean` · `Rumble.play(name: string, share: number?)` | `still()` = this player wants less motion: ask it. Pads: hurt body stone wood shield heart fright |
| `FrightController`, `Shared/Fear/Voice` | `FrightController.silence(seconds: number)` · `silent(): boolean` · `Voice.say(name: string, where: Where, share: number?, speed: number?)` | the small frights must be quiet while the real one is about. Names of voices: [Fear.md](Fear.md) |
| `AudioController`, `BigWord` | `AudioController.at(name: string, part, share: number?)`, `part` = a BasePart or an Attachment · `BigWord.show(word: string, seconds: number)` | no code names a clip: a sound is a row of `configs/Audio` ([Sound.md](Sound.md)) |
| `GlintController` | `seen(eye: CFrame, from: number, to: number, half: number)` · tag `TLK_Glint`, attributes `Glint`, `GlintFar` | far points of light (candles, lanterns, eyes) that show through the dark |
| `PromptController` | nothing to call: attributes `Reach`, and an ObjectValue `Thing` under the prompt | one E at a time: near (its distance x 0.7), before you, never through a wall |
| `DocumentController` | the server fires `DocumentEvent`: `{ kind = "open", title, sign, lines, picture?, pictureAspect? }` or `{ kind = "picture", image, aspect? }` | `Read` does the first for you |

## 3. The hunter
### 3.1 The brain
A pure module: `new(cfg, …)`, then `update(…) -> Action`; the body does what the Action says and nothing else. It is told the time and never asks for it, so a spec
plays a whole night in a moment. As they are:

- `DoctorBrain.new(cfg: any, noise: any, stops: { Cell }, home: Cell?, rng: (() -> number)?): Brain`,
  `brain:update(dt: number, now: number, here: Cell, bodies: { Body }, arrived: boolean?): Action` with `Body = { id: string, distance: number }`,
  `Action = { state: string, walk: Cell?, at: { x: number, z: number }?, speed: number, catch: string? }`
- `HuntsmanBrain.new(cfg: any, hides: { Vector3 }): Brain`, `brain:update(dt: number, now: number, here: Vector3, watched: boolean, targets: { Target }): Action`
  with `Target = { id: string, at: Vector3, safe: boolean }`,
  `Action = { state: string, goal: Vector3?, speed: number, face: Vector3?, gone: boolean?, gutter: boolean?, take: string? }`
- Their bodies: `Doctor.create(ctx: any, maze: any, cfg: any, plan: any)`, `Huntsman.create(ctx: any, cfg: any, glows: () -> { Vector3 })`. Each gives back a handle:
  `start(…)`, `stop()`, `model()`, `brain()`, `caught()`, and what the trial has to tell him: `hear(…)`, `hunt(seconds: number)`; `setLit(n: number)`,
  `whileLighting(player: Player, fire: Vector3, n: number)`, `burns(fire: Vector3)`, `lastRoad()`.

| He | The Doctor: he hears | The Huntsman: he moves when nobody looks |
|---|---|---|
| has nobody | `Prowl` 8.2, from stop to stop. The longer nobody met him (up to 70 s) the surer his next stop is two or three cells from somebody; after 32 s about them he goes to the far end, and they breathe | `Away`: he is not there (the first 12 s); `Rest` when nobody is in the wood |
| stands | `Listen` 2.5 s at each stop | `Wait` to be found; `Still` while anybody has him before their eyes |
| comes | `Investigate` 12.3 to a noise, `Chase` 15.6 after steps within 4 cells, `Hunt` 17 to every noise for 45 s after the last lever | `Stalk` 8.5, 10, 11.5, 13 with 0, 1, 2, 3 fires burning (15 from farther than 90) |
| loses them | `Search` 5 s where the noise was, then his round | `Lurk` at the edge of a fire's light |
| has caught | `Hold` 2.6 s, forgets what he heard, goes home | `Away` for 24 s to the hide farthest from everybody, once nobody looks |
| meets one who only stands | whoever stands still by the wall is safe from him, for ever | `Gutter`: after 7 s of it the lanterns fail for 0.75 s and he is nearer (never under 9) |

Every hunter needs all six: a reason to come, a reason to go, a time to breathe, and an answer to whoever only stands there.

### 3.2 What he is told
| Sense | How it is asked | Numbers today |
|---|---|---|
| steps | flat `root.AssemblyLinearVelocity`, the player's attribute `Crouching`, in the air or not -> `Hearing.footstep`, then the way between them in the maze | walk 26, run 52 (from 17 a second), crouched 5 measured straight, standing 0; every 0.45 s; all but the crouched x 1.5 while he hunts |
| things | the trial tells the body: `doctor.hear(at: Vector3, loudness: number, kind: string, source: string?)` | bell 400, lever 112, blade on stone 62, arrow 56, a kill 48, a blow 42, old chest 20; remembered 8 s, the loudest wins |
| being looked at | `Sight.has(H.See, head.Position, root.CFrame.LookVector, him)`, then a ray to each of `Sight.marks`: one clear line is enough. All bodies left out, `params.RespectCanCollide = true` (leaves hide nobody). A body turns left and right with its player's eyes; up and down the server does not keep | 42 studs, 62 degrees either side; 0.45 s of looking away is forgiven |
| safe light | a function that gives the burning fires: `glows: () -> { Vector3 }` | 16 round each |
| touch | flat distance, `Catch.free(player)`, and no wall between (`maze:reach(a, b, false) <= maze.pitch`) | 2.4 the Doctor, 3.1 the Huntsman (and 1.9 for one who walks into him, looking or not) |

### 3.3 How he walks
The server sets him down ten times a second (`model:PivotTo`); no Humanoid, no physics; the screens draw him smooth. **In a maze** `maze:path(cell, goal)` from
centre to centre: he is 3 wide and 7.3 high, a passage 9.4 by 9.6, and nothing may stand in its middle. **In the open** `PathfindingService` (radius 2.2, height 9),
asked again after 1.6 s or when the goal has moved 6. **In one bare room** straight on (9.2). Start with `Pace.next`, turn by a `Lerp` of 0.3 a tick, `Run` from 14
studs a second, else `Walk`. Every speed goes through `Scaling.paced` once, at birth (in area 1 at every step: §7). No way there: give up, never go through a wall.

**A light that stays shuts a door for him too.** Whoever may not go through a ring of light is parted from the players by every fire they light in a way through: the
Nurse stood behind the first one for ten minutes, wanted to come ten times a second, and nobody met her any more. So she knows on which side of the burning fires
people are (`PestPlan.sides`), and goes over to them when nobody sees it. And near over a wall may be far to go: choose his places by the way, not by the distance.

### 3.4 The touch
`Catch.take(model, id, player, kind)` writes `Caught = kind` on the character, sets the HUNTER down 2.7 before them, face to face, holds them for `Catch.SECONDS` =
1.05, fires `CaughtEvent { kind, by, seconds }`, and then deals the blow that nothing stops. `false`: they were not free (dead, safe, held already, in a scene); do
nothing. The body shows `Windup`, `Strike`, `Recover` from its config, and the brain stands for the sum of them: that is when the others run. How the face comes is
the row `configs/Caught.luau[kind]`: `{ FaceUp, From, To, Fov, Shake, Glow, Rush = { Id, Volume, Speed, Cut }, Blow = { Id, Volume, Speed, Start, Cut } }`; without a
row it is the Doctor's. What is seen is a face and then the dark. Nothing else, ever.

### 3.5 His attributes, and the heart
| Attribute | Who writes it | Who reads it |
|---|---|---|
| `State` = Idle Walk Run Windup Strike Recover, `Seq` + 1 at each change, `Move` = studs a second | the body module; `Seq` after `State` | `ZombieAnimController`: which movement, from when, how fast the legs |
| **`Hunts`** = studs from which he is felt (55 today) | the body module, once at birth. **New hunters use this one** | `DreadController`, in every place |
| `Doctor` = true, `Hunter` = true | the two old ones | `DreadController` (only below y -20; only in the wood), `FrightController`, `HuntsmanController` |
| `Frozen` = true or nil | whoever stands mid-step | `ZombieAnimController` stops his picture, `HuntsmanController` |
| `Gutter` + 1 | when the lanterns must fail | `DreadController`: dark for 0.75 s within 48 studs, with the wood's numbers |
| `Pose`, `Prey`, `TrunkAt` | `Trial/Huntsman`, for its own screen | `HuntsmanController` |
| `Caught` = kind on the character; `Caught` = true on the player | `Catch`; `CaughtController` | whoever may not touch them again; the heart, which stops |

The heart (`DreadController`) finds every model right under Workspace that has one of the three, four times a second, and takes `Senses.nearness(distance, from, 8)`,
height counted too: louder and quicker, the edges of the picture close with each beat, the view draws together, a pad beats. You call nothing. The low hum of the
deep sounds by itself wherever a player is lower than y -20.

### 3.6 When the screen shows him otherwise
Only when the rule is about what THIS player sees (mirrors, a borrowed face, somebody who may not be seen to move). The server alone says where he is and whom he
takes; the screen may show him late, still, turned, or not at all. As `HuntsmanController` does it: both sides ask the same function of `Shared/`; the screen takes
the body with `ZombieAnimController.stand(model, { at, again, make })`, asks `placed(model)` where the server has him, never shows him farther than 4 studs from
there for more than 0.8 s, and **lets go** (`stand(model, nil)`) during `Windup`, `Strike`, `Recover` and when the player watches a friend
(`ViewController.watching()`). It knows one body only (`the_huntsman`). How he stands is one row of numbers in the config (lean, hips, head, arms, hands), worked out
by `Shared/Anim/Stills`: `Stills.new(rig, root, kind)`, `Stills.pose(s, row, at, eye, trunk?, ground?)`.

### 3.7 Never unfair
| | The Doctor | The Huntsman |
|---|---|---|
| before he can kill | the page at the lantern's table; HE HEARS on a coffin at the foot of the stair; he starts 150 studs off, in his study | the board; 12 s of nothing; then the first meeting: he stands behind them and waits to be seen, for 12 s comes no nearer than 9 and takes nobody, and is gone for 12 s |
| always a way out | stand still; crouch; pull a rope and he goes to the bell (30 s between two) | look at him; stand in a fire's light; walk away |
| slower than you | `Hunt` 17 x 1.1 stays under 24 x 0.85 | `Stalk` 13 x 1.1 stays under 16 |
| never | he goes past whoever stands still by the wall | he is never put down where somebody would see it happen |

A death costs little: what is done stays done (levers, fires, what they carry). **Whoever is alone wakes free at the last camp, at once and always** (DeathSystem.md
§7.1). With friends in the run one of them lifts them in 3 s for nothing, within 10 studs, or 100 gold wakes them at the last camp, at most every 15 s; both with half
their health. Who does not choose for 60 s wakes if he is alone, and waits for a friend if he is not.

### 3.8 A new body must be entered here
| File | What |
|---|---|
| `configs/Enemies.luau` | `the_warden = { DisplayName, Faction = "Enemies", Archetype = "Boss", MaxHealth = 1500, Armour = 0.15, Stats = {}, DamageType = "Physical", Resistances = {}, Tier = "Boss", Abilities = {}, Body = { "dead_doctor" } }`: `Body` = masters in `ServerStorage.Assets.Undead`, `Broad = { Trunk, Limbs, Head, Hands }` makes him wider, **no `AI`**; and his id in `configs/Difficulty.luau`, `Areas[n].Unlocks` |
| `Shared/Anim/ZombieAnims.luau`, `KIND` | what his hands do: `"seize"` (without a line: `"shove"`) |
| `Shared/Anim/ZombieMotion.luau`, `BY_KIND` | his gait: lurch stiff shuffle reach broken prowl run heavy waddle stalk king living regal |
| `Controllers/ZombieAnimController.luau`, `Start` | in the table for `ZombieAnims.timings`: `the_warden = Config.get("Vault").Warden` |
| `configs/Caught.luau`; `configs/Audio.luau`, `DeadVoices` | the row of his touch; the pitch of his voice |
| `Controllers/FrightController.luau`, `lookForHunter` | so that the small frights keep away from him (it knows `Doctor` and `Hunter` only) |
| `scripts/Tests/Dead.spec.luau` | the dead of the area in `sentBy(n)`, his speeds against a player's |

## 4. How the rule reaches the player
| When | The Catacombs | The wood |
|---|---|---|
| line at the top, from the start | Take the lantern from the table and go down into the mountain | Light the watch-fires (0 of 3) |
| the page at the way in | "Before you go down", by the last mason: Take the lantern. / He is blind. He hears. / If he is near: stand still. / Three levers open the way out. | "Keep the King's Wood", by the gamekeepers: Three fires open the gate. / The Huntsman moves when nobody looks at him. / He never comes into firelight. |
| a sign in the place | a plank by the mouth: STAY QUIET; on a coffin at the foot of the stair: HE HEARS | as they put the page down his shadow lies on the board |
| the first showing | the first body at the foot of the stair wakes the place: `ctx.note("He is blind. He hears.", 4)` | he stands behind them; when somebody has looked: `ctx.note("He only moves when you look away.", 5)` |
| from then on | Pull the 3 levers (1 of 3), and beside it: A map hangs in the hall | Light the watch-fires (1 of 3) |
| the turn | note "Iron groans upward. He has heard it too." 4 s, line "The gate is open. He is coming. Get out!" | note "Three fires burn. Far off, a gate groans up." 5 s; he comes behind them on the last road |

- **The line** (`hint`) is an order: what to do now. **A note** says what has just happened, once, 3 to 5 s, under ten words; a new one wipes the old
  (`UI/ObjectiveHud`). **The rule** has the same words on page, wall and note: first seen, then said. (PartTwo.md wants it said as they come in; today it is not.)
- **A page**: title 62 px, words 46, sign 36 (of a sheet 800 high); three lines, one thought each, under ten words, `"- "` makes the point. Black on cream, Keep it /
  Put it back ([Papers.md](Papers.md)). No dates, no riddles, no names that nobody has met.
- Nobody is made to read. Whoever goes past the page must learn the rule by the first showing alone, and that one harms nobody.

## 5. The place
### 5.1 The builder
`tools/Build<Place>.luau` runs in Studio in Edit mode, piece by piece (`("earth" | "kit" | "stairs" | "things")` in BuildTombs, `local ONLY` in BuildForest), takes
away what it made before, and may be run again at any time. There is **no common library**: the helpers are local in each file; copy from the nearest to yours.

| From | Helpers | For |
|---|---|---|
| `BuildTombs` | `write(lo: Vector3, hi: Vector3, fill)`; the whole hollow is ONE function, `below(x, y, z)`, joined by `blend(a, b, k)` out of `seg(ax, az, bx, bz, r, h, y?)` and `arch(out, yy, r, h, square)` | caves and passages cut into the terrain in one go, no seams |
| | `part(parent, name, size, cf, color, material, collide?)` · `mesh(name, at, parent, size?)` · `model(name, at, parent, called?)` · `body(parent, size, at, round?)` · `picture(parent, name, image, wide, high, at)` · `mark(parent, name, at)` | a part, a piece of the kit, a whole model, its unseen solid, a picture on a wall, a mark |
| | `groundAt(x, z, from?)` · `ceilingAt(x, z)` · `wallFrom(x, z, dx, dz, h)` · `foot(c, r, side, h, along?)` · `seat(at, wide, back, deep, most?, drift?)` | rays on the earth, so that things stand ON it and lean AGAINST it |
| `BuildCellar` | `box(parent, name, x0, x1, y0, y1, z0, z1, color, material, collide?)` · `carve(x0, x1, y0, y1, z0, z1, margin?)` · `torch(parent, at, facing)` · `candle(parent, at, height)` · `cask(parent, at, radius, height, yaw)` · `chest(parent, name, at)` | square rooms with stone walls under the yards |
| `BuildForest` | `groundY(x, z)` · `nearPath(x, z)` · `clearing(at, r)` · `watchFire(parent, id, at, rng)` · `mark(name, at, attrs?)` | open ground, paths, trees, fires |
| `BuildWorks` | `piece(name, at, parent)` · `group(name, pivot)` · `works(m, kind)` · `emitter(parent, set)` | machines whose parts move |

The game knows the place only by its **marks**: unseen parts in `Decorations.Area<n>.<Place>.Marks`, one for every point a script needs (Gate, Lever…, Paper1…,
SafeRoom, DoctorStart, ExitTop). Afterwards run `tools/OptimiseCastle.luau`, `SeamAudit` (walls meet), `FloatAudit` (nothing hangs).
Offline, in the check of the place: `tools/luau/planes.js` names every two faces that lie in one plane where a player can see them (they flicker in Roblox, and in no
picture made offline). Mend them in the builder: one of the two stands out, or ends earlier, by 0.02 or more. `tools/luau/hangs.js` names what touches nothing, by its true shape: a box round a thing says it lies in its
bed when it hangs over it.

### 5.2 Earth, or mesh and parts
- Everywhere inside the walls the ground is y 2 and the earth under it is solid terrain to y -48 (area 4 to -88). A cellar has its floor at -14, the Catacombs at
  -70. A room under any area fits down to -44.
- **Terrain**: ground, rock, rounded passages, water (there is none inside the walls today). **Parts of plain stone** (Slate, Concrete): square rooms, stairs.
  **Meshes from the shelf**: whatever has a shape. Every mesh gets an unseen `body` of its own and stops nothing itself.
- Cutting: 4 studs wider than the room; the earth over a cut hangs down to y -6, so a ceiling lies at -6.3 or lower. Keep the old earth first, as BuildCellar does
  (`Terrain:CopyRegion` into `ServerStorage.CellarTerrainBackup`), and put it back at the start of a second run.

### 5.3 The shelf: `ServerStorage.Assets` (width x height x depth)
| Folder | What is on it |
|---|---|
| `TombKit` (40) | Arch_Stone 12.2x11.8x2.2, Pier_Stone 5.7x17.6x5.7, Column_Stone 4.1x15.2x4.1, Grille_Iron 9.1x9.6x0.4, Frame_Wood 10.7x10.6x1.7, Shelves_Stone 9.5x7.4x2.9, Hole_Stone 7.2x4.7x2.6, Stand_Stone 2.7x4.8x2, Rubble_Stone 4.3x0.8x3.4, Lever 0.6x3.4x3, Bell 6.3x6.3x1.9, Chest 1.9x1.8x3.1, Desk 2.7x3.5x1.6, Table 6.2x3.4x3, Chair 1.9x4.1x2.1, Cot 2.6x2.5x5.9, Bier_Wood 2.4x1.6x7.2, Coffin_Wood 2.6x1.3x6.8 with CoffinLid_Wood, Tomb 3.5x2.8x7.1, Sign_Wood 7.6x6.8x0.6, Cask, Jar1-2, Book, Saw, Rag1-2, Shroud_Linen, Roots_1-2, Skeleton, Skull, Bone1-3, Candle, Torch |
| `Props` (16) | Crate 4.4x2.6x4.1, Barrel 3x4x3, Cart 5.6x5x6.8, Wheelbarrow 4x2x3.6, Table 7.1x2.6x6, Bed 3.4x2.5x3.6, Shelf 4.4x4.1x3.3, Trough 4.2x1.4x3.7, Cauldron 5.3x3.2x5.3, Anvil, Sacks, Firewood, HayBaleMesh, BreadBasket, Lantern, Letter |
| `WorksKit` (27) | the ram (RamFrame_Wood 9.4x9.2x19.1, RamBeam_Iron 20.4 long, RamWheel_), Gallows_Wood 6.4x10.5x10.3 (it holds a cauldron), Cauldron_Iron, SupperBell_Bronze, BellPost_Wood, BellRope_Hemp, PitLogs_Wood, PitStones_Stone, Boulder_1-4, GateBoard_Wood 5.7x26.9x1.2, ChildBed_, **ToyHorse_Wood** 0.5x1.4x1.5, Lectern_Wood 4x4.1x2.8, Book_ |
| `RuinKit` (34) | Shaft_1-3 21x17x17, Stump_Stone, Scree_Stone 34x19x30, GateArch_Ring, Grille_Wood 41x28x1.2, Parapet_1-2, WindowArch_, Wagon_ 5.5x4x12, the winch (WinchDrum_, WinchFrame_, WinchCrank_), Arms_ (a stand of weapons), Grind_ |
| `ForestKit` (30), `Forest` (7) | Fir1-8, Oak1-9, Dead1-4, Bare1-6 (24 to 44 high), FenceBay 6.9x4.3x8.2, Fern1-2; StagSkull, Log |
| `Undead` (31), `ZombieCandidates` | whole bodies of 16 to 20 parts, 6 to 7 high: dead_soldier, _villager, _buried, _scullion, _starved, _spearman, _burned, _guard, _gravedigger, _knight, _archer, **_doctor**, **_huntsman** (9.1); living_man, _woman, _scribe, _archer, _king; the_king. (`undead_*` are the old block ones: never.) `ZombieCandidates` (25): spare ones, 6 high: other Doctors, Huntsmen, kings, a woman, the buried |
| `Arms`, `AlbumKit`, `BodyKit`, `Retired` | Shield, KingSword, Crown, Antler; a picture in a frame (2.1x1.1x1.3); clothes; whatever was taken out (`Retired.Area4` = the old graveyard and chapel, 4447 parts) |

Before anything new is made: look here, then `assets/Models/*/*.glb`, then make it in Blender (`tools/blender/`), show a picture, and ask. A mesh of ours has 600 to
7800 triangles, a head 6000 to 8000; none over 20,000. A `generate_mesh` prop: 3000 (`docs/systems/Realism.md`).

**Material variants**: stone Slate or Concrete (the Catacombs: 146, 131, 107); wood `TLK_OakBeam` (upright), `TLK_OakBeam1` (lying), `TLK_OldPlanks`; iron
`TLK_OldIron` on Metal; cloth `TLK_Burlap`, `TLK_OldLinen`, `TLK_OldWool`; `TLK_Thatch`, `TLK_Hay`, `TLK_Daub`, `TLK_Shingles`, `TLK_Charred`, `TLK_YardMud`.

### 5.4 Light and dark
- Dark is a **zone**: an unseen part tagged `TLK_LightZone` with `Profile` (a name in `configs/LightZones.Profiles`) and `Priority`. `Catacombs`: nothing, `Fog` 7 to
  20: that is as far as they see. `Forest`: haze 0.42. `Cellar`: a little light, no `Fog`. `CatacombMouth`: a way down. A new deep place needs a profile of its own.
  `scripts/Tests/LightZone.spec.luau` allows only the fields that are listed there, the same for every player.
- The lantern: range 9.4, brightness 1.68 in the dark places; friends' lanterns add up to nine tenths of one more (`Shared/LanternLight`). Elsewhere 0.3 of itself.
- **What a dark place is stands by name in five files**: `World/LanternService` (`quietOtherLights`), `Controllers/LanternShadeController` (`isDark`),
  `DreadController` (`inWood`), `GlintController` (`lanterns`, `candle`), `FrightController`. A new one must be looked at in each. The Pest House needed only three: `LanternService`
  (the lantern goes to the belt), `LanternShadeController.besideFire` (the own hand beside the flame), `GlintController` (a friend's torch); the heart goes by `Hunts`, the small
  frights by their own list (`configs/Frights.Areas`: tombs and wood).
- A zone may change its `Profile` while it stands (the last room, when its door opens): `LightZoneController` listens.
- A fire: `Util.flame`, or light 34 wide and 2.4 strong for a watch-fire, 1.2 and 44 for a camp. The developer's word: wider, not brighter. Tag a fire that is lit or
  put out by the game `TLK_Lod` and set its attribute `LodWant`; no light on a body.
- The camp stands in the first 16 studs behind every gate and lights 44: the dark begins after it.

### 5.5 Budgets and streaming
- Area 4 holds 1210 parts, 23 lights, 6 emitters; the wood 3092 parts and no light. The other areas: 2100 to 9700 parts. Stay under 3000.
- `tools/OptimiseCastle.luau` tags lights and emitters `TLK_Lod`: lights go out beyond 120 studs, emitters beyond 150 (x 0.7 on a phone); a piece under 1.6 studs
  throws no shadow. Three emitters on a body at the most.
- Streaming is on: 64 studs surely, 1024 at best. A mark far away is `nil` on a client: only the server uses marks. A model is Atomic; a machine that must be there
  is Persistent. Before a player is set down far away: `player:RequestStreamAroundAsync(at)`.

### 5.6 What the developer does not want
Bodies or weapons built of blocks. Cobbles from a photo, moss, lichen, anything green on stone. A thing without a reason, or hanging in the air, or not touching the
ground. Sticks, spears, sceptres in dead hands. A great straight symmetrical way in (it "looks like the tomb of Vergina"): bend it, roof it, wear it down. Orange
iron (`TLK_Iron`). Trees like toys. An E that works through a wall or from afar. Long texts, small letters. Anything restyled in the HUD without their word.

## 6. The nine areas as they stand
Area n runs from z = 20 - 250(n-1) to z = 20 - 250n, x -171 to 171 between the walls (62 high), ground y 2. Its gate out (46 wide) is the gate in of the next one, so
the way crosses every area from corner to corner; what is to come stands in `docs/plans/PartTwo.md`. The numbers are `Config.get("Castle")`.
`Battleground.Chamber<n>` (an old name; say "area") holds its walls, its gate and the marks `Spawns.North` (by the gate out), `East` and `West` (x ±113). The dead,
for 1 / 4 / 8 players: 7 / 8 / 10 in every area, 8 / 9 / 10 in the third, none in the ninth.

| n | Name, z | Gate in → gate out (x, z) | What runs there now | What is to come: hunter, rule | The dead now (for one) | Parts, lights | Pictures of the album (`configs/Album.luau`, `Places`): move them with their house |
|---|---|---|---|---|---|---|---|
| 1 | Pest House, 20 to -230 | the arrival (0, -46) → (153, -230) | `pesthouse` ([PestHouse.md](PestHouse.md)): the Nurse; she fears fire, do not let yours go out | stays | 7 sleepers, each woken by the dark | 2137 in the house, 11 | none |
| 2 | Stables, to -480 | (153, -230) → (-153, -480) | `WinchService`: find the handle, raise the gate | horses' graves, the Face Thief: hold your light to a face before you come near | 4 shamblers, 3 runners in 4 waves | 4435, 36 | (-154.8, 6.5, -400.5), (146.8, 6.5, -304.5) |
| 3 | Kitchens, to -730 | (-153, -480) → (153, -730) | `supper`: the bell, four cauldrons; deed `cellar` | cistern, the Drowned One: it feels the water, stay out of it | 3 shamblers, 2 runners, 1 brute; 2 crawlers below | 3836, 70 | (-114.5, 6.5, -687), (-27, 6.8, -702.2) |
| 4 | Catacombs, to -980 | (153, -730) → (-153, -980) | `catacombs`; deed `letters` | the Embalmer too, from behind | 7 crawlers | 1210, 23 | marks picture_a, picture_b |
| 5 | Smithy, to -1230 | (-153, -980) → (153, -1230) | `ram`; deeds `forge`, `chop`, `mine` | mine, the Overseer: his light turns you to stone, hide | 2 shamblers, 3 runners, 1 brute, 1 spearman | 2700, 49 | (-45.5, 6.5, -1033) |
| 6 | The King's Wood, to -1480 | (153, -1230) → (-153, -1480) | `forest`; deed `letters` | stays | 7 as the fires catch | 3092, 0 | (-119.4, 2.4, -1250.6), (82, 2.4, -1444.6) |
| 7 | The Rows, to -1730 | (-153, -1480) → (153, -1730) | `home`: the mother wakes; deed `letters` | the Weeping Women: do not wake them, no light, crouch | 4 shamblers, 2 runners, 1 spearman | 9663, 77 | (44, 7.8, -1679.4), (35.5, 6.5, -1652) |
| 8 | Inner Ward, to -1980 | (153, -1730) → (-153, -1980) | `breach`: the siege engine; deed `letters` | hall of mirrors: you see it only in them | 4 shamblers, 1 runner, 1 spearman, 1 knight | 2119, 42 | (-55, 7.1, -1793.6), (-99, 4.6, -1848.7) |
| 9 | Keep Steps, to -2230 | (-153, -1980) → none, the Keep | `king`, `unseal`, `scribe`, `exit`; deed `letters` | the King: nothing hurts him, let him break himself | only the King and his two men at arms | 3322, 54 | none |

| n | What stands there: middle (x, z), width x depth, height | Worth keeping |
|---|---|---|
| 1 | the yard: Guardhouse (-99, -55) 21x26; GatekeepersLodging (69, -40) 21x26; Armoury (161, -40) 22x42; StoreShed (-160, -30) 17x25. North of z -84 the Pest House, x -162 to 168: washing room, corridor, ward, linen room, still room, cold room. What stood there (Barracks, MusterYard, Barricade ...) lies in `ServerStorage.Assets.Retired.Area1` | the arrival pad (x ±35, z -82 to -10) and the scene on it |
| 2 | Stables (55, -412) 61x39, 37; Paddock (41, -349) 102x111, open earth; HayBarn (-30, -414) 29x34; GroomsCottage (149, -300) and (-157, -405) 23x23; Forge (-117, -318) 19x22; TackRoom (110, -413) 15x17; CarriageShed (-74, -254) 35x21 | the winch and its gate; the Paddock for graves |
| 3 | KitchenHall (-85, -639) 40x29, 43; Supper (16, -577) 45x45; Bakehouse (55, -548) 26x21; Granary (111, -600) 21x18; CooksHouse (-110, -689) 22x18; Dairy (-30, -700) 19x22; Garden (30, -665) 60x50; Well (-25, -590); **Cellar** (-61, -688) 74x60, floor y -14 | cellar, crawl and the small vault (x -44 to -26, z -716 to -700). The great cistern is measured, not built: x -104 to -16, z -656 to -576, floor y -32 (`docs/plans/designs/kitchens-pit.md`) |
| 4 | the hill to y 58; mouth (141, -787), way up (-152, -923); below it 14 x 11 cells of 16 from x -124, z -748, floor y -70 | all of it: the second hunter comes into the same maze |
| 5 | Smithy (-45, -1100) 32x20; SmithsHouse (-50, -1031) 23x23; Armoury (55, -1141) 26x21; Woodyard (75, -1065) 128x65; OilStore (-161, -1058) 16x32; **Mine** (-114, -1161) 62x62 with its mouth (-133, -1179), rails and cart (-142, -1188), eight veins; TimberGate (153, -1224) 46 wide; the Ram (0, -1100) | the mine's hill, rails and cart; the gate of timber |
| 6 | the wood x -620 to 195, z -1497 to -1218: orchard, camp, and through a breach in the west wall the hollow (y -6) | all of it |
| 7 | MarketSquare (-1, -1608) 111x55, MarketHall (-63, -1606) 20x26, Tavern (63, -1606) 28x29; seventeen houses 17 to 23 wide in rows along z -1534, -1560, -1650, -1676 | WidowsHouse (52, -1675) with `Home`: the mother, the wooden horse, the lullaby. It is the fullest area: take away before you add |
| 8 | MarshalsHouse (-60, -1791) 26x20; TheLine (0, -1821) 337x197, trenches and stakes; FallenTower (-4, -1899) 172x50, 25; Camp (-27, -1865) with the siege engine (-147, -1887); Breach (-154, -1969) 53x33 | the fallen tower; the heap at the gate |
| 9 | Keep (0, -2188) 76x64, 88; KeepSteps (0, -2133) 25x32 up to the landing (0, -2154) 32x12 at y 20; Forecourt (-2, -2118) 123x85; Chancery (111, -2150) 21x26; Treasury (-111, -2160) 19x20; Guardroom (-120, -2053) 18x17; KingsGarden (94, -2078) 54x60 | steps, landing, Keep; the seals, the scribe and the end |

## 7. Saving, late friends, one or eight, easy or hard, testing
- **Saving.** Nothing of a trial is saved. A run is one server's life: an area's trial begins once and stays done. When nobody is left standing the party goes to a
  new castle; only where that cannot be (Studio) does the run go on from the last camp, with every trial as it was. So a trial must be able to stand still with
  nobody alive in it, and its hunter to go on with his round.
- **Joining late.** Possible until 120 s after the first area began (`configs/Intro.LateJoinSeconds`); they come in at the arrival. They see attributes, not past
  events, and no line at the top until it next changes.
- **One or eight.** One player can do all of it: nothing needs two pairs of hands. More players = `Scaling.many` of the dead, more health for them, and the hunter
  has more to choose from; he holds one, the others run. Never count a hunter by players.
- **Easy or hard.** `Workspace` attributes `RunMode` ("Normal", "Hard") and `RunDanger`. Danger makes the dead tougher and a hunter at most a tenth quicker
  (`Scaling.paced`). Never more hunters, never less warning.
- **Testing.** `configs/Testing`: while `On`, a tester (Studio, or the owner after `/test`) who falls gets up where they fell after 2 s (`GetUp`), safe for 4; their
  arrow ends anything (`BowEndsAnything`; therefore `entity.onSlay`). All of it goes off before publishing.

- **Area 1 begins before the run does.** `DeathService.beginRun` comes a moment after its trial's `start`: it forgets where anybody wakes, and only then the Danger is
  known. So a trial of area 1 asks `Scaling.hunterPace()` at every step, says its waking place again in `DeathService.onRunBegin`, and counts the players when it
  needs the number (at the start only the first of a party has come in).
- **Whoever falls again and again in one place** must not have a longer way back each time. Where the last camp is a whole room behind, give them a nearer one (in the
  Pest House the fire the wind has blown out takes again when nobody is left standing: one simulated player had died seven times on the way back to it).

## 8. Trying it without Studio
`tools/luau/` runs the game's own files outside Studio ([its README](../../tools/luau/README.md)). From the root of the repository:

| Command | What it tells |
|---|---|
| `node tools/luau/specs.js` · `node tools/luau/specs.js world Huntsman` | every spec in both places, about 2 s each · those with that word in the name |
| `node tools/luau/checks/tombs.js [--say]` · `tombs_look.js <folder>` beside it | runs `BuildTombs` and measures: gaps to the earth, free height, who fits through where (15 s) · photographs of it |
| `node tools/luau/checks/huntsman.js [--say] [looks, first, three, walk, inside]` | plays the whole trial of the wood in the saved place (10 to 30 s) |
| `node tools/luau/checks/huntsman_screen.js [film <folder>, story <folder>]` | the same on one player's screen: is he ever seen to move |
| `node tools/luau/checks/frights.js [minutes] [seed]` | somebody walks the place for so long: which frights come, how often |
| `node tools/luau/theatre.js <fright, or - for none> <out.png> area=wood at=x,z look=degrees [from= to= every= bright=1 do="walk 12 @1; hold Lever_x @8; done Lever_x @9"]` | a strip of pictures from the player's eyes, in the real place with its real light |
| `node tools/luau/run.js world my.luau` · `node tools/sourcemap.js` | one file of yours on the server's side · every path is there and every name its own |

**A new area in the theatre** is one entry in `AREAS` of `tools/luau/theatre.js` (three theatres play at a time on this computer, fewer when memory is short; the
next one waits):

```js
vault: { root: 'Workspace.Gameplay.Battleground.Decorations.Area3.Vault', more: ['ServerStorage.Assets.TombKit'], build: 'tools/BuildVault.luau', parts: ['earth', 'things'],
	earth: { x: [-120, 0], y: [-60, 40], z: [-680, -550] }, bodies: ['dead_doctor'], shelf: {}, models: ['assets/Models/tombs/tombs.glb'], kit: 'ServerStorage.Assets.TombKit',
	fog: [7, 20], lamp: { range: 13, power: 1.45, color: [1, 0.86, 0.66] }, even: 0.02, floor: -14 },
```

**A check of your own** (copy `checks/huntsman.js`): `open('world', { side: 'server', seed })`, `part('ForgottenLands', [paths]).into(place, path)`,
`earth(…).under(place)`, then the trial with a `ctx` of your own that writes down `note`, `hint`, `done`; `place.addPlayer({ name: 'Edda' })`, their root's `CFrame`
and `AssemblyLinearVelocity` set by hand every 0.05 s, `place.run(0.05)`. Ask: is the rule told before the first catch? Can one who walks, who runs, who stands
still, who never reads get out? Does he come through a wall? What if everybody is dead? And ask how often he was SEEN, not only who died: a hunter who is stuck
somewhere kills nobody and looks like a fair one (`checks/pesthouse_play.js whole lost 3` found it: play somebody who does stupid things).

For Studio stay: how it looks at Medium quality (the theatre knows no textures of earth and bodies, no shadows, no mist), sound, physics, the pace, streaming, two
real players. There the area is started by walking into it, or by `TrialService.devHandle(3, "vault").dev`. Tools go in as a bundle (`node tools/mksync.js world`);
`rojo.exe` is refused by Windows on this computer since 2026-12-30.

## 9. The order of the work
1. **The rule**, in one line, and what it makes the hands do. Then the six answers of 3.1, and what the second half does otherwise.
2. **A plan on paper**: the way in, three works that lead one to the next, two ways round every danger, one place to breathe, the way out; where he is first seen;
   where the 7 to 10 lie. Read the developer's own words for this area again.
3. `configs/<Place>.luau`: every number and every word. Nothing with a number in it goes anywhere else.
4. `Domain/<Hunter>Brain.luau` and `scripts/Tests/<Hunter>.spec.luau`: until he does in the spec what the rule says.
5. `tools/Build<Place>.luau`: earth, stone, kit, marks, zones; its own check (does all stand on the ground, who fits through).
6. `Trial/<Hunter>.luau`, `Trial/<Place>.luau`, the line in `TASKS`, the row in `configs/Trials.luau` with `ownsWaves = true`; the old work of the area goes (for 1
   and 2 their services), and `Dead.spec` counts anew.
7. The body: 3.8. The dark: 5.4. A prize: a table in `configs/Loot.luau`. The album's pictures: section 6. The screen, only if the rule asks for it (3.6).
8. The small frights of the place ([Fear.md](Fear.md)): never his own signs.
9. `tools/luau/checks/<place>.js`: the whole of it, by all four kinds of player. Then the theatre: look at every room.
10. All specs, both places. `docs/systems/<Place>.md` with what was decided and why; the Changelog; what Studio must still show.

### 9.1 What nobody has built yet
| Needed by | What is missing |
|---|---|
| face thief, weeping women | a light before area 4 that dims, goes out and is lit again is there: `World/TorchService` with `Shared/World/TorchFlame` ([PestHouse.md](PestHouse.md)), `TorchService.isLit(player)` says who carries light. One that is covered is not |
| the thing in the water | any water inside the walls, its wake, being pulled under, something to throw, planks and barrels to lay; no sound of water |
| the overseer | a cone of light that sweeps and asks what it falls on; a player held as stone and freed by a friend (only `Catch` holds anybody) |
| weeping women | several hunters at once, each asleep or woken by herself (both trials have one body); a weeping voice |
| the hall of mirrors | a mirror (the corridor built twice), a body seen only in it; the sound of glass. As for the face thief: a body that wears a player's clothes, name and walk |
| the throne hall | a King who cannot be hurt: `Trial/King.luau` is a fight with a health bar; pillars that break, armour that comes off |
| the embalmer | a second hunter in the same maze, who asks for the back (`Sight.has` answers it); `CatacombMaze` with a second gate |
| all | a toy that speaks and shows a framed picture (ready: `DocumentEvent` with a picture, `ToyHorse_Wood`, `AlbumKit.Picture`); one list of dark places (5.4) |

### 9.2 The whole of a small area, as code
A vault, a warden, one lever: *He comes to running feet.* Played offline on 2026-12-30 with the Doctor's body: he goes his round past one who walks, comes to one who
runs, catches, stands; the lever, the gate, out; and with a mark missing the gate opens. (Written tight: add `--!strict`, a header, and lines of its own for every
`if`.)

```lua
-------------------------------------------------- configs/Vault.luau
local Vault = {
	Page = { title = "Before you go in", sign = "the old gaoler", lines = { "- He comes to running feet.", "- Walk, and he goes by.", "- The lever opens the gate." } },
	Met = "He comes to running feet.", FloorY = -14, LeverHold = 1.4,
	Warden = { Id = "the_warden", Speeds = { Walk = 7, Come = 15 }, KillReach = 2.4, HeartFrom = 55, Running = 17, Hears = 60, Remember = 5,
		Windup = 0.16, Strike = 0.2, Recover = 2.24, Glow = { Range = 7, Brightness = 0.4, Color = Color3.fromRGB(150, 160, 175), Eyes = 44 } },
}
function Vault.contains(p: Vector3): boolean -- is this point in the place
	return p.X > -104 and p.X < -16 and p.Z > -656 and p.Z < -576 and p.Y < -4
end
return table.freeze(Vault)
-------------------------------------------------- scripts/Server/Domain/WardenBrain.luau
local Brain = {}
Brain.__index = Brain
export type Body = { id: string, at: Vector3, speed: number, free: boolean }
export type Action = { state: string, goal: Vector3?, speed: number, take: string? }
local function flat(v: Vector3): number return Vector3.new(v.X, 0, v.Z).Magnitude end

function Brain.new(cfg: any, round: { Vector3 }): any
	return setmetatable({ cfg = cfg, round = round, stop = 1, spot = nil, heardAt = -math.huge, holdTill = -math.huge }, Brain)
end
function Brain.update(self: any, now: number, here: Vector3, bodies: { Body }): Action
	local cfg = self.cfg
	if now < self.holdTill then return { state = "Hold", speed = 0 } end
	for _, b in bodies do
		local far = flat(b.at - here)
		if b.free and far <= cfg.KillReach then
			self.holdTill, self.spot = now + cfg.Windup + cfg.Strike + cfg.Recover, nil
			return { state = "Hold", speed = 0, take = b.id }
		elseif b.speed >= cfg.Running and far <= cfg.Hears then
			self.spot, self.heardAt = b.at, now
		end
	end
	if self.spot and now - self.heardAt < cfg.Remember then return { state = "Come", goal = self.spot, speed = cfg.Speeds.Come } end
	if flat(self.round[self.stop] - here) < 2 then self.stop = self.stop % #self.round + 1 end
	return { state = "Round", goal = self.round[self.stop], speed = cfg.Speeds.Walk }
end
return Brain
-------------------------------------------------- scripts/Server/World/Trial/Warden.luau
local Players, World = game:GetService("Players"), script.Parent.Parent
local Domain, CombatService, EnemyService = World.Parent.Domain, require(World.CombatService), require(World.EnemyService)
local HunterGlow, Pace, WardenBrain = require(Domain.HunterGlow), require(Domain.Pace), require(Domain.WardenBrain)
local Scaling, Catch = require(game:GetService("ReplicatedStorage").Shared.Scaling), require(script.Parent.Catch)
local TICK = 0.1
local Warden = {}

function Warden.create(ctx: any, cfg: any): any
	local own: any = table.clone(cfg.Warden)
	own.Speeds = Scaling.paced(cfg.Warden.Speeds) -- (a harder run: a little quicker)
	local id: any, model: any, brain: any = nil, nil, nil
	local running, seq, visual, pace, caught = false, 0, "Idle", 0, 0

	local function show(state: string, move: number)
		if not model then return end
		if state ~= visual then
			visual, seq = state, seq + 1
			model:SetAttribute("State", state)
			model:SetAttribute("Seq", seq)
		end
		model:SetAttribute("Move", move)
		if move <= 0 then pace = 0 end
	end
	local function bodies(): { any } -- what he is told of the players
		local out = {}
		for _, player in Players:GetPlayers() do
			local c: any = player.Character
			local root, humanoid = c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
			if root and humanoid and humanoid.Health > 0 and cfg.contains(root.Position) then
				local v = root.AssemblyLinearVelocity
				table.insert(out, { id = tostring(player.UserId), at = root.Position, speed = Vector3.new(v.X, 0, v.Z).Magnitude, free = Catch.free(player) })
			end
		end
		return out
	end
	local function tick()
		local at: CFrame = model:GetPivot()
		local action = brain:update(os.clock(), at.Position, bodies())
		local player = if action.take then Players:GetPlayerByUserId(tonumber(action.take) :: number) else nil
		if player and Catch.take(model, id, player, "warden") then -- (his row in configs/Caught)
			caught += 1
			show("Windup", 0)
			task.delay(own.Windup, show, "Strike", 0)
			task.delay(own.Windup + own.Strike, show, "Recover", 0)
		elseif action.goal then
			local to = Vector3.new(action.goal.X - at.X, 0, action.goal.Z - at.Z)
			if to.Magnitude < 0.5 then return show("Idle", 0) end
			pace = Pace.next(pace, action.speed, TICK)
			local at2 = at.Position + to.Unit * math.min(pace * TICK, to.Magnitude) -- (straight on: the way round walls is in 3.3)
			model:PivotTo(at:Lerp(CFrame.lookAt(at2, at2 + to), 0.3).Rotation + at2)
			show(if action.state == "Come" then "Run" else "Walk", action.speed)
		end
	end

	local handle: any = {}
	function handle.start(at: Vector3, round: { Vector3 })
		if running then return end
		id = EnemyService.spawn(own.Id, Vector3.new(at.X, cfg.FloorY, at.Z), 1, cfg.FloorY)
		local entity: any = CombatService.getEntity(id)
		entity:grantInvulnerability(math.huge)
		entity.onSlay = function() end -- (a tester's bow ends anything else)
		running, model, brain = true, entity.model, WardenBrain.new(own, round)
		for name, value in { State = "Idle", Seq = 0, Move = 0, Hunts = own.HeartFrom } :: { [string]: any } do model:SetAttribute(name, value) end
		HunterGlow.put(model, own.Glow)
		task.spawn(function()
			while running do
				local ok, err = pcall(tick)
				if not ok then ctx.warn("warden: " .. tostring(err)) end
				task.wait(TICK)
			end
		end)
	end
	function handle.stop() -- (called twice)
		if id then EnemyService.despawn(id) end
		running, id, model = false, nil, nil
	end
	function handle.state(): (any, any, number) return model, brain, caught end -- (for the checks)
	return handle
end
return Warden
-------------------------------------------------- scripts/Server/World/Trial/Vault.luau
local Players, Shared = game:GetService("Players"), game:GetService("ReplicatedStorage").Shared
local Config, Fixture, Read, Util = require(Shared.Config), require(script.Parent.Fixture), require(script.Parent.Read), require(script.Parent.Util)
local Warden = require(script.Parent.Warden)
local MARKS = "Decorations.Area3.Vault.Marks."

local function mark(name: string): Vector3 return Util.position(Util.find(MARKS .. name) :: Instance) end
local function somebodyAt(name: string, far: number): Player?
	for _, player in Players:GetPlayers() do
		local c = player.Character
		local humanoid = c and c:FindFirstChildOfClass("Humanoid")
		if c and humanoid and humanoid.Health > 0 and (c:GetPivot().Position - mark(name)).Magnitude < far then return player end
	end
	return nil
end
local Vault = {}

function Vault.create(ctx: any, _def: any): any
	local cfg = Config.get("Vault")
	local hunter = Warden.create(ctx, cfg)
	local running, met, opened, pull = false, false, false, nil :: ProximityPrompt?

	local function look()
		local out = if opened then somebodyAt("Out", 7) else nil
		if out then
			ctx.note(("%s is out."):format(out.DisplayName), 4)
			ctx.done() -- (stop() below has run when it comes back)
		elseif not met and somebodyAt("Inside", 14) then
			met = true
			ctx.note(cfg.Met, 4)
			hunter.start(mark("Start"), { mark("Stop1"), mark("Stop2") })
		end
	end
	local function start()
		for _, name in { "Table", "Lever", "Gate", "Inside", "Start", "Stop1", "Stop2", "Out" } do
			if not Util.find(MARKS .. name) then -- never shut the party in
				ctx.warn(("no mark %s (tools/BuildVault.luau): the gate opens without the trial"):format(name))
				return ctx.done()
			end
		end
		running = true
		local gate, lever = Util.find(MARKS .. "Gate") :: Model, Util.find(MARKS .. "Lever") :: Instance
		Fixture.ready(gate, "gate", gate:GetPivot(), 8.6)
		Read.place(ctx, MARKS .. "Table", cfg.Page.title, cfg.Page.sign, function() return cfg.Page.lines end, function() end)
		local p = Util.prompt(ctx.folder, mark("Lever"), "Lever_vault", "Pull", "Lever", cfg.LeverHold, 9)
		pull = p
		p.Triggered:Connect(function()
			if not running or opened then return end
			opened, p.Enabled = true, false
			Fixture.turn(lever)
			Fixture.open(gate)
			ctx.hint("The gate is open. Walk.") -- (over the phase's own line, until the task is done)
		end)
		task.spawn(function() while running do look() task.wait(0.5) end end)
	end
	local function stop() -- (called twice; what lies in ctx.folder stays there)
		running = false
		hunter.stop()
		if pull then pull.Enabled = false end
	end
	return { start = start, stop = stop, dev = { hunter = hunter } }
end
return Vault
```

# The new map: how each thing is to be built

What the engineer's reading of `NewMap.md` found (30 Dec 2026). Lengths in studs. **(T)** = to be tried in Studio before anything is
built on it. Files are in `scripts/Server/World/` unless a folder is named; `...Controller` = `scripts/Client/Controllers/`.

**Order.** The Drowned Yards need five systems that do not exist yet: getting out of water, a level that moves, things that float, a
wake, edges for the dead. The Pest House needs almost none (`Trial/Light` and `Trial/Torch` are whole and unused) and is the first
place every player sees.

## 1. The Drowned Yards, worst first

1. **One trial over two numbers.** Past z -480 `areaAt` (AreaService:232) answers 3: the corner writes KITCHENS, TrialService:460
   begins row [3], loot takes depth 3 (LootService:397). `finish` clears its own number only (TrialService:240): gate 3 stays shut.
   AreaService:754 hangs a portcullis in passage 2; `clear(2)` lights a camp in the lake (CampService:425); WinchService:838 starts
   by itself; `passageOf(ctx.area)` is the wrong gate.
   *Do:* never renumber. `configs/Castle`: `Joined = {[3]=2}`, `NoGate = {[2]=true}`; `areaAt` ends with `Joined[index] or index`;
   754 skips NoGate; CampService leaves quietly without a gate. `configs/Trials[2] = {ownsWaves=true, clears={2,3}, ...}`; `finish`
   clears both (experience and skins hang on each: RunStatsService:249, WeaponSkinService:145); row [3] goes; `WinchService.Start`
   returns when Trials[2] exists. The way out is a constant, 3.
2. **The levels.** Terrain is cells of 4. 12.5 is a cell one eighth full: does a body on a deck just above it swim? (T) 4.5 is 2.5
   deep: nobody swims, all run at 24, and the rule is dead for a third of the place.
   *Do:* 12, 8, dry: whole layers, two wheels. The server owns the water; what a client writes may be lost when ground streams in
   again. Ten writes, one a second, of `Terrain:WriteVoxelChannels` with `LiquidOccupancy` alone, 10,000 cells each (T: phone); the
   last `ReplaceMaterial(Water, Air)` (`tools/BuildForest`:363), never `FillBlock(Air)`: the ground, y 2, lies mid-cell. Nobody asks
   the terrain how high it stands: `Shared/World/Lake.luau` answers `level(now)` and `contains(p)` from Workspace attributes
   `LakeFrom`, `LakeTo`, `LakeAt`, `LakeFor`.
3. **Nobody gets out.** Jump height is 3.82 (`configs/Movement`:53): an edge more than about 2 over the level is a wall (T); upper
   floors lie at 15.2. Roblox swims where the eyes look: a glance down and you are under the float. The eyes lie on the surface: the
   picture flickers (T).
   *Do:* first what needs no code: at every island a slope into the water, at most 45 degrees (fallen roof, leaning door); at 8 the
   houses' inside stairs do it (`tools/BuildWards`:973). Then `Controllers/SwimController`: it holds the body at the surface, eyes
   0.7 over it: no diving, no picture under water. Space or W against an edge: ray 2.6 ahead, ray down from 6 above; top at most 5.5
   over the level, 5.2 of headroom: carried over in 0.55 s by the client. Run and crouch do not ask about water
   (`Services/MovementService`:256, CrouchService): end both on `Swimming`. No swimming animation: black water hides it.
4. **Gaps.** A level jump covers 6 walking, 9 running. But Q works in the air (MovementController:98-104 does not ask): jump + Q
   covers 15, from 4 higher 17. Floats over less are decoration. *Do:* step 5, run 8, dash 13 (teach it), float or plank from 20.
5. **The dead.** Their rays ignore water (EnemyAIService:338, 380) and they may drop 40 (124): one who sees you walks over the eave
   (625) and is, one frame later, ten lower on the lake's bottom, walking on. Routes take water for ground (575: no `Costs`);
   between roofs there is none, and the failed search repeats every 0.9 s. Thatch is 50 degrees (`tools/BuildWards`:719), the
   pathfinder stops at 45. EnemyService:215 stands a body without `floorY` on the water. No blow moves anyone: `Knockback` in
   `configs/Weapons` is used by no service.
   *Do:* they stand on flat boards only. `maxDrop` in `Tune` (980), 2.5 here, handed to `floorUnder` (376): it stops at the edge and
   reaches. `Costs = {Water = math.huge}`. Detection 26, leash its roof. Over the edge only through the trial: `hold`, an arc of 0.4 s,
   rings, taken after 1.2 s; a blow (`CombatService.DamageDealt`) on one within 3 of an edge does it.
6. **The fallen lie on the water.** `DeathService.layDown` (275) casts without `IgnoreWater`: anchored on the surface, hanging in the
   air after the drain; a friend must swim within 10 (393), the lifted one wakes in the water (407). The paid waking is camp 1, up to
   500 back (CampService:387).
   *Do:* at the catch the trial writes `LieAt` (nearest dry edge) on the character; `layDown` uses it before the ray. After each wheel
   `setRespawnPoint(ledge)`.
7. **The wake** is a point on a plane, no pathfinding: straight on; at a house it dives and comes up beyond. `Domain/DrownedBrain`
   (pure), `Trial/Drowned`: one model right under Workspace with `Hunts = 55` (DreadController:174), its body hidden below; lift its
   pivot to the level before `Catch.take`, which keeps the hunter's own height (Catch:65). `Controllers/WakeController`: two Trails
   (`FaceCamera` off, width growing), rings, a low black back above 30 a second.
   Fair: wanders at 9, never nearer than 60 to dry people; notices in 0.6 s; 26 to a splash, 44 at full: a slip gives 2.3 s, getting
   out takes 1.1. In the water = root under level + 0.8 for 0.25 s. After a catch away for 20 s. One lure in 15 s, or one archer ends
   the game.
8. **Arrows** do meet water (ProjectileService:366, `IgnoreWater` unset) and stick in it for 6 s (445); `onLanded` does not say what
   was struck (448). *Do:* at `hit.Material == Water`: `retire(shot, nil)`, splash, material as fourth argument.
9. **Floats** moved by each client are sound if each property has one writer. Server: who stands there (10 Hz), `Since`, `Under`,
   `CanCollide`. Client: CFrame only, from `home`, `level` and `Since`, in `PreSimulation`. Only up, down and tilt: an anchored part
   carries nobody sideways. 36 of them; top 0.9 over the level, sink 0.6, tilt 4 degrees; bears 6 s, knock at 4.5; gone 3, back
   after 8. The builder measures where each rests at 8 and dry.
10. **The wall** is long single pieces, x -130 to 188 (`tools/BuildBattleground`:640-656). `buildBreach` (`tools/BuildForest`:443)
    splits such pieces already: turn it to x; between the buttresses at -2.8 and 60.8 open 2 to 56. Mode "resize" rebuilds every
    cross wall (928): let it skip this one. Dam at least 8 thick, court z -230 to -262.
11. **The view.** 8,271 parts today, now all seen at once: at most 4,500. The far fires go out beyond 120 to 150 (`TLK_Lod`): tag
    `TLK_Glint`, far 520. Close the cellar's mouth: a dry hole under a lake. Album pictures at y 6.5 go upstairs.
12. **The wave.** The server cannot push a body the client owns: `LakeEvent {kind="wash"}`, the client throws itself 30 a second for
    0.3 s; the server reads the player's `Crouching` at the strike.
13. **The run.** 280 long: the best runner needs 14.5 s, a walker 17.5. The beast does 18.5 a second and starts 34 behind: the walker
    is caught at 220, the runner has 46 to spare, on Hard (x 1.1) 19. Gate: down by `setOpenFraction(3, ...)`, never `lock`
    (AreaService:595): the next `clear` pays and builds the camp twice. Whoever lies inside when it falls wakes at the camp for nothing.

## 2. The three hard ones

**The ride.** No seats, no physics. Both halves exist: IntroService:197 anchors bodies in a `ScenePose` ("sit" is one),
EngineController:196 draws by server time. `Shared/World/Ride.luau`: `at(t) -> CFrame` from points the builder saves. The server
anchors the riders, writes `RideAt`, moves their `ReplicationFocus` part along twice a second, sets them down at the end. Every client,
each frame, places cart and riders by `PivotTo(Ride.at(now) * seat)`. Traps: one server write to a root meanwhile is a jump on every
screen; beams are judged by `Crouching` at the beam's time, 0.25 s either way, and cost a jolt, not a life; the eyes take a third of
the cart's roll, none with `ScreenEdges.still()`. 22 s, not 40.

**The mirrors.** Not ViewportFrames. Each client clones the characters within 60 (`Archivable`; no scripts, no Animator; Humanoid with
`EvaluateStateMachine` off, so the clothes stay), anchors every part and moves them with `BulkMoveTo`: the left hand's part takes the
reflection of the right one. In the glass's frame P (x through the glass), components of `P:ToObjectSpace(cf)` give
`P * CFrame.new(-x,y,z, r00,-r01,-r02, -r10,r11,r12, -r20,r21,r22)`. Traps: your own body is invisible to you, so the clone's
`LocalTransparencyModifier` must be 0; lanterns need a twin; the second corridor comes from the same function, of pieces alike left and
right, without writing; glass solid; in a folded hall the twin needs the room of the next fold. A reflection that disobeys is the same
from a buffer 1.5 s old: nearly free.

**The statues.** `DataStoreService` (MemoryStore forgets after 45 days): eight keys, each a ring of twelve `{userId, pose}`,
`UpdateAsync` once per lost run (`DeathService.onRunOver`), one key read at start. Ids only; names fresh (`Hub/BoardService`:83). Body:
`buildAvatar` (`Hub/NpcService`:49) and `squared` (`Services/AvatarService`:46) go into `Domain/Likeness.luau`, one at a time in
`pcall`; then Shirt, Pants, BodyColors, face and SurfaceAppearance off, textures emptied, Slate, grey; posed by writing part CFrames,
anchored, Humanoid out. Traps: heavy hats (at most 12 near); accounts that are gone; erasure requests; a setting to refuse; in Studio
the store is empty: test ids. **(Decided after the other critic: only yourself and your own party, at most six, no strangers and no
store at all.)**

## 3. The others in short

- **Pit:** 230 across does not fit: between the wall feet are 231, the gate towers reach 18 in, the camp needs 16. Make it 230 x 180.
  Floor at -40 leaves 8 of earth. A light reaches 60 (T): the beam is a drawn cone with a second light where it falls.
- **Pest House:** BarricadeService:645 off; every spawn with `floorY`; the strange shadow is a picture on the sheet, not a real shadow.
- **Rows:** 9,663 parts: halve first. The lantern cannot be covered today. Seven women are one brain with seven states.
- **Throne:** a new file, do not bend `King.luau`; `Fixture.fall` drops the roof.
- **The train that remembers:** opening areas 1 to n by `clear` pays experience and skins and lights every camp: AreaService needs a
  silent opening.

## 4. Cut, dearest first

1 a new body and gait for the thing in the mud: take `Domain/CrawlerBody`, white, 1.5 as big; 2 the third drop; 3 44 of the 80 floats,
the barrels to push in; 4 half the ride, the leaning, the pit's collapse (eight pieces and dust); 5 a whole hall of mirrors: three
stretches of 50; 6 one too many at every camp: two; 7 the real voice: few have it, so no rule may need it. Keep: the first showing,
`LieAt`, the boat with the candle, the disobedient reflection.

**New beside those named:** configs/Yards, Trial/Yards, Controllers/FloatController, tools/BuildYards. **Also changed:**
configs/Enemies, configs/Caught, Net, FrightController.

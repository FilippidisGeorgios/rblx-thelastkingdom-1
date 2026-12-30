# The new map: how each thing is to be built

What the engineer's reading of `NewMap.md` found (30 Dec 2026). Lengths in studs. **(T)** = to be tried in Studio before anything is
built on it. Files are in `scripts/Server/World/` unless a folder is named; `...Controller` = `scripts/Client/Controllers/`.

**Order.** The Drowned Yards need five systems that do not exist yet: getting out of water, a level that moves, things that float, a
wake, edges for the dead. The Pest House needs almost none (`Trial/Light` and `Trial/Torch` are whole and unused) and is the first
place every player sees.

## 1. The Drowned Yards

**Built** (30 Dec): [DrownedYards.md](../systems/DrownedYards.md) tells how it is. What the reading had warned of, and what became of it, for whoever builds the next one:

1. **One trial over two numbers.** Nothing was renumbered. `configs/Castle`: area 3 is joined to 2, and 2 has no gate; the row `[2]` of `configs/Trials` has `clears = { 2, 3 }`; the way out is a constant, 3. The same way serves the next two
   areas that become one.
2. **The levels.** Any height is possible, not only whole cells: 12, 7 and none. A body on a deck 0.3 over the water does not swim.
3. **Getting out**: `SwimController` with `Shared/World/Ledge`; no slopes were needed.
4. **Gaps**: 6 walking, 9 running, 13 to 15 with a jump and Q.
5. **The dead** stand on flat boards; `maxDrop` in `EnemyAIService.tune` keeps them on their roof.
6. **The fallen** lie where `LieAt` says (`DeathService`), never on the water.
7. **The wake** decides nothing: brain on the server, picture on each screen.
8. **Arrows** end in the water and tell `ProjectileService.onLanded` what they struck.
9. **Floats** have one writer to a property: who stands on them the server, where they lie every screen.
10. **The wall between the yards** was cut into pieces for the breach.
11. **The view**: 4,757 parts in the place of 9,100.
12. **The wave** is an event to the one it washes away.
13. **The run**: the beast starts never nearer than 38 and never farther than 56 from the nearest of them.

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

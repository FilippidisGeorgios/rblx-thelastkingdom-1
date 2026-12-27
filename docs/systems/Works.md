# The works: four areas where something happens (built 0.65.0, 2026-12-27)

The developer about areas 3, 5, 7 and 8: cooking is dull, nobody wants bodyguards or people to lead about, "you only burn a door and kill some dead". So the errands were
taken out and each of these areas got **one big thing that you work with your hands while the dead come**. The old trials are kept in `configs/RetiredTrials`; nothing reads
them. **No bodyguards, no escorts, no cooking, ever again** (the developer).

One line on the screen always says what to do now. One player can do every one of them.

## 1. Area 3, the kitchens: the supper bell (`Trial/Supper`)

Ring the bell and every dead one in the yard comes to eat: they climb out of the ground in **three courses**, the last with something heavy. Round the bell hang **four
cauldrons of burning fat**: pull a chain and it goes over on whoever stands before it (fire 15 by 10 studs, 7 seconds; full again after 14). After the third course the gate
opens. The cellar with its hoard is still there for who looks for it.

## 2. Area 5, the smithy: the ram (`Trial/Ram`)

A ram on wheels stands by the smithy. **It rolls by itself as long as somebody stays by it and none of the dead is at it.** They come four times to hold it. At the
timber gate: three swings, and it breaks. On the side, never needed: the forge (one of three tempers, now a grindstone, a pointing file and a heavy pommel), wood, the mine.

## 3. Area 7, the Rows: home (`Trial/Home`)

The street is quiet. **Somebody is humming.** The song leads to a house with a candle in its window: the house where the player was born. The mother stands at the back window
with her back to the door; come near and she is gone like smoke. "You came home." On the bed lies the wooden horse. Take it: the bells ring, the houses wake, and the gate
rises in 32 seconds while you hold the street.

## 4. Area 8, the inner ward: the breach (`Trial/Breach`)

The way out is buried under a fallen wall. The siege engine: **lift the arm** once, then three times **wind, load, pull the pin**. Each stone takes a third of the heap; after the first and
the second something comes. Climbing the fallen tower keeps you out of reach for a while.

## 5. How it is made

- `configs/Works.luau`: every number and place. Groups are counted for one player; `Trial/Horde` multiplies by the party and the depth (`flat` ones only by the party).
- `Shared/Anim/WorksMotion` says how a thing moves, `Client/Controllers/WorksController` draws it on each player's own machine. The server only says what was done and when.
- The dead climb out of the ground (`Trial/Rising`) so that nobody sees them appear.
- `tools/BuildWorks.luau` sets it all down from the same numbers; the models are `tools/blender/make_works.py` (`ServerStorage.Assets.WorksKit`).
- Tests: `Tests/Works.spec`. Played in Studio by one body: all four from start to open gate.
- **Not tried:** two or more real players; whether the numbers of the dead feel right to a person.

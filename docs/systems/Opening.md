# The opening: the film of the first join (2026-12-25; made again 2026-12-28)

What the developer asked for: every player who joins for the FIRST time sees a film before the game, 20 to 40 seconds, that cannot be
skipped. It begins two seconds after everything has loaded; until then the screen is black or a loading screen.

**What it tells** (39.4 seconds, seven spoken lines): Asterfall at its best, in the last light; the company marching out against the sun, the player
among them with their own body; black ("You did not come back"); the King who goes down to the well under his castle and reaches into its light; a
pillar out of the castle and a wave of light that kills the wheat and puts out every window; a hand out of the earth, and the dead on the bridge with the
light behind them; "Forty years later"; the lobby, from over its roofs down to the player's own back, and the name. Black, and their eyes open.

How it is filmed (lens, faces, light, what the engine does late): `Films.md`.

## Who does what

| Part | Where | What it does |
|---|---|---|
| The content | `configs/Opening` | every shot (time, camera, light, who is in it), every line, sound and word on the screen |
| Who sees it | `Server/Domain/Opening`, `ProfileSchema` (version 7) | `shouldPlay`, `begin`, `finish`; three tries at most, then never again. A new film (`configs/Opening.Version`, now 2) is shown to everybody once more |
| The server | `Server/Hub/OpeningService` | says "play" or "none" to the player, hands over the stage in their own `PlayerGui`, writes it down |
| The stage | `Shared/Opening/Stage`, `Walkers` | castle, ground, wheat, crows, flags, light, people; `restore` and `destroy` leave nothing behind |
| The player's machine | `Client/Controllers/OpeningController`, `UI/OpeningUI` | builds behind the loading screen, plays, gives everything back |
| The loading screen | `ReplicatedFirst/Loading` | waits for the film, gives way to its black, says `TLKScreenGone` only when it is over |

**Attributes.** `TLK_HasOpening` (ReplicatedStorage: this place has a film), `TLK_Opening` (player: `play`, `none`, `done`), `TLKOpening`
(ReplicatedFirst: `building`, `ready`, `playing`, `over`), `TLKOpeningGo` (`true` play, `false` too late).

**In Studio** nobody is new or old: it plays only while the Workspace attribute `PlayOpening` is ticked, and no profile is touched.

## How the stage is made

1. Forgotten Lands: `tools/PackOpening` takes from our own castle only what a ray from one of the camera's places hits, and the ground under it
   column by column. `("upload")` sends it to the group. `tools/PackOpeningDead` does the same for the dead alone (`TheDead[..].body`), and
   `("upload", { "living_king" })` for the King (tools/zombie/Cast, recipe `living_king`: one skin, a grey beard, a low crown).
2. `tools/blender/make_opening.py`: wheat, mountains, a crow, the room of the well (`assets/Models/opening/opening.glb`).
3. Kingdom Hub: `tools/LoadOpening` fills `ServerStorage.Assets.Opening` (Rojo does not own it; safe to run again).
4. The seven lines are spoken by one voice (`assets/Audio/Opening`). They were trimmed and evened out before upload.
   Since 0.60.0 the calmer cut of the same takes is played (`opening_calm_1..7`, made by `tools/sounds/calm_voice.sh`: 5 to 10% slower,
   a longer breath between sentences, softer highs) and a little lower (`Voice.Volume` 1.5 -> 1.28).

## The King at the well (0.60.0)

He used to be forty pieces with a cloak moved by hand behind them, and looked it. Now he is one body, and what he does is written in
`configs/Opening.King` as moments, `{ when, what }`, measured from the middle of the well:
he comes down slowly with his hands at his sides (walk `regal`, only his) -> stands over the light and looks down -> the right hand goes out, half
closed, stops short of it and draws back a little -> goes on and opens, and the light comes up to his fingers in thin threads -> the left hand
too -> he looks up, both hands shaking: now it has hold of him -> white.
`Walkers`: `hands[side] = { at, fingers, palm, elbow, weight }` leads a hand of anybody in the film, `open[side]` its fingers. The crown has a
colour of its own for this light (`King.Gold`): the gold of the castle turns green in it.

## What it taught us

- A `TerrainRegion` in a folder that is replicated arrives EMPTY: the ground is written out as text and built by the client.
- `PreloadAsync` takes things, not ids: an id handed over as text is fetched as a picture, and a mesh or a sound is refused.
- `PreloadAsync` does NOT fetch the pictures of a `SurfaceAppearance`. They come when the thing is drawn. So each shot is drawn once behind
  the loading screen, and since 2026-12-26 the bodies of the dead are too (`Loading.standBodies`, `EnemyService.layOutBodies`).
- The film has a clock of its own that never jumps: a long frame makes it wait, it does not skip.
- Whoever is not in a shot waits under the ground: moving a body is free, bringing it into the world is a hitch.

## Not tried yet

A real first join in the published game (Studio does not touch the profile), a phone, a slow connection.

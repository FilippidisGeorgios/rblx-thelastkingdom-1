# Sound: what is heard, from where, and how loud (built 0.52 to 0.55)

Every number of a sound lives in a config; no code names a clip.

| Config | What it holds | Played by |
|---|---|---|
| `configs/Audio` | the world under everything, blows, steps, the siege engine, the things of a room, the screen's own sounds | `Client/Controllers/AudioController`, `EngineController`, `FixtureController`, `Client/UI/Sfx` |
| `configs/Catacombs.Sounds` | the Doctor's step, the axe, "he has heard someone" | `Server/World/Trial/Cue` |
| `configs/Forest.Sounds` | the hunting horn, a fire catching, oil poured, the Huntsman's step and blade, the far gate | `Server/World/Trial/Cue` |
| `configs/PestHouse.Sounds`, `.Nurse.Hum` | a candle and a torch that take fire or go out, the four fires, the window, the wind, a blanket, her shriek; her song, a looped sound on her head that ends at 64 studs | `Server/World/Trial/Cue`, `Trial/Nurse` |

## 1. How loud: measured, not guessed

`tools/SoundMeter.luau` plays a clip silently into an AudioAnalyzer and reads its loudness every frame: the peak, the mean, and the
moments it strikes. **A volume is the loudness wanted divided by the clip's own peak.** Aimed at (peak x volume): the world 0.03,
steps 0.06, a swing 0.3, a blow 0.4, the letters 0.45, the title and the lightning 0.4 to 0.75.

- `Start` skips a clip's silent lead, so the sound lands with its moment. `Cut` lets it die away after so many seconds.
- In a `Cue`: `From` and `To` play only those seconds of the clip.
- **What the developer decided** (2026-11-15): the letters medium to high and even; ~~no sound of the dead~~ (changed 2026-12-27: 3b); boot steps very quiet; no
  blade at the start; the crack of the lightning with the white flash.

## 2. The things a hand moves (0.55)

The server says only that a thing was touched and when; each player's own game draws it and sounds it, at the thing itself, at the
right moment of the movement (`Shared/Anim/FixtureMotion`: a lid creaks at once and knocks when it falls back; a bell sounds at each
of its strokes, each softer than the last).

`KeyIn KeyTurn LidCreak LidKnock LeverThrow BellStroke RopePull RopeFall BellowsBlow BeamFall StoneFall DoorIron DoorWood DoorKnock GateRise GateStop`

One who comes in the middle of a movement does not hear its beginning.

## 3. Our own sounds, made from nothing

| File | Made by | What it is |
|---|---|---|
| `assets/Audio/bell_deep.ogg` | `node tools/sounds/bell.js` | one stroke of a cast bell: the hum, the strike, the sad third, the fifth, thin ones that go at once; two of each a hair apart; the clapper; a long stone passage |
| `assets/Audio/horn_hunt.ogg` | `node tools/sounds/horn.js` | a cow's horn, two notes, far off among trees |

Both need ffmpeg on the PATH. The rest are Pro Sound Effects clips from Roblox's licensed library (free in any experience).
Every id is in `assets/manifest.json` when it is ours.

## 3b. The dead (0.64.0)

The developer asked for it on 2026-12-27: "more real, and a splat, as if one heard blood, but weak". Only heard, never seen.

| In `configs/Audio` | When | Loudness measured |
|---|---|---|
| `DeadMoan` | now and then, one of the dead within 44 studs of the ears | 0.21 to 0.24 |
| `DeadHurt` | a blow or an arrow goes in (6 times in 10) | 0.23 to 0.28 |
| `DeadLast` | one falls | 0.19 to 0.20 |
| `DeadWet` | under the blow, not on plate | 0.14 to 0.15 (the blow itself 0.41) |

The voices were made with ElevenLabs and cut by `tools/sounds/dead_voices.sh`; the wet sounds are our own, made by `tools/sounds/splat.js`. Files in
`assets/Audio/Dead`. **ElevenLabs' free plan normally does not allow use in a game that earns money** (the Storyteller's voices too): settle it before
anything is sold. Nobody has listened to them yet.

## 3c. The works, and the axe (0.65.0)

| What | Loudness measured (peak x volume) |
|---|---|
| The supper bell and the bells of the Rows | 0.62 |
| Fat going over, a watch-fire catching | 0.46, 0.56 |
| A gate rising | 0.48 |
| The mother's song, at 26 studs (`assets/Audio/lullaby_hum.ogg`, and `lullaby_lute.ogg` for the album, `node tools/sounds/lullaby.js`: ours) | 0.47 |
| The hunting horn | 0.56 |
| The Doctor's step | 0.68 (the developer likes that it is heard) |

**The axe on a tree is 30% quieter** (`Trial/Chop`, 0.7 of the blow), as asked.

## 3d. The bow, the blade, the heart (0.67.0, written, nobody has heard them in the game yet)

| In `configs/Audio` | When |
|---|---|
| `BowDraw` | the string comes back: played as fast as THIS bow is drawn, and cut off the moment it is let go or let down |
| `BowLoose` | the string goes |
| `Draw` | the sword leaves the scabbard (0.25 became 0.4) |
| `Swing` | each cut has its own pitch: the heavy one from above deepest (0.84), the thrust highest (1.18) |
| `BladeStone` `StoneChip` `BladeWood` `BladeEarth` | the blade meets the place itself |

**The heart** (`configs/Catacombs.Dread`, `DreadController`): heard for anything that hunts and is near, not for the Doctor alone. 62 to 150 beats a minute; with each beat the
edges close in, the picture draws together by 1.4 degrees, the flame dips and the pad knocks. Two ways are written, and one of them goes once Studio has been measured: beat by beat with a
clip of ONE beat (`Heart.Beat`), or the library's long clip with the picture following its loudness (what plays today).

## 3e. The Pest House (0.67.0, written, nobody has heard it in the game yet)

Every sound is a clip the game already had, at another speed: nothing was uploaded. The volumes are taken from the places where the same clips were measured (a fire that catches 1.1, as in the
wood; a small bell 2.15 times as fast, as the supper bell). **Not measured with `tools/SoundMeter.luau`:** the window (`Boards` with `Wind`) and the last fire (`Shout`, 1.6).
Stand-ins that want a sound of their own: her humming (the lullaby, slowed to 0.72), the small bell, the wind, the window that breaks, wet linen, a child who says "Papa".

## 4. Not done

- **No person has listened to all of it yet.** The numbers are measured; the taste is not.
- Music. A sound for the prompt's hold.

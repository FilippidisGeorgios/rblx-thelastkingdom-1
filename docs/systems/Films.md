# The films: how our scenes are made (0.66.0, 2026-12-28)

What the developer asked for: "fantastic films. I want everybody who sees them to say wow", never boring, with a feeling in them.
There are two: **the opening** (`Opening.md`, 39 seconds, once for every player) and **the album** (`Album.md`, twelve scenes in four
chapters, and "The whole story", a little over four minutes). They are not videos: they are acted in the game, on the player's own machine,
and everything is put back afterwards. This page is what the two have in common.

## 1. What we hold to

1. **Shots, not one picture.** A scene is three or four short shots: where we are, who feels what, and the one thing it is about (a hand on a
   cheek, a crown on a child's head, a candle).
2. **The camera is a person.** It goes through all its places in one curve, breathes a little, and never stops at a corner.
3. **A face says it.** People blink, their eyes go to whom they speak to, and a look changes in its own time.
4. **One light to a picture**, with a colour against it: candle and moon, evening sun and snow, the cold light of the well and a torch.
5. **Something hangs in the air**: dust in the light, snow, sparks, breath. An empty air looks like a model.
6. **Few words.** One line under a picture. Nothing explains what can be seen.
7. **Black is a shot too.** "You did not come back" is heard over black.

## 2. The parts (all in `ReplicatedStorage.Shared.Film`)

| Part | What it does |
|---|---|
| `Lens` | the way of the camera: keys `{ share, eye, aim, fov, roll }`, one curve through all of them, a pace, the hand that holds it, and the framing for a narrow screen |
| `Face` | looks made of the engine's `FaceControls`; blinking; eyes that follow. A head that cannot move is left alone |
| `Hands` | puts a palm exactly where it has to be and closes the fingers. After the pose, before the frame |
| `Air` | motes, sparks, snow, breath, a shaft of light, the northern lights, a flame (64 pictures of a real one) |

Who uses them: `Shared/Album/Scene` + `Client/UI/AlbumFilm`, and `Shared/Opening/Stage` + `Client/UI/OpeningUI`. What happens in a scene is
data: `configs/AlbumFilm`, `configs/Opening`.

## 3. The pictures they are finished with

`assets/UI/film`, made by us, every one of them in `assets/manifest.json` (`film_*`):

- `node tools/fx/film.js <folder>`: the dark edges, the grain, the dust, the glow, the candle, the leaf, the soft speck, the northern lights.
- `node tools/fx/skies.js <folder>`: a painted night and a painted evening.
- `tools/blender/make_fire.py`, then `node tools/fx/flipbook.js`: the torch and the camp fire.
- `curtain.png` is `aurora.png` without its colour (ffmpeg, `hue=s=0`): the ring of light in the opening.
- `tools/LoadFilmThings.luau`: the small things of the album's scenes (crown, drawing, torch, snow cap, wax candle, the tree that passes).
- A print of the album is a capture of its own scene at its first moment: `node tools/ui/album.js print <capture> <name>`. **Change the beginning of a
  scene and its print has to be taken again**, or the print no longer lies on the scene.

## 4. The music

The song of the album is our own (lute, and the mother's voice twice: over the bed, and forty years later). Three pieces between them, and
the two of the opening, are from the Creator Store (APM, free to use there). **They were chosen by what is written about them and by
measuring** (`tools/SoundMeter`, a spectrum), not by ear: the developer's ear has the last word. Loudness of a finished film is measured on its
recording: mostly -20 to -30 dB, no blow above -13.

## 5. What the engine taught us

- **Lights come late.** After the camera jumps to a place far away, its lamps appear up to a second later and their shadows up to two and
  a half. Until then the place is lit flat and white. So: black over the first second (`hold` in `configs/Opening`), and a strong lamp starts almost out.
- **Lamps far from the eye are left out** by the engine, and by our own `DetailLodController`. A film that sees a whole place at once asks for
  more with `DetailLodController.setFilm(3)`; the lamps of a film's own stage are never touched by it.
- **A lamp that moved far away stays standing** in the picture for seconds. Moving lights stay near the eye.
- A sky of our own is black when the clock says night: the night is lit with the clock at 9.4. A new sky needs about 0.4 seconds.
- Bodies with `AnimationConstraint` joints show their pose only in Play, never in Edit.
- A new colour of the terrain makes all of it be built again: one set of colours for a whole film.

## 6. How a film is looked at

- The opening: tick the Workspace attribute `PlayOpening` in Studio and press Play (it counts only in Studio).
- The album: Play in the lobby, `E` at the book. In Studio it is always whole.
- To judge it: record it (Studio's recorder, 30 seconds at a time) and lay its frames beside each other. A still hides what jumps.

## 7. What nobody has seen yet

A phone, a weak computer, a slow connection. A real first join. And nobody has *listened* to the music and the sounds with their own ears.

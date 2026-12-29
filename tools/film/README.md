# How the advert film is made

The film for TikTok and YouTube and the pictures for the game's page are drawn in Blender from **the game's own castle**: the place file on
this computer is read, stone by stone, with its lamps and fires; the dead are the bodies of the game with their own bones. Nothing is asked of
Roblox, nothing is uploaded. What is told and when: `docs/plans/Trailer.md`. It is a *cinematic*, not a recording of play, and is to be called one.

Everything heavy lies in a work folder outside the repository, called `W` below (it was `%TEMP%\film`). `B` is
`"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup --python-exit-code 1 -P`.

| step | command | what it gives |
|---|---|---|
| 1. the castle | `node tools/film/export_place.js <place.rbxl> W/castle` | parts, meshes, earth, lamps, fires |
| 2. the bodies | `node tools/film/export_bodies.js <place.rbxl> W/found.json W/bodies.json` | where each piece of each of the dead sits |
| 3. the valley | `B tools/blender/render_road_home.py` | `W/road/road.blend`, the picture of the loading screen |
| 4. the shots | `B tools/film/shots.py -- W gate yard doctor ...` and `B tools/film/valley.py -- W/road/road.blend W/shots child castle window title` | `W/shots/<shot>.blend`, some seconds each |
| 5. to look | `B tools/film/peek.py -- W/shots/gate.blend W/peek 0,60,120 0.35 12 both` | a few small pictures |
| 6. the pictures | `B tools/film/render.py -- W/shots/gate.blend wide W/frames/wide/gate 0 9999 1 24` | every picture of the shot; those already there are not drawn again |
| 7. the words | `node tools/film/words.js W/words` | the letters as pictures |
| 8. the sound | `python tools/film/sound.py W/score.wav` | music and sounds, all reckoned, nothing borrowed |
| 9. the cut | `B tools/film/edit.py -- W/frames W/words W/score.wav wide out.mp4 40` | the film (Blender writes the MP4 itself; there is no ffmpeg on this computer) |
| a single picture | `B tools/film/still.py -- W/shots/fight.blend Wide 0 out.png 3840 2160 128 eevee` | for the game's page |

`cut.json` holds the seconds of every shot, every word and every stroke of the drum: pictures, words and sound all read it, so a change there
moves all three.

## What cost time, so that it does not cost it twice

- **Lamps in the mist show as glowing balls.** They must stand exactly in their flames.
- **"Shadow buffer full" is not harmless.** The shadows that find no room are missing in one picture and there in the next: the light jumps.
  `stage.ready` gives them room and makes the shadows of small lamps coarser. After every look: no such line may stand in the log.
- **The moon stands behind what one looks at.** Then there are rays, edges and dark shapes; with the moon behind the camera everything is flat.
- **An arm that reaches is made with `figures.Figure.arm()`**, never with raw turns: raw turns gave dancers.
- **A hand on a haft** is closed by `Figure.hold()` (every joint of every finger is laid on the circle round the haft, the thumb comes over from the other
  side) and put there by `shots.arm_hold()`. Never with raw turns about x: the fingers of these bodies bend round the line from the index to the little
  finger, and turned about x they only spread and tangle beside the haft. `Figure.pose()` lays every bone it is not told about back to rest: key the fingers
  right after `hold()`, or the hand lies open on the haft. A whole figure that holds something takes it with `shots.clasp()`.
- **Trees in the distance** are never thinned with 'decimate': nine in ten of their faces are twigs, and thinned twigs become large hard triangles. `valley.lean`
  makes flat strips of them.
- **Things near the lens must be truly round**: cups and jugs of the game have few corners; `shots.turned` takes them out of the castle's heaps and rounds them,
  `shots.wax` makes the candles new.
- **The bodies have no hips under their clothes**: against a bright mist light came through between the legs. `Figure._core` gives them hips, a seat, arms and a neck.
- **One drawing at a time.** With the graphics card's memory full (three drawings at once) a picture comes out black and Blender says nothing. `render.py` draws a
  picture that is suddenly far smaller than the one before it once more; every shot is looked through with `steady.js` in the end.
- **Bars in the moonlight**: a camera that goes through the shadows of a grating flashes black at each one. Go along the shadows (the moon straight ahead)
  and let the cross bars throw none (`shot_gate`).
- **A film file is proved, not trusted**: a picture taken out of the MP4 differs from the picture that went in by about 1 of 255, and its sound lies where
  the score has it to the millisecond.
- **Fire** is made of sheets that turn to the eye (`castle.blaze`); a camera made after `stage.ready` leaves them standing edge-on.
- **Skin** has folds and stains, no grain: fine grain reads as plaster.
- **A picture of 2560x1440** takes 3 to 5 seconds on this computer. Nearly all of it was shadows of grass and far trees before `valley.thin`.
- **What a phone hears**: its speaker plays nothing under some 300 Hz, so every low note has overtones (`sound.small`).

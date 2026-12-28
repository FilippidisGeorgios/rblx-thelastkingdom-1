# The album: the player's own story in twelve old pictures (built 0.65.0, 2026-12-27)

What the developer asked for: the game should have a story that goes on and is felt; fewer words, more pictures; an album kept for good, at most two
pictures in a run, each player finding their own; and in the lobby the pictures open scenes, until the whole story is acted out: **the player was once a
little child, with a family.**

## 1. The story

The player was eight. **Maud** their mother, **Edric** their father, a soldier of the Company. The King was kind, and sad. One night he called every soldier;
the Company marched north with the last wagon, and the child hid between its sacks. Edric gave them his sword and said "Go home". Forty winters later they
come back, and the candle still stands in the window.

| Chapter | Pictures |
|---|---|
| Home | Supper · The wooden horse · The song |
| The King | The King · The well · The bells |
| The road north | Goodbye · The last wagon · The fire in the snow |
| The way back | The sword · Forty winters · The light |

The castle tells the same story from the other side: area 7 is the house itself (`Works.md` 3), the song of the album is hummed there; the King's scribe in area 9 knows
the player ("It is you. The King kept your drawing to the end.").

## 2. Finding them (Forgotten Lands)

- Each run deals every player **two places of their own**: one in areas 2 to 4, one in areas 5 to 8 (`configs/Album.Places`, 13 of them, all in reach of a hand).
- Only that player sees them, so nobody can take another's. A quiet lute of the same song comes from the picture, and a word on the screen when it is near.
- Whichever is found first, it is **the next picture of the story**: nobody reads the end before the beginning. At least six runs for all twelve.
- It is written to the profile **at once**: a run that is lost afterwards does not take it back. "Play again" deals new places.

## 3. The book (the lobby)

A lectern with the open book and a candle on a cask beside it, at (36, 2, -43). `E`, "Open the album".

- A page for each chapter: what is not found yet is an empty place with four corners. A click on a picture holds it up large.
- **A chapter whose three pictures are found can be watched** (green "Watch"): each picture is shown with its line, and then **comes alive**: the same
  place, in brown and then in colour, with the people doing what they did.
- **Since 0.66.0 each picture is a small film of three or four shots** (`Films.md`): faces that feel, hands that touch, snow, fire, music. The twelve prints
  were taken again from the new scenes.
- When all twelve are found, "The whole story" plays all of it, a little over four minutes.
- Only the player who opened the book sees it. Walking 16 studs away closes it.

## 4. Built where

| What | File |
|---|---|
| Pictures, chapters, places | `configs/Album.luau` |
| The scenes: who stands where, does what, when, from where it is seen | `configs/AlbumFilm.luau`, `Shared/Album/Scene.luau` |
| Rules (pure, `Tests/Album.spec`) | `Server/Domain/Album.luau` |
| Dealing and taking | `Server/World/AlbumService.luau` |
| The lectern | `Server/Hub/AlbumStandService.luau`, `tools/BuildAlbumStand.luau` |
| What is seen | `Client/Controllers/AlbumController`, `Client/UI/AlbumUi`, `Client/UI/AlbumFilm` |
| The lens, faces, hands, what is in the air | `Shared/Film/*` (`Films.md`) |
| The stage | `tools/PackAlbum.luau` (castle), `tools/LoadAlbum.luau`, then `tools/LoadFilmThings.luau` (lobby) -> `ServerStorage.Assets.Album` |
| The book's pages and the prints | `node tools/ui/album.js` |

The picture's `id` is what is saved: never change one.

## 5. For testing

`configs/Testing.WholeAlbum = true` gives a tester a full book in the lobby. Their real album is not touched. While the game is tested with friends
`WholeAlbumForAll = true` gives it to everybody. **Both go off with the rest of the test mode before the game is opened to the public.**

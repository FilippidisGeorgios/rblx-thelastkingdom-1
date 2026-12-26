# The lobby: the last warm camp at the end of the rails (0.56, 2026-12-25)

**The mood in one sentence:** dusk, the last warm camp where the rails end, and beyond them the dark kingdom you are about to ride into.

The place, its ground, its paint, its houses and its fence are the developer's own work; so was the train until 0.63.0 (section 2b). Everything here was done around
them: what was there stays where it was put, and what was added stands in folders of its own, so any of it can be moved or taken out by hand.

## 1. What stands where

| Folder in `workspace.Lobby` | Whose | What it is |
|---|---|---|
| `Buildings`, `Decorations`, `TrainStation`, `NPCs` | the developer | houses, towers, windmill, lantern posts, racks, the platform, the smith, the Storyteller. The engine and the four wagons are `tools/BuildLobbyTrain` (2b) |
| `Chapel` | `tools/BuildLobbyChapel` | a stone chapel south of the square with the five tables of `Spoils.md` 6.2 inside, a bell, a small graveyard |
| `Dressing` | `tools/DressLobby` | `Train`, `Square`, `Market`, `Smithy`, `Board`, `Inn`, `Mess`, `Stable`, `Houses` (inside the two houses), `Far` (the castle on the skyline) |
| `People` | `tools/PlacePeople` | the nine people of `configs/LobbyPeople`. Nobody stands idle in the middle: the Watchman of the Square was taken out on the developer's word (2026-12-26). His body (`watchman`) and his way of standing (`FolkMotion`, `watch`) are kept: he marches in the opening film |
| `ServerStorage.Assets.LobbySpare` | the developer | what was taken out: doubles standing in each other, two leather sofas, a cast-iron range, the old train (`Old Train`). Nothing is deleted; each remembers where it stood |

## 2. What works

| Thing | How | Where in the code |
|---|---|---|
| **The weapon racks** | hold E: take one down, swing or shoot it at the straw men, "1" or E at the rack puts it back. It is out of the rack while it is in a hand | `Server/Hub/PracticeService`, `Client/Controllers/PracticeController`, `configs/Practice` |
| **The board** | three lists (furthest on the road, most dead put down, came home the most) of everybody who ever played, and two notices. Studio never writes to it | `Server/Hub/BoardService`, `configs/Board` |
| **The door and the two chests** of the inn | open and shut | `Server/Hub/HouseService` + `FixtureController` |
| **The bell** of the chapel | rings for every party that leaves | `HouseService` listens to `Lobby.Departures` |
| **The engine** | thin smoke at rest; at a departure its whistle and four seconds of thick smoke | `Server/Hub/TrainService`, `configs/Hub.Train.Engine` |
| **The people** | each at their own work; they look at who comes near and say one line over their head | `Shared/Anim/FolkMotion`, `Client/Controllers/FolkController` |
| **The smith** | his hammer falls on the anvil and the sound is on the blow | the same two |
| **The rings** (forge, chapel, train) | thinner, darker, breathing gold lines | `InteractionService`, `configs/Hub`, `configs/Interactions` |

A practice blow touches straw men only: that file knows no health, gold or experience.

## 2b. The train (0.63.0, 2026-12-26)

Asked for by the developer: "much more beautiful, and medieval". One model of our own, made in Blender: `tools/blender/make_train.py` ->
`assets/Models/train/train.glb`, put on the rails by `tools/BuildLobbyTrain`.

- **The engine:** the boiler is a long oak cask in iron hoops; the chimney a castle tower with battlements and lit slits, smoking; before it a
  portcullis and an iron-headed ram; a bronze bell and dome; cart wheels with bronze hubs; a crown on a shield on its face; a pennant; a lantern.
- **The driver's house:** timber, a shingled roof, arched windows, a bordeaux hanging with the crown, coals burning behind a barred mouth. It can be
  climbed into. Behind it a cart of logs.
- **The four wagons:** oak, with a cover of linen on bent hoops, a bordeaux edge like a tournament tent, benches, hay, sacks.
- **It stands where the old one stood:** same rails, platform, boarding zones, signs and names, so `TrainService` works as before. A boarding player is set
  down on the wagon's own `Floor` (the top of its box is above the linen now).
- **The old train is whole** in `ServerStorage.Assets.LobbySpare."Old Train"`, with the torch of its nose and three stains that lay on its cab.
- 131,756 triangles in 23 meshes, none over 20,000.
- Iron with a metal map is black in this night: the engine's iron is dark **Slate**, which catches the light.

## 3. The light

`Server/Hub/LightService` gives every light its strength by the names of what it stands in, when the game starts. **A light's own numbers in
Studio are not what is seen in the game**: change `configs/Hub -> Lights`. New groups: `Chapel` (first of all, so that its torches are
not the lane's) and `Indoors` (`Dressing.Houses`).

**0.63.0, 2026-12-26, the developer's own number:** all eight fire bowls that stand there now burn at **Brightness 3**, reach 30.
It stands in `configs/Hub -> Lights`, because a number typed on the light itself is overwritten when the game starts. The other lamps are as they were.

**0.62.0, 2026-12-26, asked for by the developer:**

- **Every light reaches about a quarter further and is about a tenth weaker** ("the area they reach a little larger, not brighter").
- **Six fire bowls**: bronze bowls on an iron tripod with a fire in them, as they stood at altars; no more wooden lantern posts. They stand where a
  grid of measurements said no lamp reached: two at the sides of the square, one by the practice yard, one between the smithy and the inn, one
  behind the stable, one in the lane to the east house. Model: `tools/blender/make_firebowl.py`; placed by `tools/LightLobby`, which makes the folder
  `Dressing/Fire Bowls` once and never touches it again. One to drag out by hand: `ServerStorage.Assets.LobbyKit["Fire Bowl"]`; it lights itself.
- **Other ideas for light, told to the developer and NOT built:** low stones with a candle along the paths; embers and ash on the ground where a fire
  was; candles in the windows of the houses; a warm glow from the chapel's door on the ground before it; one pale shaft of moon on the graves.

## 3b. Changing it by hand (2026-12-26)

**The lobby is the developer's to change.** What belongs together is ONE model now (`tools/GroupLobby`): the stall with its bread and its candle,
the tent with its blankets, the well with its bucket. In Studio, in Edit:

- first press **Select** (top left, or Ctrl+1): with no tool pressed, or after opening Terrain, a click picks nothing (this stopped the developer);
- a click on it takes the whole thing; `Delete` removes it, `Ctrl+Z` brings it back; Alt+click takes only one piece of it;
- in the Explorer: `Workspace > Lobby > Dressing` (by neighbourhood), `Chapel`, `People`; a whole folder can go too;
- a full copy as it stood on 2026-12-26 is in `ServerStorage.Assets.LobbyCopy`: copy a thing there, paste it into its old folder, it lands in its old place.

Nothing breaks when something is gone: the game was played with `Dressing`, `Chapel` and `People` all taken out and no script failed. What goes
WITH a thing: the five tables of the chapel are its menus (Stash, Tithe, Reliquary, Altar, Journal); `Dressing.Board` is the three lists on the
board; a straw man can no longer be struck; `Chapel Bell` rings no more. `TrainStation`, `Interactables`, `Invisible` and `Spawn` must stay.

`Lobby` carries the attribute `ByHand`: `DressLobby`, `BuildLobbyChapel` and `PlacePeople` refuse to run while it is there, because they would
put everything back. **Do not clear it without the developer's word.**

## 4. The order of the tools

(History since 2026-12-26: see 3b.)


`PackLobbyFolk` (in the gameplay place, once) -> `LoadLobbyKit` -> `TidyLobby` -> `BuildLobbyChapel` -> `DressLobby` -> `PlacePeople` ->
`LightenLobby` (last: it lets go of pictures and shadows nobody can see). All can be run again. Models: `tools/blender/make_chapel.py`,
`make_camp.py` -> `assets/Models/lobby`.

## 5. What it costs

Measured in Studio on the developer's computer, High, from the square: about 41 frames a second (26 to 46 by place, uneven between runs), 1,000 draw calls and
3,600 for shadows, 2.4 and 7.6 million triangles, 2.5 GB. Before the clean-up the wagons alone carried 40,000 pictures. The dearest thing left is the
shadows. Not measured on a phone.

## 6. Traps

- **A thing can reach a player before its parts do.** The door said "Close" and stood still, because it had been built with no leaf in it.
  `FixtureController` now builds a thing anew when a part of it comes late, and remembers each part's place at rest from its first sight.
- `screen_capture` does not show words that float over a head (BillboardGui); the Studio window does. They were there all along.
- A borrowed prop can come unanchored: the tools anchor everything they put up.
- Hay is straw-coloured **Grass** material: it is green in this light. `TLK_Hay` is the straw.
- DEPART NOW in a test really goes to the other place.

## 7. Not done

- The smith and the Storyteller keep the clothes they have: **no medieval ones** (the developer, 2026-12-26). The Storyteller gets another skin one
  day, on their word.
- The smith's bench still lists the axe and the mace, which the profile shows as "Locked".
- Never tried with several real players at once, on a phone, or with a gamepad; nobody has listened to the new sounds with their own ears.
- The board's lists are empty until the place is published and somebody plays.

# Where we stopped, 30 December 2026, afternoon (read this first)

**The developer's newest words (30 December, 15:36):** no false hands ever, only the avatar's own; the shield as it is, low in the left corner, straight, its top a little above the
life bar, a small gap before the bag; of the sword only the ANIMATION matters. Then: Catacombs, wood, something better in the place of the kitchens, new mechanisms, the story, new areas
(some go out, some come in, some are joined two in one), new ideas. Their big message is to be read again before each piece.

- **Shield: done, seen in Studio in play** (at rest and raised, wide screen). `configs/Shield.luau` Places.Eye, `ViewArms.framed`. Not yet seen: running, the other two shields, a phone.
- **Sword: the four cuts of your own picture written anew** (`SwordMoves.EYE`): the blade stays in the picture through the whole cut (before, only the handle was seen). Tests 16/16. Seen only
  as drawn strips (`node tools/sword/film.js out.html "sword_fell;sword_fell>sword_back@0.6"`), **not yet in play**. Next: look at it in play, the third cut's wind-up (the handle alone at the top), the streak
  behind the blade (a little stronger), then the way home after a cut.
- **The eight writers of the frights have ended**: all their tests are green one by one (A 31, B 61, C 159, D 28, E 61, F 39, G 181, H 125). To do: look at their strips, their wishes for shared files
  (theatre.js: calm; BuildTombs lines 739 and 757: lids and coffins lean the wrong way), all specs together, types, each fright once in Studio.
- **New map: only begun.** Nine rooms are open again (the Catacombs, the wood and the King's throne stay). The design round was stopped before it gave anything.
- Drafts there: `docs/systems/Hunters.md` (how an area with a hunter is made), `docs/plans/designs/story-child.md`, `story-home.md`,
  `story-player.md` (three whole versions: judge them once the new map is decided). What is missing or wrong in today's code: [HuntersFindings.md](HuntersFindings.md).

---

# Πού σταματήσαμε (30 Δεκεμβρίου 2026, 07:20) / Where we stopped

## Με λίγα λόγια

Το Studio είναι κλειστό για λίγες μέρες. Ό,τι γράφτηκε από τις 28 Δεκεμβρίου το βράδυ είναι εδώ, **γραμμένο αλλά όχι δοκιμασμένο μέσα στο παιχνίδι**.
Η μεγάλη παραγγελία έχει 41 πράγματα ([PartTwo.md](PartTwo.md)). Είμαστε στο πρώτο στάδιο από τα τέσσερα.

| | Τι | Πού βρίσκεται |
|---|---|---|
| 1 | Ένας διαλέγει match στο βαγόνι, οι άλλοι περιμένουν | γραμμένο, παίχτηκε με έναν παίκτη, **θέλει δύο** |
| 2 | Κανείς δεν φαίνεται να στέκεται στο βαγόνι στην αναχώρηση | γραμμένο, **θέλει δύο παίκτες** |
| 3 | Μαύρα βελάκια προς τη ράμπα του τρένου | έτοιμο, το είδα στο Studio |
| 4 | Ο Βετεράνος πεσμένος, με το σπαθί δίπλα του | έτοιμο, το είδα στο Studio |
| 5 | Νέα οθόνη φόρτωσης | ο κώδικας έτοιμος, **λείπουν οι εικόνες** (2 από τις 5 είναι τελικές) |
| 6 | FPS στις ρυθμίσεις | γραμμένο, **δεν το έχω δει** |
| 7 | Σπαθί όπως στις ταινίες | γραμμένο, το είδα μόνο σε σχέδια κίνησης, **όχι σε παιχνίδι** |
| 8 | Ασπίδα ίσια μπροστά στο στήθος | το ίδιο |
| 9 | Τοξότες έξω | γραμμένο |
| 10 | Ήχοι για τόξο και σπαθί | γραμμένο, δεμένοι με τις κινήσεις, **δεν τους έχω ακούσει στο παιχνίδι** |
| 11 | Λίγο κόκκινο στις άκρες όταν σε χτυπάνε | γραμμένο, **μόνο χρώμα από τον κώδικα**, καθόλου αίμα |
| 12 | Η ζωή γεμίζει μόνη της | γραμμένο |
| 13 | Η καρδιά πιο δυνατή | γραμμένο |
| 14 έως 19 | Κατακόμβες και δάσος | φάτσες στους τοίχους, λάμπα, σκοτάδι, λιγότερα ζόμπι, Γιατρός και Κυνηγός γραμμένα· από τους 38 φόβους γραμμένοι οι 32 |
| 20 | Κουζίνες, ο λάκκος | σχεδιασμένο ([kitchens-pit.md](designs/kitchens-pit.md)), όχι ακόμα |
| 21 έως 41 | Παιχνίδια και ιστορία, νέες περιοχές, ταινίες, ο τελικός έλεγχος | όχι ακόμα, σχεδιασμένα πιο κάτω |

Και οι δύο χώροι χτίζονται σωστά και ο έλεγχος του κώδικα δεν βρίσκει κάτι καινούργιο (29 Δεκεμβρίου, 14:20).

---

*The rest is for whoever goes on with the work.*

## Stopped on 30 December 2026, 07:20, in the middle of the frights

All that is written is on the branch `wip/0.67.0`. **None of it has been played in the game**: it was tried by the offline runner only ([tools/luau](../../tools/luau/README.md)).

**Written and right there:** light and dark, the Doctor, the counts, no archers, the fight, life that mends, the heart, `tools/BuildTombs.luau`, the core of the frights ([Fear.md](../systems/Fear.md)),
the Huntsman on the server and on each screen (`tools/luau/checks/huntsman.js`, `huntsman_screen.js`), the first meeting at the board and the last road (`huntsman.js board past road`, `FrightsI.spec`), 32 of 38 frights.
The advert film and the pictures for the page are finished (`assets/Film`, not in git; what goes where: `assets/Film/Texts.md`).

**Next, in this order**

- [ ] The six frights that are not there: `Words` (family A), `Crossing` (D), `RopePulls` (E), `HoldsLid` (F), `Scarecrow` (G), `Crowns` (H). Their designs: [the twelve](designs/frights-catacombs-twelve.md), [the wood](designs/frights-wood-and-pairs.md), [built into the place](designs/frights-built-into-the-place.md).
- [ ] Not finished: `BehindTree` (three tests of `FrightsG.spec` are red, lines 771, 862, 930); no test names `BothWalls`, `Cell`, `EndOfPassage`, `Hand`, `Shoulder`; there is no `FrightsB.spec` (Hand, BothWalls, Shoulder, Cell). The type check says something about `Hand` 57 and 294, `ReadsWithYou` 312 and 326, `StoneLid` 89, 664, 665.
- [ ] Every fright on a strip of the theatre, looked at. The shadow on the board: seen once, on the right face; the moon burned the stones white and was turned down from 2.6 to 1 (not looked at since); its shoulders looked square; his antlers were not there (the theatre has no Huntsman in the wood unless he is put there).
- [ ] `tools/MendWood.luau` (new, small, may be run twice): the board says "four fires", it is three (also `tools/DressGarth.luau` 705, `tools/BuildForest.luau` 993, 19, 967); and the board is read from behind: turn `Places.GamekeepersBoard` about its
      middle until the words look toward the way in (normal about (0.95, 0, 0.3)), the mark `Board` a stud before the face. Then he stands behind the reader against the fire of the camp at the gate.
- [ ] Cases for `HuntsmanBrain.back` in `Huntsman.spec`. `Forest.md` (his new ways, the board, the checks) and `Fear.md` (frights that are told by the server, `Told`).
- [ ] The frights for two and more (the wood's design, 2, 5, 6, 8, 9, 13): `FrightService` and a pure `Shared/Fear/Pairs`; they come by the same message as the board and the road.
- [ ] The kitchens' pit, tried offline. The Embalmer from behind.
- [ ] Then all of it again: every spec of both places, the whole type check, `checks/frights.js` for ten minutes with several seeds (`steps` comes too often), and eyes that did not write it.
- [ ] Old words about archers: Bestiary 269, 312, 422; Animation 102, 130, 206, 223, 247; Trials 149, 156, 177, 192; AreaPlan 196; Arsenal 161; Spoils 51, 80; Realism 32; Todo 45 to 49; the heads of `Trial/Board` and `Trial/Siege`.
- [ ] In Studio, besides the list below: run BuildTombs "earth", then "things"; run MendWood; take the noose off `Surroundings.Battlefield.Gallows` and the two skulls out of the void near (-18, -70, -717); destroy `Assets.Archive.Approach.Decorations.Blood` and `Corpse.Blood`;
      the Veteran's sword still bears the old pommel (a cross in a ring): the new one before the Hub is published.

Windows refuses to start `rojo.exe` on this computer since 30 December (Smart App Control; the file is not signed). It is left alone. `tools/sourcemap.js` and `tools/mksync.js` do without it; the latter has not been tried in Studio yet.

## First, when Studio opens again

1. Ask the developer that all is well before the first call. No picture of blood, ever; anything doubtful is asked for by name first.
2. Open both places from the cloud (saved: Hub v441, Forgotten Lands v453). What was not saved lies in `backups/2026-12-29_auto-recovery/` (ignored by git):
   the Hub copy holds the Veteran's sword (`workspace.Lobby.NPCs["Veteran Sword"]`, and in `ServerStorage.Assets.LobbyKit`) and the last sync.
3. In Forgotten Lands destroy `ServerStorage.TLK_AnimTry` (a trial of the strips).
4. `node tools/mksync.js default` and `world`, sync, run the specs, then play.
5. Register in `assets/manifest.json`: the Veteran's sword, Model `120186085397102` (mesh `103672616493601`; maps `78136454383226`, `114785085801844`, `113626466880360`, `91847974876861`).
   Look whether the four sounds of the bow were accepted (`bow_draw_1` 83537427476660, `bow_draw_2` 100790917596133, `bow_loose_1` 114453126060720, `bow_loose_2` 117601474388956).
   The heartbeat's id is not known (operation `2602e281-c10c-474c-b3f3-c3543212e8f0`).

## Stage 1: what is still to be written

**Fight** (new: `Shared/Anim/SwordMoves`, `ViewArms`, `WeaponPose`; changed: `BodyAnimController`, `ViewController`, `PlayerActionAnims`, `configs/Shield`)

- [x] `Gear.spec` (lines about 107 to 146): kinds with `blade` have no `hold`; ask instead that every attack is in `SwordMoves.EYE` and `.BODY` and that the lengths differ.
      New specs: the edge leads at contact; the blade is in the picture during the stroke; the point stays above the ground; `begin` is continuous; `next` keeps the chain;
      `ViewArms.place` is exact; the shield is where it is told; `SwordMoves.view` ends at nothing. Look also at `tools/Filmstrip.luau`, `tools/PreviewPose.luau`.
- [x] `HitFeelController` + `configs/HitFeel.Stone`: the own stroke meets stone. At `hit / rate` after a swing (`BodyAnimController.onLocalSwing`), nothing living hit and no dead within 10 studs ahead:
      a ray of 4.2 to 4.4 studs along the look, solid, not a body. Stone or iron: `BodyAnimController.rebound()`, sparks, sound, a small jolt. Wood: `BodyAnimController.stop(0.06)`, dust. Earth: a little dust.
- [x] The edges when hit (`buildEdges`, gui `HurtEdges`): only frames and gradients, about a tenth of the screen, gone in 3 to 5 seconds, stronger on the side the blow came from; under 30% life they stay faintly and beat.
- [x] `AudioController`: the swing's pitch by move (fell 1.0, back 1.06, crown 0.86, thrust 1.15); `BodyAnimController.onBow(fn(character, state, seconds))` drives the bow
      (draw about 0.30, speed matched to 0.8 s, faded on "loose" and "lower"; loose about 0.7); the sword out of the scabbard from 0.25 to about 0.4.
- [x] `CombatController.swing()`: remember a press that comes up to 0.22 s too early.
- [ ] The gloved fist and sleeve (Blender), on the client only, on `RightHand` and `RightLowerArm`.
- [x] `Server/World/MendService` (new) and `configs/Combat.Mend = { After = 4, Every = 2, Share = { Normal = 0.03, Hard = 0.01 } }`; the mode is `workspace:GetAttribute("RunMode")`;
      a fight is `CombatService.DamageDealt` with the player on either side, or the character's `ShieldHit`; attribute `Mending` for the bar. The fire's warmth stays.
- [x] `DreadController` + `configs/Catacombs.Dread`: beat by beat with our own clock (62 to 150 a minute), louder, every beat felt at the edges and by a hair in the view, for everything that hunts (one attribute, `Hunts`).
- [x] Archers out: `configs/Encounters` (areas 5 to 8), `configs/Works` 99, `configs/Difficulty` 108, `configs/RetiredTrials` 189, 190, 413; named also in `Enemies`, `Audio`, `Loot`, `Items`, `ZombieAnims`, `ZombieMotion`, specs `BareHands`, `EnemyBrain`.
- [ ] Then play: the four cuts in a chain, the draw, beside a wall, running, crouched, shield up, looking up and down. Photographs of each. Docs: `Animation.md`, `Gear.md`.

**Loading screen and FPS** (`ReplicatedFirst/RoadHome`, `TitleScreen`, `Loading.client`; `UI/FpsMeter`, `SettingsUI`)

- [ ] Pictures 1, 2, 3 of `tools/blender/render_road_home.py` at full size (0 and 4 are final), then `finish_loading.py`, upload, ids into `RoadHome.luau`. The light of the open door in picture 3 was moved and not rendered since.
- [ ] See it wide, 4:3, on a phone lying and standing; the whole trip Hub, castle, back; the FPS row and the number in the corner.

**Lobby, last looks:** two real players for items 1 and 2; steam and dark curtain on film; the line "wait" in its new place; the Veteran while he talks; `PlayerStats.spec` with `neverRode`.

**Catacombs** (`tools/BuildTombs`, `configs/Catacombs`, `Trial/Doctor`, `Domain/DoctorBrain`, `World/LanternService`, `LanternShadeController`, `GraphicsController`)

- [ ] Faces in the walls: done; the old ones are in `tools/BuildCatacombsProps.luau`, 485 to 548. The Doctor 15 to 20% faster and wider (his look only). The lantern from 23.6 to about 9.5 studs.
- [ ] Dark also on low graphics and with many lanterns; frights; wood and stones where one crouches; the Embalmer from behind.

**The wood:** ten times more frightening. **Kitchens:** the ring of stone round the pit goes; the pit becomes the way down to the cistern.

## Later stages: what is decided and stands nowhere else

1. **Outer ward, the pest house.** The barracks as a hospital: rows of beds, hanging sheets. The Plague Nurse, a small bell, humming. The torch burns down; light the fever fires ward by ward.
2. **Stables, the horses' graves.** Three horse brasses, three graves, dig, the parts of the winch, the gate. A newer grave with a wooden horse, "Came home alone".
   The Face Thief: with others he wears a friend's face, alone the toymaker's, later the mother's; a false one has no lantern and holds his head oddly.
3. **Kitchens, the cistern below.** Columns in dark water. Planks, barrels, stones to throw; three sluices. At the end the water runs out and the Drowned One drags itself after you.
4. **Catacombs.** After the second lever the Embalmer comes from behind; looked at for a second he shrieks and runs, and the shriek calls the Doctor.
5. **The royal mine.** The Overseer's crystal turns to stone; statues of miners; the powder cart on its rails; a friend frees a friend.
6. **The wood** stays the Huntsman's.
7. **The Rows, the Weeping Women.** Pass crouched and dark. One of them may be the mother.
8. **The hall of mirrors.** Behind every mirror a mirrored copy of the corridor (16 wide, 16 free behind each side, about 4 by 120), with mirrored bodies drawn on the client only (R' = M R diag(-1, 1, 1)); the own reflection lags, then does something else.
9. **The throne.** Pillars, the armour three times, the key.

**The family:** father Edric, mother Maud, a child of eight who follows the father. Each evening the horn, three calls: "as long as you hear it, I am here." In the fog of the battle one call, two, then nothing;
his horse comes out alone. Forty winters. At the end a sister, born the winter after they left, has waited for the toys, lays them out and tells everything; the candle in the window was still warm: the mother lives and went north (*The Last Kingdom 2*).
The opening film still says "You were one of them" and "You did not come back": to be made to agree. The album's pictures keep their ids; `PerRun` and `Places` give way to pictures the run makes you take.

## Waiting for the developer

- Whether to publish the saved versions (the opening film with the mended room of the King).
- Off before the game is opened to all: `configs/Testing.On`, `WholeAlbum`, `WholeAlbumForAll`.
- The content questionnaire of Roblox is theirs to answer, truthfully: frights and a little red at the edges very likely mean "Moderate".
- `ffmpeg` left this computer on 28 December, 23:47. It is not needed (Blender writes film), only handy.

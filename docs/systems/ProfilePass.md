# The profile in four pages: info, battle pass, equipment with skins, statistics

**Status: BUILT (0.62.0, 2026-12-26), not published.** The developer said "start with the profile" on 2026-12-26. Sections 1 to 4 are what they asked
for and what was open; section 5 is what stands. Replaces the short "Skins and rarities" note of `Realism.md`; `Profile.md` stays the design of the
numbers (levels, prizes, Renown, Might, statistics). Pictures: `docs/media/profile_*_2026-12-26.jpg`.

## 1. What the developer asked for

1. The **person** button opens the profile. At the top, **four categories in one straight row**:
   **Profile info · Battle Pass · Equipment · Statistics**.
2. **Battle Pass:** a battle pass, and it lives in the profile.
3. **Equipment:** NOT the player's body (they thought of it and took it back). Instead:
   - On the left, a **list of squares**, one for each weapon. In each a **grey shape of the weapon** (the sword looks like the sword, the
     bow like the bow) and its **name** ("Sword").
   - Some carry a **padlock** and say **"Locked"** until they are unlocked.
   - To the right of a square stands **another, slightly smaller** (2 to 4 pixels smaller, no more) with a **plus**. It opens **more
     squares in a horizontal row that can be scrolled**: every sword the player has gathered.
   - The player **chooses which skin** the weapon wears.
4. **Five rarities.** The square, its edge and a slight sheen (light bending across it) take the colour:

   | Rarity | Colour, in their words | A first number to try |
   |---|---|---|
   | Common | grey | 142, 144, 148 |
   | Rare | light blue | 104, 172, 222 |
   | Epic | mauve | 158, 112, 190 |
   | Mythical | "the beautiful red, the bordeaux, the royal one" | 128, 24, 46 |
   | Special | gold, with beige | 206, 164, 82 with 226, 208, 172 |

5. **A way to find skins:** the player finds different skins for their weapons in the game.
6. **No spear** (done in 0.61.0). The player has the sword, the bow and the arrows; perhaps something else in time.

## 2. What already exists and is used

- `Client/UI/ProfileUI`, `ProfileController`, `ProfileService`, `PlayerCard`: today's one long page. Its parts go to *Profile info* (rank, level,
  Renown, Might, charm) and *Statistics*; nothing is thrown away.
- The white weapon pictures of the bar (`Client/UI/Icons`), which can be drawn grey for the squares.
- `Domain/Prizes` and `Experience.LevelRewards`: a claim that cannot be made twice, waiting for content. The road of the battle pass is the
  same kind of thing and should use it.
- `profile` has a versioned schema (`ProfileSchema`): `skins` (owned), `worn` (one for each weapon) and `pass` are new fields with a migration.

## 3. Rules that hold

- **A skin changes the look only**, never damage, reach, speed or the hit shape (`Realism.md`), and a test must say so.
- **Money buys looks, never strength** (`Economy.md`).
- The server owns the skins; the client only asks to wear one it owns.
- `WeaponVisualService` is the developer's own file: the skin is put on by a file of its own beside it.
- Rarity must be readable without colour too: its name is written on the square.
- Look: the dark steel of the HUD (0.57), bordeaux for every way out, green for every way forward; medieval; models, not blocks.
- On a phone a square is never smaller than a thumb (44 pixels).

## 4. What was open on the day it started (the answers: section 5.4)

1. Is the pass **free**, or a free road and a paid one (Robux, looks only)? How long is a season, and how many steps?
2. What moves the pass: the XP of the runs, or tasks ("put down 50 of the dead with the bow")?
3. Where skins are found. Proposed: Common and Rare in the chests of the castle, Epic from the Deeds, Mythical from the great ones (Hollow
   Knight, Huntsman, the King), Special only from the pass and from level 50 and 100. If a skin is ever sold in a random box, Roblox asks
   for the odds to be shown and forbids it in some countries: better no boxes.
4. The first set: how many skins for the sword and the bow (each is a new model or texture, uploaded for good; a picture is shown first).
5. Which weapons stand locked in the list: the axe (level 3) and the mace (level 8) have numbers but no model in the hand yet. The shield?
6. The twenty level prizes of `Profile.md` still wait for a yes: they and the pass must not give the same thing twice.

## 5. What stands (0.62.0)

### 5.1 The page

`Client/UI/ProfileUI` is the window (four tabs in one row, a gold number on a tab where something waits, the bordeaux X); each page is a file in
`Client/UI/ProfilePages`: `InfoPage`, `PassPage`, `EquipmentPage`, `StatsPage`, and `Kit` (the plates, bars, squares and buttons they share).
`Client/UI/SkinArt` draws the real model of a skin in a square. `P` or the person opens it in the lobby, the person in the castle.

- **Profile info:** picture, name, Company number, rank, level; the eight prizes in a row with a green **Claim** (in the lobby only; in the castle it
  says "Waits for you"); Renown, Might, charm; the title under the name.
- **Battle pass:** twelve steps in a row that slides, with the bar of the step above it.
- **Equipment:** squares of 94 with the grey shape and the name; beside each a plus of 91; it opens the row of all its skins (85), those not yet found with
  a padlock and the place where they are found. The one chosen turns slowly on the right with its name, rarity, a line and **Wear**.
- **Statistics:** what the old long page said in numbers.
- It closes by itself when the player falls.

### 5.2 Skins (`configs/Skins`, `Domain/Skins`, `Services/WardrobeService`, `World/WeaponSkinService`, `Shared/SkinLook`)

Eighteen: six for the sword, six for the bow, six for the shield. Each has ONE known place and it is written on its square: three are there from the
start, five are found by clearing an area (1, 2, 3, 5, 6), one when the King kneels, five with the levels 50, 70, 90, 100 (two), four on the pass.
Nothing is random. `Skins.spec` refuses any number of the fight in the file and holds the skins, the prizes and the pass together: nothing is given twice.
The models are ours (`tools/blender/make_skins.py`, put in the place by `tools/BuildWeaponModels`). `WeaponVisualService` was not touched.

### 5.3 The pass (`configs/Pass`, `Domain/Pass`)

"The First Muster": 12 steps of 1,000 XP. The same XP a run pays moves it, won or lost. On it: 500 gold in four steps, four titles, four skins.

### 5.4 The answers chosen (any of them can change on the developer's word)

1. **Free**, one road, no paid one. The money of the game is the very last thing to be decided (`Economy.md`).
2. The XP of the runs moves it; no tasks.
3. Skins have known places; **no boxes, nothing by chance**.
4. Six for each weapon.
5. **Only the shield was made** (the developer's word). The axe and the mace stand "Locked. It comes later."
6. Eight level prizes; none of them is on the pass too.

A season has no date yet: it ends when `Season.Id` is changed.

### 5.5 Not tried

Several real players seeing each other's skins, a real phone (only the simulated one), a gamepad, a whole real run. (Areas 1 to 3 cleared by a test gave their
three skins, with the news in the corner.)

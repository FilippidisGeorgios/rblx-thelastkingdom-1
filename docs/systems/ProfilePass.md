# The profile in four pages: info, battle pass, equipment with skins, statistics

**Status: WRITTEN DOWN, NOT STARTED (2026-12-26).** The developer wants this last and alone: "when I tell you to start, you will do only
this". Do not begin before they say so. Replaces the short "Skins and rarities" note of `Realism.md`; `Profile.md` stays the design of
what is already built (levels, Renown, Might, statistics).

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

## 4. To decide with the developer on the day it starts

1. Is the pass **free**, or a free road and a paid one (Robux, looks only)? How long is a season, and how many steps?
2. What moves the pass: the XP of the runs, or tasks ("put down 50 of the dead with the bow")?
3. Where skins are found. Proposed: Common and Rare in the chests of the castle, Epic from the Deeds, Mythical from the great ones (Hollow
   Knight, Huntsman, the King), Special only from the pass and from level 50 and 100. If a skin is ever sold in a random box, Roblox asks
   for the odds to be shown and forbids it in some countries: better no boxes.
4. The first set: how many skins for the sword and the bow (each is a new model or texture, uploaded for good; a picture is shown first).
5. Which weapons stand locked in the list: the axe (level 3) and the mace (level 8) have numbers but no model in the hand yet. The shield?
6. The twenty level prizes of `Profile.md` still wait for a yes: they and the pass must not give the same thing twice.

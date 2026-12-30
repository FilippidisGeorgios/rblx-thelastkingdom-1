# The Last Kingdom — Multiplayer, Party & Scaling (Design)

**Status:** Frameworks implemented (Phase 2) — `PartyService`, `MatchService`,
`TeleportService`; the player-count **Scaling** service is not built (config schema only).
**Serves:** `../GameDesignDocument.md` §1.2 (Pillar 5 — Co-op Experience, up to 8 players),
§5 (Tier 1 — multiplayer compatibility).
**Source of truth:** the GDD vision; this is the design-of-record for co-op & scaling.

> Migrated here from the old GDD §9 (Difficulty & Player-Count Scaling), §14 (Party &
> Matchmaking), and §13.4 (party re-formation, shared with `DeathSystem.md`).

---

## 1. Co-op

The game supports **up to 8 players** (GDD Pillar 5). Playing with friends improves the
experience through teamwork, reviving (`DeathSystem.md`), protecting NPCs, solving objectives
together, and exploring together.

## 2. Party & matchmaking

- Parties form in the **Hub** (up to 8).
- The party is **carried across the teleport** into the Forgotten Lands and back
  (`../Architecture.md` §2).
- **Re-formation** after death (`DeathSystem.md` §5) creates new party groupings mid-experience.

### The train remembers (2026-12-30)

A whole run is about an hour, and nobody who dies in the fifth place should have to play the first four again.

- **What is kept:** one number in the profile, `journey.far`: the farthest camp you have ever reached (schema v11). It is written the moment the camp is lit, not at the end of the run.
- **Where one begins:** as soon as you have reached a camp, the window in the wagon has a line *Begin at*, with an arrow on either side of the name. The farthest is offered first; the road is always the first choice of all. The one who calls the party
  decides, and nobody may ask for more than they themselves have reached. Friends who have never been there come along.
- **What happens there:** the gates behind that camp are up and its fire burns, they wake at it, and nothing behind them ever begins. Areas that were passed over are paid to nobody. Whoever begins behind the Catacombs has the lantern.
- **A lost run** ridden again (*Play again*) begins at its own last camp.
- **For a tester:** `/go 4` in the chat stands you at the camp before the fourth place (only while `configs/Testing.On`).

`configs/Places` (the eight places in their order, and the camp before each) · `Server/Domain/Journey` (the rules, pure) · `Server/World/JourneyService` · `Server/Hub/TrainService` · `Client/UI/DepartureUI` (on a low screen, a phone held sideways, the
window is wider and lower, and *Begin at* stands between the players and the mode). Played offline by `node tools/luau/checks/journey.js`; the window has been seen in a running Studio at 1920×1080, on a small phone and in a small window.

## 3. Difficulty & player-count scaling

Scaling is **balanced, not linear**. **Explicitly NOT:** 8 players → 8× zombies.

More players scales:
- Enemy **count**: seven to ten in an area, seven for one player and ten for eight (`Encounters.md` 4, since 2026-12-30).
- **Elite** enemy frequency and variety (`EnemyAI.md`).
- Overall **difficulty** (enemy stats, aggression, event intensity).
- **Reward** quality/quantity to match the challenge (`Economy.md`).

**Invariant:** completion time for the primary objective stays **roughly the same** regardless
of party size — a full squad faces a **harder, richer** version, not a **longer** one.

All scaling curves live in `configs/Difficulty.luau` as data (enemy multipliers per player
count, elite weights, reward multipliers), so the future `Scaling` service is **lookup logic,
not magic numbers** (`configs/README.md`, `../Architecture.md` §5).

## 4. Open question

- **Party persistence** — how re-formed parties (`DeathSystem.md` §5) map to Roblox
  servers/teleports (reserved servers, teleport data validation). (Old GDD §21.7.)

## 5. Implementation status

- `PartyService` / `Party`, `MatchService` / `Match` (validated lifecycle state machine),
  `TeleportService` (safely no-ops while places are unpublished) — Phase 2 frameworks.
- `Scaling` service — **not built**; `configs/Difficulty.luau` is a schema skeleton.

## 6. Related

`EnemyAI.md` · `Economy.md` · `DeathSystem.md` · `Missions.md` · `../Architecture.md` (§2 teleport, §5 configs)

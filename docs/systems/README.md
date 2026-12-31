# The Last Kingdom — System Design Docs

These are the **per-system design documents**. Responsibilities are split three ways:

- `../GameDesignDocument.md` — the game's **vision** (identity, pillars, story, campaign,
  priorities). The **source of truth**.
- `docs/systems/` (this folder) — the **detailed design** of each gameplay system.
- `../Architecture.md` — the **technical** architecture (dual-place, networking, persistence).

| Doc | System | GDD vision link | Status |
|---|---|---|---|
| `Combat.md` | Melee/ranged combat, damage, factions | §1.2 Pillar 4 · §6 | Foundation implemented (Phase 3) |
| `EnemyAI.md` | Enemies, encounters, waves-as-events, AI | §6 · §1.2 Pillar 4 | Foundation implemented (Phase 5) |
| `Encounters.md` | Data-driven encounters, waves, spawn groups, scaling | §6 · §1.2 Pillar 4 | Implemented (Wave System) |
| `Inventory.md` | Items, equipment, loadout | §5 | Foundation implemented (Phase 4) |
| `Economy.md` | Resources, rewards, monetization (anti-P2W) | §2 | Design only |
| `Missions.md` | Core loop, missions, objectives, exploration | §4 · §3 · §1.2 Pillar 3 | Design only |
| `DeathSystem.md` | Death choices, spectate, party re-formation | §1.2 Pillar 5 | Design only |
| `Progression.md` | Upgrades, gear progression, retention | §5 | Design only |
| `Multiplayer.md` | Co-op, party/matchmaking, player-count scaling | §1.2 Pillar 5 | Design only |
| `Presentation.md` | Art direction, audio, UI/UX | §1.2 Pillar 1 | **Deferred — Tier 3 polish** |
| `Bestiary.md` | The dead of Asterfall: look, roster, dressings, the King | §1.2 Pillars 1, 2, 4 | **Design (2026-10-20)** — prototype built |
| `Arsenal.md` | Player movement, weapons, armour, the run and its replay hooks | §1.2 Pillars 4, 5 | **Design (2026-10-20)** |
| `Animation.md` | Motion, hit feedback, effects, sound, production order | §1.2 Pillar 1 | **Design (2026-10-20)** |
| `Sound.md` | What is heard, how loud, and our own sounds | §1.2 Pillar 1 | **Built (0.52 to 0.55)**; no person has listened to all of it |
| `Dressing.md` | Which model stands where, which tool puts it there, in what order | §1.2 Pillar 1 | **Built (0.55.0)** |
| `Lobby.md` | The Kingdom Hub: what stands where, what works, the order of its tools, its light and its cost | §1.2 Pillars 1, 5 | **Built (0.56.0)** |
| `Opening.md` | The film of the first join: what it tells, who does what, how its stage is made | §1.2 Pillar 1 | **Built (0.57.0)**; not tried on a real first join |
| `Films.md` | How our scenes are filmed: the lens, faces, hands, the air, light, music, and what the engine does late | §1.2 Pillar 1 | **Built (0.66.0)**; not seen on a phone |
| `ZombieLooks.md` | The dead as people of one skin: which body is whose, how one is made, what is left | §1.2 Pillar 1 | **Seven bodies built (0.58.0)**; the rest and the bosses still to come |
| `Album.md` | The player's own story in twelve old pictures, found in the castle, watched in the lobby | §3 · §1.2 Pillar 3 | **Built (0.65.0)** |
| `Works.md` | The supper bell, the ram, home, the breach: areas 3, 5, 7 and 8 | §1.2 Pillars 3, 4 | **Built (0.65.0)**; not tried by several people |
| `Catacombs.md` | Area 4: tunnels in the earth, a map, a Doctor who hears | §1.2 Pillar 1 | **Built again (0.65.0)** |
| `Forest.md` | Area 6: three fires and a Huntsman who moves when nobody looks | §1.2 Pillar 1 | **Changed (0.65.0)** |
| `PestHouse.md` | Area 1: a torch that burns down, a flame that leans away from what hunts you, the Nurse who fears it | §1.2 Pillar 1 | **Built offline (0.67.0)**; not seen in a running Studio yet |
| `Hunters.md` | How a place with a hunter is made: the brain, the body, the touch, the lair, the frights, the proof | §1.2 Pillar 1 | **The guide (0.67.0)**: read it before the next one |
| `DrownedYards.md` | Areas 2 and 3 as one place: a lake that is let out in steps, and what lives in it | §1.2 Pillar 1 | **Built (0.67.0)** |
| `Fear.md` | The small frights: who sends them, when, and what they may never do | §1.2 Pillar 1 | **Built (0.67.0)** |
| `Papers.md` | How letters look and how long they may be; when the "E" shows | §1.2 Pillar 1 | **Built (0.65.0)** |
| `Trials.md` | What each chamber asks: tasks, pressure, deeds, the camp | §1.2 Pillars 3, 5 | **Design (2026-10-21)** — engine + chamber 4 built |
| `Spoils.md` | What the dead leave: ranks, items, the backpack, co-op loot | §2 · §5 | **Design (2026-10-21)** — roll, pack and pickups built |
| `ItemArt.md` | The picture of every item: AI meshes, the card, the prompts | §2 | **Built (0.35.0)** |
| `Profile.md` | The Muster Roll: a player's own page, Might, the fairness rules it shows | §1.2 · §5 | **Built (0.37.0)**; points beyond Might wait for the developer's ideas |
| `ProfilePass.md` | The profile in four pages, the battle pass, the weapon skins and their five rarities | §2 · §5 | **Written down (2026-12-26), not started**: waits for the developer's word |
| `Realism.md` | Sculpted models for the dead and the weapons: the first test of `generate_mesh`, what to do next | §1.2 Pillar 1 | **First test (2026-10-30)**; nothing in the game yet |
| `BigRun.md` | The bigger run: areas that are searched, the dark forest, the catacombs, crouching, ceilings | §1.2 Pillars 1, 3, 4 | **Design (2026-10-30)**, waiting for the developer's answers; nothing built |

> The **GDD is the source of truth for vision**. These docs must not contradict it. Where a
> doc adds detail beyond the GDD, that detail is the **design-of-record** for that system.
> Where migrated detail tensions with the current vision, it is marked **⚠️ Reconcile with GDD**.

## Open questions (distributed from the old GDD §21)

Each open question now lives in the system it belongs to:

| Question | Home |
|---|---|
| Revive economy (anti-P2W formula) | `Economy.md` |
| Resource-on-death handling | `Economy.md` |
| Combat model (melee/ranged/stamina) | `Combat.md` |
| World structure (region vs zones, procedural vs handcrafted) | `Missions.md` |
| Wave triggering | `EnemyAI.md` |
| Extraction mechanic | `Economy.md` |
| Party persistence across teleports | `Multiplayer.md` |
| Hub content depth | `Missions.md` |

## Related

`../GameDesignDocument.md` · `../Story.md` · `../Architecture.md` · `../Roadmap.md` · `../Todo.md` · `../Changelog.md`

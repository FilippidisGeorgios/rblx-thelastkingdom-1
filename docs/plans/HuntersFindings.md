# What the guide found (30 December 2026)

Found while [Hunters.md](../systems/Hunters.md) was written: read, not yet mended. Tick a line when it is done.

## Missing for the new areas

- [ ] No common list of dark places: a new one must be added by hand in LanternService (quietOtherLights), LanternShadeController (isDark), DreadController (inWood), GlintController (lanterns, candle) and FrightController.
- [ ] The lantern is first given in area 4, never burns down, and cannot be put out, dimmed or covered. The nurse, the Face Thief, the weeping women and the cistern need that. A held torch gives no light in the dark places.
- [ ] No sense for 'who carries light' or 'who stands in water'; only steps, sounds, looking and touch exist.
- [ ] The Gutter numbers (lanterns failing) come from configs/Forest only, so one hunter at a time can use them.
- [ ] HuntsmanController, and each trial, handle one hunter body. Several weeping women, or a second hunter in the Catacombs, need their own handling.
- [ ] A new hunter must be entered by hand in Enemies, Difficulty Unlocks, ZombieAnims.KIND, ZombieMotion.BY_KIND, the timings table in ZombieAnimController.Start, Caught, FrightController.lookForHunter and Dead.spec.
- [ ] CatacombMaze knows one shut way only ('gate'); the Embalmer may need a second.
- [ ] No water inside the walls: no wake, no pulling under, no water sound, nothing to throw, no planks or barrels to carry or lay, no sluices.
- [ ] No sweeping cone of light that asks what it falls on, and no player held as stone whom a friend can free.
- [ ] No mirrors (a corridor built twice), no body seen only in them, no sound of glass.
- [ ] No way for a body to wear a player's clothes, name and walk.
- [ ] No weeping voice, and no new sound may be uploaded without the developer's word.
- [ ] No King who cannot be hurt: Trial/King.luau is a fight with a health bar. No pillars that break, no armour that comes off.
- [ ] No toy that speaks 'Papa' and shows its framed picture; the pieces exist (DocumentEvent with a picture, ToyHorse_Wood, AlbumKit.Picture).
- [ ] No light profile with Fog for a cellar, cistern or mine; Cellar has no Fog.
- [ ] The camp fire (light 44 studs) stands in the first 16 studs behind every gate, so an area cannot be dark from its first step.
- [ ] The builders' helpers are local functions copied from file to file: no shared builder library.
- [ ] Whoever joins late sees no line at the top until it next changes; nothing sends it again.
- [ ] BarricadeService (area 1) and WinchService (area 2) start by themselves and must be switched off by hand when those areas get a trial row.
- [ ] Area names are fixed in AreaService (AREAS), and its areaAt knows only the wood outside the walls.
- [ ] The album's places in configs/Album.luau are fixed coordinates in most areas and must be moved with every rebuilt house.
- [ ] A trial's folder is never cleaned; each stop() has to switch off its own prompts.

## Faults in code and pages

- [ ] scripts/Server/World/TrialService.luau, startTask (about line 318): create and start run without pcall, so one missing mark means no line, no deeds and a gate that never opens: the party is shut in.
- [ ] scripts/Server/World/TrialService.luau:23-33: the header's ctx list lacks hint, shared, trial and signal, and says the folder is removed with the trial; it never is.
- [ ] scripts/Server/World/TrialService.luau:124 (say): the line goes only to who is there; one who joins in the first 120 s sees none. Same in BarricadeService (about 476) and WinchService (about 240).
- [ ] scripts/Server/World/Trial/Letters.luau:52: the closing note 'The Rows told you what they could.' is also shown in areas 4, 6, 8 and 9.
- [ ] configs/Trials.luau (about line 34, and the comment over [4], about 438): speaks of nine Catacombs pages, a barricade and an iron door with a key; there are four pages and one gate with three levers.
- [ ] docs/plans/PartTwo.md:12: says the rule is on the screen as you come in. In both areas the line at the top is the work, and the rule comes with the first showing.
- [ ] configs/Catacombs.luau:218 and docs/systems/Catacombs.md:89: name Client/UI/MapUi, which does not exist.
- [ ] scripts/Server/World/AreaService.luau:32: 'Nothing calls clear() yet', but TrialService does. Lines 719-721: resetAll 'called at the start of a run', but nobody calls it.
- [ ] docs/systems/Trials.md:90: '3 s grace', the code has 4. Line 249: areas 1 and 2 'listed as legacy = true', but they are not listed at all. It also names task verbs that do not exist.
- [ ] configs/Forest.luau:107: names Trial/Huntsman.goesPast; there is no such function.
- [ ] configs/Difficulty.luau:91 and 104: labels 'Graveyard' and 'Great Hall' for areas 4 and 6, now the Catacombs and the King's Wood.
- [ ] configs/Enemies.luau:390: names configs/Forest.Huntsman.Endure, which does not exist.
- [ ] configs/Enemies.luau:143: the crawler 'NOT PLACED IN ANY CHAMBER YET', but the Catacombs and the cellar use it.
- [ ] configs/Loot.luau:204: a loot table for plague_doctor, who can never be killed.
- [ ] configs/Items.luau:138, 158, 169: bandage, oil_pot and hearty_dish promise a use, but no script uses or throws them.
- [ ] docs/systems/Animation.md:65 and 67: list the states Stagger, Emerge and Toll and Variant 1-3; the code has none of those states and variants 1-6.
- [ ] scripts/Server/World/Trial/Read.luau: sends style = ctx.trial.pageStyle, but no trial sets it and DocumentController never reads it.
- [ ] scripts/Server/World/LanternService.luau:199 (quietOtherLights): puts out the light of a camp-bench torch in the Catacombs and the wood while its clock goes on running.
- [ ] scripts/Server/World/Trial/Catacombs.luau:115: writes 'Pull the 3 levers' with the 3 by hand, while Errand.Levers is a config number.
- [ ] scripts/Server/World/Trial/Light.luau:4: 'Chamber 4's whole job' and the chapel altar; that graveyard is gone and no trial uses this task.
- [ ] tools/BuildCellar.luau:13: the header says floor y -12, but the code (line 37) uses -14.
- [ ] tools/SurveyCastle.luau:26 and 28: depth 200 and half width 150; the castle is 250 deep per area and 188 half wide (171 inside the walls).
- [ ] tools/luau/checks/tombs.js:101: the pattern P/d never matches the marks Paper1 to Paper4, so papers are not checked although the header says so.
- [ ] docs/systems/WorldLayout.md:101, docs/Changelog.md:1527 and 1583, tools/OptimiseCastle.luau:6 and 10: about 64k parts, 495 lights, 430 emitters, smallest stream radius 128. The saved place has 55,103 parts, 452 lights, 384 emitters and 64.
- [ ] docs/systems/Multiplayer.md:4 and 53: player-count scaling 'not built'; it is built (scripts/Shared/Scaling.luau).
- [ ] docs/systems/Bestiary.md:3: 'Nothing here is built yet', long out of date.
- [ ] Saved place, area 4: two stray skulls hang in the void at (-18, -69.8, -717) (noted in docs/plans/designs/kitchens-pit.md).
- [ ] docs/systems/README.md, index (about lines 33-34): no row for Hunters.md yet; left alone because it is not my file.
- [ ] Your task text names Trial/Carry and Domain/Scaling: neither exists. Carried things are backpack items, and Scaling is scripts/Shared/Scaling.luau.

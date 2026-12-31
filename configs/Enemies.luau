--!strict
--[[
	Config: Enemies
	Base stat definitions for every unit the world can spawn — undead, neutral
	NPCs and bosses — BEFORE any difficulty or party scaling is applied.

	Read via: Config.get("Enemies")

	Generic by design: `Archetype` distinguishes undead / animal / boss / npc /
	construct content — it is NOT a faction (all hostiles share the Enemies faction).

	--------------------------------------------------------------------------
	Schema (per entry):
		[enemyId: string] = {
			DisplayName = string,
			Faction     = string,   -- a Shared.Combat.Enums.Faction value
			Archetype   = string,   -- "Undead" | "Animal" | "Boss" | "Npc" | ...
			MaxHealth   = number,
			Stats       = { [stat: string]: number },
			DamageType  = string,
			Resistances = { [damageType: string]: number },
			Tier        = "Standard" | "Elite" | "Boss",
			Armour      = number?,  -- OPTIONAL 0..1: the share of an ordinary blow turned aside (ArmourService)
			Abilities   = { string },
			Body        = { string }?, -- OPTIONAL: bodies in ServerStorage.Assets.Undead it may wear; absent = the plain box
			Crawler     = boolean?,    -- OPTIONAL: lose the legs and lie down on the arms (Domain/CrawlerBody)

			AI = {   -- OPTIONAL; present = this unit uses the AI brain
				-- Acquire a target within this. READ BEFORE LOWERING ONE: a
				-- chamber is 300 x 200 studs and a spawn marker can be 150
				-- from the player, so the old radius of 45 meant the dead
				-- stood at their spawn and were never seen — the room looked
				-- empty and the mechanic had nothing pressing on it. A
				-- standing undead should notice you from ANYWHERE in its own
				-- room, and Leash is then about twice that so it follows you
				-- through the arch instead of turning round in the doorway.
				DetectionRadius  = number,
				AttackRange      = number,  -- the FURTHEST it can attack from
				Leeway           = number?, -- OPTIONAL: how far past AttackRange a strike still lands (2.5). Bare hands
				                            -- say little: they hurt you when they reach you, not a stride away
				MeleeRange       = number?, -- OPTIONAL: inside this it uses the melee
				                            -- attack instead of the ranged one. Only
				                            -- meaningful with a Ranged block.
				MinRange         = number?, -- OPTIONAL: closer than this it BACKS OFF.
				                            -- This is what makes an archer an archer.
				LeashRadius      = number,
				ArrivalRadius    = number,
				MoveSpeed        = number,
				AttackCooldown   = number,
				Windup           = number?, -- seconds from the start of a swing to the strike; absent = instant
				Strike           = number?, -- seconds the strike pose is held (default 0.15)
				Recover          = number?, -- seconds after it before the next thing; absent = none
				AttackDamage     = number,
				AttackDamageType = string,
			},

			Ranged = {  -- OPTIONAL; present = it shoots instead of swinging
				Projectile   = string,  -- "arrow" | "javelin" — a ProjectileService kind
				Speed        = number,  -- studs/second of flight
				Damage       = number,
				DamageType   = string,
				Spread       = number,  -- CONE HALF-ANGLE in radians. Being an angle
				                        -- rather than a distance is what makes long
				                        -- shots naturally less reliable than close
				                        -- ones, with no extra rule for it.
				LeadFactor   = number,  -- 0..1 of target velocity compensated for
				MaxRange     = number,  -- studs before the shot dies in the air
			},
		}

	--------------------------------------------------------------------------
	WHY RANGED ENEMIES MISS (no one of the dead has a bow since 2026-12-30; the cured archer of the hub still does)

	`Spread` and `LeadFactor` exist so an archer is beatable by MOVING, not by a
	dice roll the player cannot see. A shot can fail three honest ways:

	  1. the aim error put it off line,
	  2. the player moved during the flight time,
	  3. it hit a wall or a house on the way.

	The third is the one that matters most: it makes the map's cover real, and
	every barricade and ruin in the nine chambers suddenly does something. That
	is only possible because the projectile actually travels and is traced —
	see Server/World/ProjectileService.
]]

local Enemies = {
	--======================================================================
	-- THE UNDEAD
	--
	-- Five standing types and a boss. They are introduced across the run
	-- rather than all at once — see configs/Difficulty `Areas`, which is the
	-- single place that says WHEN each one first appears.
	--
	-- The roster is deliberately built around one axis: HOW FAR AWAY can this
	-- thing hurt me. Shambler and runner have to touch you, the brute has to
	-- touch you but ends you when it does, and the man at arms takes one long step
	-- more than you thought. None of the dead shoots (2026-12-30). That is a
	-- clearer escalation than "more health each area", and the player can read
	-- it at a glance from the silhouette.
	--======================================================================

	--[[
		The baseline dead. Slow, weak, and always in numbers. Everything else in
		the roster is defined against this one: it is what "a zombie" means here,
		and the first area is nothing but these.
	]]
	undead_shambler = {
		DisplayName = "Shambler",
		Faction = "Enemies",
		Archetype = "Undead",
		MaxHealth = 60,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Standard",
		Abilities = {},
		-- The bodies it may wear (ServerStorage.Assets.Undead); one is picked per spawn. Since 2026-12-26 a body of ONE skin
		-- with real hands (tools/zombie/OneBody), turned a little different at every spawn (Domain/DeadLook).
		Body = { "dead_soldier", "dead_buried", "dead_villager", "dead_scullion", "dead_burned" },
		AI = {
			DetectionRadius = 110,
			AttackRange = 5, -- a step and an arm (ZombieAnims.HANDS): it was 6, and hurt you from where no hand came
			Leeway = 1.2,
			LeashRadius = 230,
			ArrivalRadius = 3,
			MoveSpeed = 7,
			AttackCooldown = 1.6,
			Windup = 0.8, -- the telegraph; damage lands at the strike, on whoever is still in front of it
			Strike = 0.15,
			Recover = 0.6, -- open to a counter
			AttackDamage = 8,
			AttackDamageType = "Physical",
		},
	},

	--[[
		The crawler: one that lies on its front, one arm gone at the elbow, and drags itself along the stones with the other.
		It is made at spawn from a shambler's body (`Crawler = true`: Domain/CrawlerBody lays it down and takes the forearm),
		so there is no new model; it is low to the ground, hard to see in a crowd, and it breaks easily. It notices you later than a shambler does (it is looking along the floor), and it fights
		with the shambler's reach (they share the clip, so the timings are the shambler's).

		NOT PLACED IN ANY CHAMBER YET: no wave names it and no area unlocks it (configs/Difficulty `Areas`). It is built
		and tested; where it first appears is a decision for the developer (docs/systems/Bestiary.md).
	]]
	undead_crawler = {
		DisplayName = "Crawler",
		Faction = "Enemies",
		Archetype = "Undead",
		MaxHealth = 36,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Standard",
		Abilities = {},
		Crawler = true,
		Body = { "dead_buried", "dead_villager" },
		AI = {
			DetectionRadius = 70,
			AttackRange = 5,
			Leeway = 1,
			LeashRadius = 200,
			ArrivalRadius = 2.5,
			MoveSpeed = 4.8, -- one pull at a time (ZombieAnims.CRAWL2_PACE), as far as an arm pulls: well under a walking player (16)
			AttackCooldown = 1.4,
			Windup = 0.8, -- the shambler's own: the same clip plays, so the picture and the damage line up
			Strike = 0.15,
			Recover = 0.6,
			AttackDamage = 7,
			AttackDamageType = "Physical",
		},
	},

	--[[
		Fast and fragile. It exists to stop the player treating a crowd as a
		queue: a shambler wall can be backed away from, and a runner is what
		punishes you for doing that too long.
	]]
	undead_runner = {
		DisplayName = "Runner",
		Faction = "Enemies",
		Archetype = "Undead",
		MaxHealth = 40,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Standard",
		Abilities = {},
		-- The bodies it may wear (ServerStorage.Assets.Undead); one is picked per spawn.
		Body = { "dead_starved" },
		AI = {
			DetectionRadius = 130,
			AttackRange = 5.5,
			Leeway = 1.2,
			LeashRadius = 260,
			ArrivalRadius = 3,
			MoveSpeed = 15,
			AttackCooldown = 1.1,
			Windup = 0.45, -- the telegraph; damage lands at the strike, on whoever is still in front of it
			Strike = 0.2,
			Recover = 0.5, -- open to a counter
			AttackDamage = 6,
			AttackDamageType = "Physical",
		},
	},

	--[[
		The heavy hand (no spade since 2026-12-26: the dead carry nothing). Slow enough to walk away from, and lethal enough that
		you must. First seen in the graveyard, which is where the run turns.

		Its cooldown is long on purpose: the fight against a brute is about
		spacing and the gap after its swing, not about trading hits.
	]]
	undead_brute_heavy = {
		DisplayName = "Gravedigger",
		Faction = "Enemies",
		Archetype = "Undead",
		MaxHealth = 260,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Elite",
		Abilities = {},
		-- The bodies it may wear (ServerStorage.Assets.Undead); one is picked per spawn.
		Body = { "dead_gravedigger" },
		AI = {
			DetectionRadius = 100,
			AttackRange = 6.5, -- he is a head taller than you, and comes down with all of it
			Leeway = 1.4,
			LeashRadius = 210,
			ArrivalRadius = 3,
			MoveSpeed = 6,
			AttackCooldown = 2.6,
			Windup = 1.1, -- the telegraph; damage lands at the strike, on whoever is still in front of it
			Strike = 0.18,
			Recover = 1.3, -- open to a counter
			AttackDamage = 30,
			AttackDamageType = "Physical",
		},
	},

	--[[
		The man at arms. He was the spearman until 2026-12-26, when the developer took the spears, the sticks and the
		sceptres from the dead. He still reaches further than the rest: one long step, the arm out behind the shoulder, a
		hand that shuts on you and pulls. What the spear gave him in distance he has in the mail on his back (more health)
		and in his step. First seen after the Great Pit. (The id stays: waves, loot and old records name it.)
	]]
	undead_spearman = {
		DisplayName = "Man-at-Arms",
		Faction = "Enemies",
		Archetype = "Undead",
		MaxHealth = 120,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Standard",
		Abilities = {},
		-- The bodies it may wear (ServerStorage.Assets.Undead); one is picked per spawn.
		Body = { "dead_spearman", "dead_guard" },
		AI = {
			DetectionRadius = 120,
			AttackRange = 6.5,
			Leeway = 1.2,
			LeashRadius = 240,
			ArrivalRadius = 3,
			MoveSpeed = 8.5,
			AttackCooldown = 2,
			Windup = 0.8, -- the telegraph; damage lands at the strike, on whoever is still in front of it
			Strike = 0.14,
			Recover = 0.7, -- open to a counter
			AttackDamage = 16,
			AttackDamageType = "Physical",
		},
	},

	-- (The archer of the dead stood here until 2026-12-30: the developer wants none. His entry is in git before 0.67.0; his body
	-- `dead_archer` stays in the place, among what is retired.)

	--[[
		The Hollow Knight (docs/systems/Bestiary.md §5.2). Full plate and two
		iron fists (no sword since 2026-12-26: the dead carry nothing), slow, and the only common unit that wants a different
		answer: `Armour` turns 40% of an ordinary blow aside (Server/World/
		ArmourService), and the forge's WEIGHT temper from chamber 5 turns most of
		that back. First seen in the Inner Ward, where it is the line's own guard.

		A long loud windup (a full second, the whole body winds with it), and a
		long recovery: the fight is the gap after it, like the gravedigger's, but
		he walks in iron and does not fall over.
	]]
	undead_knight = {
		DisplayName = "Hollow Knight",
		Faction = "Enemies",
		Archetype = "Undead",
		MaxHealth = 300,
		Armour = 0.4,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Elite",
		Abilities = {},
		-- The bodies it may wear (ServerStorage.Assets.Undead); one is picked per spawn.
		Body = { "dead_knight" },
		AI = {
			DetectionRadius = 130,
			AttackRange = 6.5,
			Leeway = 1.4,
			LeashRadius = 260,
			ArrivalRadius = 3,
			MoveSpeed = 6,
			AttackCooldown = 2.9,
			Windup = 1.0,
			Strike = 0.25,
			Recover = 1.2,
			AttackDamage = 38,
			AttackDamageType = "Physical",
		},
	},

	--======================================================================
	-- THE BOSS
	--======================================================================

	--[[
		THE KING.

		Armour, a shield on his back, a sword, and a bow. He is the only unit
		with BOTH a melee and a ranged attack, and the switch between them is
		the fight: `MeleeRange` says that inside 9 studs he draws the sword, and
		beyond it he uses the bow.

		He has no `MinRange`. He does not retreat — everything else in this
		castle has been running for forty years and he is what they were running
		from.
	]]
	the_king = {
		DisplayName = "The King",
		Faction = "Enemies",
		Archetype = "Boss",
		MaxHealth = 2400,
		Armour = 0.25, -- blackened plate: the Weight temper turns most of it back (ArmourService)
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Boss",
		Abilities = {},
		-- The bodies it may wear (ServerStorage.Assets.Undead); one is picked per spawn.
		Body = { "the_king" },
		AI = {
			DetectionRadius = 200,
			AttackRange = 9, -- the sword's (each of his faces sets its own: Trial/King)
			LeashRadius = 320,
			ArrivalRadius = 4,
			MoveSpeed = 11,
			AttackCooldown = 1.9,
			Windup = 0.9, -- the telegraph; damage lands at the strike, on whoever is still in front of it
			Strike = 0.2,
			Recover = 0.8, -- open to a counter
			AttackDamage = 45, -- the sword
			AttackDamageType = "Physical",
		},
	},

	--[[
		THE NURSE (area 1, the Pest House: docs/systems/PestHouse.md). She fears fire and nothing else: no weapon reaches her. No `AI`
		block: `Server/World/Trial/Nurse` moves her by `Domain/NurseBrain`. Her numbers are `configs/PestHouse.Nurse`; her body is
		made by `tools/BuildNurse.luau`.
	]]
	the_nurse = {
		DisplayName = "The Nurse",
		Faction = "Enemies",
		Archetype = "Boss",
		MaxHealth = 100000,
		Armour = 0.1,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Boss",
		Abilities = {},
		Body = { "dead_nurse" }, -- (a veil, a linen face, a grey gown to the floor)
	},

	-- THE WOMEN OF THE WEEPING ROWS (area 7): no `AI` on purpose. Server/World/Trial/Mourner carries them, Domain/MournerBrain thinks for them.
	mourner = {
		DisplayName = "One of the wives",
		Faction = "Enemies",
		Archetype = "Boss",
		MaxHealth = 100000,
		Armour = 0.1,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Boss",
		Abilities = {},
		Body = { "the_mourner" },
	},
	-- the woman in the street (Trial/OldWoman): no enemy, only carried and drawn by the same hands
	old_mother = {
		DisplayName = "A woman",
		Faction = "Enemies",
		Archetype = "Boss",
		MaxHealth = 100000,
		Armour = 0.1,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Boss",
		Abilities = {},
		Body = { "the_mother" },
	},

	--[[
		THE DOCTOR (area 4, the Catacombs: docs/systems/Catacombs.md).

		A plague doctor who cured the dead and was experimented on for it: blind, huge, and he hears everything. He has NO
		`AI` block on purpose: the ordinary brain walks to what it sees, and he sees nothing. `Server/World/Trial/Doctor`
		walks him by what he hears, on the floor plan, with `Domain/DoctorBrain`. Everything below is what the combat sees:
		his health, his armour, what he is. His speeds, his reach and his blow are in `configs/Catacombs.Doctor`.
	]]
	plague_doctor = {
		DisplayName = "The Doctor",
		Faction = "Enemies",
		Archetype = "Boss",
		MaxHealth = 1500,
		Armour = 0.15,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Boss",
		Abilities = {},
		Body = { "dead_doctor" }, -- (a grey smock, an apron, the leather beak and the wide hat: tools/zombie/Cast; no staff)
		-- 2026-12-30, the developer: 15 to 20% thicker, in width and in depth, and no wider circle of harm (Domain/Broad)
		Broad = { Trunk = 1.18, Limbs = 1.17, Head = 1.08, Hands = 1.15 },
	},

	--[[
		The Huntsman of the King's Wood (area 6, docs/systems/Forest.md). No `AI` block: he sees only light, and
		`Server/World/Trial/Huntsman` walks him with `Domain/HuntsmanBrain`. He cannot die: his health is a wall, and when he
		has taken `configs/Forest.Huntsman.Endure` he goes back into the dark for a while and is made whole again.
	]]
	the_huntsman = {
		DisplayName = "The Huntsman",
		Faction = "Enemies",
		Archetype = "Boss",
		MaxHealth = 100000,
		Armour = 0.1,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Boss",
		Abilities = {},
		Body = { "dead_huntsman" }, -- (a hood and a cape over a wool coat, a stag's skull in the hood; bare hands, no spear)
	},

	--[[
		The Drowned One of the Drowned Yards (areas 2 and 3, docs/systems/DrownedYards.md). No `AI` block: it feels the water, and
		`Server/World/Trial/Drowned` carries it with `Domain/DrownedBrain`; out of the water it runs on its hands. It cannot die.
		Its numbers: configs/Yards.Drowned.
	]]
	the_drowned = {
		DisplayName = "The Drowned One",
		Faction = "Enemies",
		Archetype = "Boss",
		MaxHealth = 100000,
		Armour = 0.1,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Boss",
		Abilities = {},
		OwnLook = true, -- (always as pale as it was made: Domain/DeadLook leaves it)
		Body = { "the_drowned" }, -- (a starved body half as large again, pale and smooth, weed and hair over its face: tools/BuildYards "body")
	},

	--======================================================================
	-- THE CURED — area 3
	--======================================================================

	--[[
		The five in the kitchens, once the recipe has been cooked and fed to
		them. Three fight in melee, two carry bows, and they follow the party
		for the rest of the run.

		They are Players faction, not Neutral: they have to be able to take a
		hit meant for the player, and enemy targeting has to see them as worth
		attacking. A Neutral ally the dead ignore is not an ally.
	]]
	cured_villager = {
		DisplayName = "Villager",
		Faction = "Players",
		Archetype = "Npc",
		-- living people since 2026-12-26: the cured were the dead of the same room with another face put on
		Body = { "living_man", "living_woman" },
		Cured = true,
		MaxHealth = 120,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Standard",
		Abilities = {},
		AI = {
			DetectionRadius = 90,
			AttackRange = 6,
			LeashRadius = 200, -- long: they follow the party, they do not go home
			ArrivalRadius = 4,
			Follow = true, -- with nothing to fight they walk to the nearest player
			MoveSpeed = 12,
			AttackCooldown = 1.5,
			Windup = 0.8,
			Strike = 0.15,
			Recover = 0.6,
			AttackDamage = 10,
			AttackDamageType = "Physical",
		},
	},

	--[[
		The prisoner of the Rows (chamber 7). A living villager tied to a chair in
		the tavern; when he is untied he walks with the party to the gate and,
		if he lives to the end of the run, the whole team earns more gold. He does
		not fight (DetectionRadius 0: he never takes a target), he only keeps up, and
		the dead go for him because he is on the players' side.
	]]
	prisoner_villager = {
		DisplayName = "Prisoner",
		Faction = "Players",
		Archetype = "Npc",
		Body = { "living_man" }, -- he was tied to a chair: nothing in his hands
		Cured = true,
		MaxHealth = 90,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Standard",
		Abilities = {},
		AI = {
			DetectionRadius = 0,
			AttackRange = 0,
			LeashRadius = 300,
			ArrivalRadius = 4,
			Follow = true,
			MoveSpeed = 11,
			AttackCooldown = 999,
			AttackDamage = 0,
			AttackDamageType = "Physical",
		},
	},

	--[[
		The scribe of the keep (chamber 9): the one living thing in it. A static body at his desk: no brain,
		no combat entity, nothing to hit (EnemyService.spawnStatic). Trial/Scribe gives him a voice.
	]]
	scribe_npc = {
		DisplayName = "Scribe",
		Faction = "Neutral",
		Archetype = "Npc",
		Body = { "living_scribe" },
		Cured = true,
		MaxHealth = 1,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Standard",
		Abilities = {},
	},

	cured_villager_bow = {
		DisplayName = "Villager (bow)",
		Faction = "Players",
		Archetype = "Npc",
		Body = { "living_archer" },
		Cured = true,
		MaxHealth = 90,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Standard",
		Abilities = {},
		AI = {
			DetectionRadius = 120,
			AttackRange = 65,
			MinRange = 18,
			LeashRadius = 200,
			ArrivalRadius = 4,
			Follow = true,
			MoveSpeed = 12,
			AttackCooldown = 2.6,
			-- he draws before he shoots (until 2026-12-26 the arrow left a bow nobody had drawn); as many arrows a minute as before
			Windup = 0.9,
			Strike = 0.1,
			Recover = 0.5,
			AttackDamage = 10,
			AttackDamageType = "Physical",
		},
		Ranged = {
			Projectile = "arrow",
			Speed = 120,
			Damage = 11,
			DamageType = "Physical",
			Spread = 0.05,
			LeadFactor = 0.6,
			MaxRange = 150,
		},
	},

	--======================================================================
	-- PLACEHOLDERS — still referenced by the vertical slice
	--
	-- Kept because configs/Encounters, configs/Missions and ObjectiveTrackers
	-- point at these ids. They are NOT balanced content; the roster above is.
	--======================================================================

	training_dummy = {
		DisplayName = "Training Dummy",
		Faction = "Enemies",
		Archetype = "Construct",
		MaxHealth = 100,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Standard",
		Abilities = {},
		AI = {
			DetectionRadius = 30,
			AttackRange = 6,
			LeashRadius = 50,
			ArrivalRadius = 3,
			MoveSpeed = 10,
			AttackCooldown = 1.5,
			AttackDamage = 10,
			AttackDamageType = "Physical",
		},
	},

	-- Neutral NPC placeholder for Defend / Escort objective targets. No AI block,
	-- so it stays passive; Escort movement is driven by the objective tracker.
	villager_npc = {
		DisplayName = "Villager (placeholder)",
		Faction = "Neutral",
		Archetype = "Npc",
		MaxHealth = 60,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Standard",
		Abilities = {},
	},

	undead_brute = {
		DisplayName = "Undead Brute (placeholder)",
		Faction = "Enemies",
		Archetype = "Undead",
		MaxHealth = 200,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Elite",
		Abilities = {},
		AI = {
			DetectionRadius = 90,
			AttackRange = 7,
			LeashRadius = 190,
			ArrivalRadius = 3,
			MoveSpeed = 8,
			AttackCooldown = 2.0,
			AttackDamage = 20,
			AttackDamageType = "Physical",
		},
	},

	fallen_champion = {
		DisplayName = "Fallen Champion (placeholder boss)",
		Faction = "Enemies",
		Archetype = "Boss",
		MaxHealth = 800,
		Stats = {},
		DamageType = "Physical",
		Resistances = {},
		Tier = "Boss",
		Abilities = {},
		AI = {
			DetectionRadius = 110,
			AttackRange = 8,
			LeashRadius = 220,
			ArrivalRadius = 3,
			MoveSpeed = 9,
			AttackCooldown = 2.5,
			AttackDamage = 35,
			AttackDamageType = "Physical",
		},
	},
}

return table.freeze(Enemies)

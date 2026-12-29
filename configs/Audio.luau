--[[
	Config: Audio (2026-11-14)
	The quiet sounds the developer asked for: "when a player hits a zombie, a very quiet sound; a very quiet sound all
	through the game; and when someone draws his sword to fight, very light, barely heard."

	Played by Client/Controllers/AudioController. Volumes are of a Sound (0..1); they are kept LOW on purpose.
	Every id is a Roblox audio asset. The ones marked PSE are from Pro Sound Effects, Roblox's licensed library (free to
	use in any experience). An id can be swapped here without touching code (the ElevenLabs set made for the game will
	take these places when it is uploaded: docs/systems/Sound.md).

	Read via: Config.get("Audio")
]]

--[[
	2026-11-15, the developer: "put sound in the game, it has nothing so far" (every sound played, but at 0.035 to 0.16
	of full: inaudible), and then: "some letters are loud and some cannot be heard; medium to high; take away the
	zombies' sound; a general sound in the game, medium; a sound of lightning with the white flash; very quiet boot steps;
	and take away the blade at the start".

	EVERY NUMBER HERE WAS MEASURED (tools/SoundMeter: each clip played silently into an AudioAnalyzer; peak at volume 1,
	and where in the clip it strikes). A volume is the loudness wanted divided by the clip's own peak, so one clip that is
	quiet by nature (the far thunder, peak 0.19) is not lost beside one that is loud (the sword drawn, 1.0). `Start` skips
	a clip's silent lead (the book strikes 0.85 s in, the lightning cracks 1.4 s in) so the sound lands WITH its moment.
	Loudness aimed at (peak x volume): the world under everything about 0.03 of loudness, steps 0.06, a blow 0.4, a
	swing 0.3, the letters 0.45, the title and the lightning 0.4 to 0.75.
]]
local Audio = {
	-- all through the game: a low drone under the ground and a far wind (mean loudness 0.058 and 0.035 at full)
	Ambient = {
		{ Id = "rbxassetid://9114353261", Volume = 0.55, Speed = 0.92 }, -- PSE: a deep, uneasy rumble
		{ Id = "rbxassetid://9125742262", Volume = 0.45, Speed = 0.7 }, -- PSE: airy, windy, constant (slowed: a far wind)
	},
	AmbientFadeSeconds = 6, -- it comes up slowly after the loading screen
	Hit = {
		Ids = { "rbxassetid://138812618450834" }, -- peak 0.91
		Volume = 0.45,
		PitchMin = 0.82,
		PitchMax = 1.05,
		RollOffMax = 45, -- studs: beyond this it is not heard
		Gap = 0.06, -- seconds: two hits on one body closer than this make one sound
	},
	-- a blow on plate, over the thud: a smith's iron, small (HitFeel.Burst.Iron says which bodies)
	Iron = {
		Ids = { "rbxassetid://9113445305", "rbxassetid://9113447422" }, -- PSE: an anvil struck (peak 0.59, 0.58, at 0.02 s)
		Volume = 0.5,
		PitchMin = 1.15,
		PitchMax = 1.4,
		RollOffMax = 55,
	},
	--[[
		A BLADE MEETS THE PLACE ITSELF (2026-12-30; HitFeel.Stone says which of these, and when). Steel on stone is a hard high
		ring that is cut short, and a few grains of stone come down after it; wood takes the edge with a knock; earth hardly
		sounds at all. The ring is the loudest of them on purpose: whoever hunts you hears it too.
	]]
	BladeStone = { Ids = { "rbxassetid://9113445305", "rbxassetid://9113447422" }, Volume = 0.4, PitchMin = 1.6, PitchMax = 1.85, RollOffMax = 90, Cut = 0.55 },
	StoneChip = { Ids = { "rbxassetid://9118627392", "rbxassetid://9118627630" }, Volume = 0.18, PitchMin = 1.5, PitchMax = 1.8, RollOffMax = 45, Cut = 0.5 },
	BladeWood = { Ids = { "rbxassetid://9120950231", "rbxassetid://9120946512" }, Volume = 0.5, PitchMin = 0.8, PitchMax = 0.92, RollOffMax = 55 },
	BladeEarth = { Ids = { "rbxassetid://9114523345", "rbxassetid://9114523358" }, Volume = 1.0, PitchMin = 1.15, PitchMax = 1.3, RollOffMax = 35 },
	--[[
		THE BOW (2026-12-30, the developer: "a small sound when he draws it and when he lets it go"). Our own, made from nothing
		(tools/sounds/bow.js; two of each, every one with a peak of 0.7). DRAWN: the nock clicks, the yew bends, its fibres slip
		faster and faster. It is played exactly as fast as the arms draw, so the last creak comes with the full draw, and it
		stops when the string is let go or let down. `Long`: seconds of the clip.
	]]
	BowDraw = { Ids = { "rbxassetid://83537427476660", "rbxassetid://100790917596133" }, Volume = 0.32, PitchMin = 1, PitchMax = 1, RollOffMax = 26, Long = 0.98 },
	-- LOOSED: the string hits its stop, hums a tenth of a second, the feathers hiss away
	BowLoose = { Ids = { "rbxassetid://114453126060720", "rbxassetid://117601474388956" }, Volume = 0.55, PitchMin = 0.96, PitchMax = 1.05, RollOffMax = 55 },
	-- a blow on a raised shield: iron struck low, and the wood behind it (both at once)
	ShieldIron = {
		Ids = { "rbxassetid://9113445305", "rbxassetid://9113447422" },
		Volume = 0.42,
		PitchMin = 0.62,
		PitchMax = 0.76,
		RollOffMax = 60,
	},
	ShieldWood = {
		Ids = { "rbxassetid://9113484814" },
		Volume = 0.5,
		PitchMin = 0.82,
		PitchMax = 0.96,
		RollOffMax = 60,
	},
	-- a blow YOU take
	Hurt = {
		Ids = { "rbxassetid://9113510182" }, -- PSE: a forceful body hit (peak 0.72, at 0.04 s)
		Volume = 0.55,
		PitchMin = 0.72,
		PitchMax = 0.86,
		RollOffMax = 30,
	},
	--[[
		THE DEAD ARE HEARD AGAIN (2026-12-27, the developer: "a sound for the zombies, more realistic, and if it can be a
		splat, as if blood is heard, but not strongly: weak"). Our own clips now (assets/Audio/Dead), each brought to the same
		peak, 0.7, so a volume here is the loudness wanted divided by 0.7. Aimed at: a voice near you 0.17, one struck 0.21,
		the last breath 0.19, the wet sound 0.13 (the thud of the blow it lies under is 0.41).
	]]
	-- who has a voice, and how deep it is (each body is a little higher or lower than the next, for good)
	DeadVoices = {
		undead_shambler = 0.92,
		undead_crawler = 0.88,
		undead_runner = 1.06,
		undead_spearman = 0.9,
		undead_archer = 0.95,
		undead_brute = 0.8,
		undead_brute_heavy = 0.76,
		undead_knight = 0.8,
		plague_doctor = 0.68,
		the_huntsman = 0.7,
	},
	-- one of them near you, now and then; and one that has just seen you
	DeadMoan = {
		Ids = { "rbxassetid://139712233475107", "rbxassetid://108413622318266", "rbxassetid://110637740667346" },
		Volume = 0.24,
		PitchMin = 0.94,
		PitchMax = 1.05,
		RollOffMax = 48,
		Near = 44, -- studs from your ears: only these are chosen from
		EveryMin = 4, -- seconds from one to the next
		EveryMax = 9,
		SeenChance = 0.6, -- of one that sees you
		SeenGap = 1.4, -- seconds between two of those, whoever they are: a crowd is not a choir
	},
	-- the breath knocked out of one that is struck and does not fall
	DeadHurt = {
		Ids = { "rbxassetid://123186167156013", "rbxassetid://99998386357842", "rbxassetid://91445743936521" },
		Volume = 0.3,
		PitchMin = 0.94,
		PitchMax = 1.06,
		RollOffMax = 45,
		Chance = 0.6,
	},
	-- the last breath
	DeadLast = {
		Ids = { "rbxassetid://99607547033254", "rbxassetid://100255483573786" },
		Volume = 0.27,
		PitchMin = 0.92,
		PitchMax = 1.04,
		RollOffMax = 45,
	},
	-- wet, small and dull, under the thud (not on plate: that rings). Heard, never seen
	DeadWet = {
		Ids = { "rbxassetid://81836070762863", "rbxassetid://117873739951034", "rbxassetid://110638905662421" },
		Volume = 0.19,
		PitchMin = 0.84,
		PitchMax = 1.04,
		RollOffMax = 38,
	},
	-- a body coming down on the ground
	Fall = {
		Ids = { "rbxassetid://9113484814" }, -- PSE: a body hit, slowed: a weight on the ground (peak 0.63, at 0.04 s)
		Volume = 0.4,
		PitchMin = 0.55,
		PitchMax = 0.68,
		RollOffMax = 40,
	},
	-- the siege engine of area 8 (Client/EngineController): a tooth of its ratchet, the great arm going over, wood and
	-- stone coming down on the frame, the stone it throws landing. The same clips as above, slowed until they are heavy.
	EngineTooth = { Ids = { "rbxassetid://9120299710" }, Volume = 0.6, PitchMin = 0.42, PitchMax = 0.47, RollOffMax = 60 },
	EngineSwing = { Ids = { "rbxassetid://9120972321" }, Volume = 1.6, PitchMin = 0.40, PitchMax = 0.44, RollOffMax = 110 },
	EngineThump = { Ids = { "rbxassetid://9113484814" }, Volume = 0.8, PitchMin = 0.42, PitchMax = 0.48, RollOffMax = 110 },
	EngineStone = { Ids = { "rbxassetid://9113484814" }, Volume = 1.3, PitchMin = 0.30, PitchMax = 0.34, RollOffMax = 220 },
	-- the things of a room that a hand moves (Client/Controllers/FixtureController), each heard where it is drawn moving.
	-- `Start` skips a clip's lead, `Cut` lets it die away after so many seconds.
	LidCreak = { Ids = { "rbxassetid://9120829478" }, Volume = 0.45, PitchMin = 0.95, PitchMax = 1.15, RollOffMax = 45, Start = 0.35, Cut = 1.0 }, -- an old wooden hinge
	LidKnock = { Ids = { "rbxassetid://9120950231", "rbxassetid://9120946512" }, Volume = 0.55, PitchMin = 1.0, PitchMax = 1.15, RollOffMax = 45 },
	LeverThrow = { Ids = { "rbxassetid://9113561873" }, Volume = 0.8, PitchMin = 0.82, PitchMax = 0.9, RollOffMax = 90 }, -- a boxcar's latch: three clanks
	BellStroke = { Ids = { "rbxassetid://98776183972329" }, Volume = 0.8, PitchMin = 1, PitchMax = 1, RollOffMax = 170 }, -- our own (tools/sounds/bell.js)
	KeyIn = { Ids = { "rbxassetid://9113561873" }, Volume = 0.35, PitchMin = 2.1, PitchMax = 2.3, RollOffMax = 40, Cut = 0.16 }, -- iron into iron
	KeyTurn = { Ids = { "rbxassetid://9113561873" }, Volume = 0.6, PitchMin = 1.3, PitchMax = 1.4, RollOffMax = 60, Cut = 0.7 }, -- the wards give, the bolt draws back
	RopePull = { Ids = { "rbxassetid://9120805879" }, Volume = 1.2, PitchMin = 0.9, PitchMax = 1.05, RollOffMax = 30 },
	BellowsBlow = { Ids = { "rbxassetid://9114463219" }, Volume = 0.8, PitchMin = 0.62, PitchMax = 0.7, RollOffMax = 45, Start = 0.2 }, -- a breath into the coals
	RopeFall = { Ids = { "rbxassetid://9120805879" }, Volume = 0.9, PitchMin = 0.62, PitchMax = 0.72, RollOffMax = 30, Cut = 0.45 }, -- a loose rope on boards
	BeamFall = { Ids = { "rbxassetid://9126260819", "rbxassetid://9120860399" }, Volume = 0.6, PitchMin = 0.68, PitchMax = 0.85, RollOffMax = 80, Start = 0.1 },
	StoneFall = { Ids = { "rbxassetid://9118627392", "rbxassetid://9118627630" }, Volume = 0.4, PitchMin = 0.75, PitchMax = 1, RollOffMax = 50 },
	DoorIron = { Ids = { "rbxassetid://9116799404" }, Volume = 1.6, PitchMin = 0.8, PitchMax = 0.86, RollOffMax = 90, Cut = 2.5 },
	DoorWood = { Ids = { "rbxassetid://9120829478" }, Volume = 0.6, PitchMin = 0.72, PitchMax = 0.8, RollOffMax = 60, Start = 0.35, Cut = 2.2 },
	DoorKnock = { Ids = { "rbxassetid://9114543259" }, Volume = 0.45, PitchMin = 0.6, PitchMax = 0.68, RollOffMax = 90, Start = 0.68, Cut = 0.8 },
	GateRise = { Ids = { "rbxassetid://9119077404" }, Volume = 1.0, PitchMin = 0.9, PitchMax = 0.9, RollOffMax = 220 }, -- a ratchet, tooth by tooth
	-- the works of the areas (configs/Works; Client/WorksController)
	SupperBell = { Ids = { "rbxassetid://98776183972329" }, Volume = 0.85, PitchMin = 2.15, PitchMax = 2.2, RollOffMax = 260, Cut = 1.6 }, -- our own bell, a small one
	ChainPull = { Ids = { "rbxassetid://9113561873" }, Volume = 0.6, PitchMin = 1.05, PitchMax = 1.15, RollOffMax = 60, Cut = 0.8 },
	FatPour = { Ids = { "rbxassetid://9114463219" }, Volume = 1.7, PitchMin = 0.42, PitchMax = 0.48, RollOffMax = 120, Start = 0.15 },
	FatBurn = { Ids = { "rbxassetid://86364224123797" }, Volume = 0.45, PitchMin = 1, PitchMax = 1, RollOffMax = 90 }, -- our own (tools/sounds/blaze.js)
	RamRoll = { Ids = { "rbxassetid://9112778661" }, Volume = 0.7, PitchMin = 0.62, PitchMax = 0.86, RollOffMax = 120 }, -- an old wagon, PSE
	RamDraw = { Ids = { "rbxassetid://9120829478" }, Volume = 0.9, PitchMin = 0.55, PitchMax = 0.6, RollOffMax = 90, Start = 0.35, Cut = 0.9 },
	RamBlow = { Ids = { "rbxassetid://9113484814" }, Volume = 1.5, PitchMin = 0.34, PitchMax = 0.38, RollOffMax = 220 },
	WoodBreak = { Ids = { "rbxassetid://9120800171" }, Volume = 1.0, PitchMin = 0.8, PitchMax = 0.9, RollOffMax = 160, Cut = 2.2 }, -- PSE: heavy wood broken through
	BoardFall = { Ids = { "rbxassetid://9126260819", "rbxassetid://9120860399" }, Volume = 0.8, PitchMin = 0.55, PitchMax = 0.7, RollOffMax = 110, Start = 0.1 },
	-- the mother's song, hummed (our own: tools/sounds/lullaby.js): it leads the player across the Rows to the house
	Lullaby = { Ids = { "rbxassetid://138785903528862" }, Volume = 0.85, PitchMin = 1, PitchMax = 1, RollOffMax = 420, Near = 26 },
	HeapBreak = { Ids = { "rbxassetid://9113484814" }, Volume = 1.6, PitchMin = 0.28, PitchMax = 0.31, RollOffMax = 300 }, -- a stone as big as a barrel goes into the heap
	HeapFall = { Ids = { "rbxassetid://9118627392", "rbxassetid://9118627630" }, Volume = 1.4, PitchMin = 0.42, PitchMax = 0.5, RollOffMax = 260 }, -- and what it threw comes down
	GateStop = { Ids = { "rbxassetid://9113561873" }, Volume = 0.9, PitchMin = 0.5, PitchMax = 0.55, RollOffMax = 220 },
	-- the lobby's practice yard (Client/Controllers/PracticeController): a blow on a sack of straw, a crossbow's string let
	-- go, its bolt in wood
	StrawHit = { Ids = { "rbxassetid://9113484814" }, Volume = 0.55, PitchMin = 0.95, PitchMax = 1.12, RollOffMax = 45 },
	CrossbowLoose = { Ids = { "rbxassetid://9113561873" }, Volume = 0.55, PitchMin = 1.75, PitchMax = 1.9, RollOffMax = 55, Cut = 0.14 },
	BoltHit = { Ids = { "rbxassetid://9120950231", "rbxassetid://9120946512" }, Volume = 0.6, PitchMin = 1.25, PitchMax = 1.45, RollOffMax = 60 },
	-- the lobby's smith: his hammer on the anvil, blow after blow, so not loud (Client/Controllers/FolkController)
	SmithBlow = { Ids = { "rbxassetid://9113445305", "rbxassetid://9113447422" }, Volume = 0.34, PitchMin = 0.9, PitchMax = 1.02, RollOffMax = 80 },
	-- a sword drawn to fight (not at a spawn, not when the scene gives it back: AudioController)
	Draw = {
		Id = "rbxassetid://9119747260", -- PSE: sword out of a scabbard (peak 1.0)
		Volume = 0.4, -- (it was 0.25; asked for again on 2026-12-28, so it was not heard)
		Kinds = { sword = true }, -- by configs/Gear.Weapons[id].Kind
		RollOffMax = 30,
	},
	-- a blade through the air, at every swing of every player (heard by all near)
	Swing = {
		Ids = { "rbxassetid://9120972321" }, -- PSE: whoosh, slicing air (peak 0.35; its twin was 0.14 and is gone)
		Volume = 0.85,
		PitchMin = 0.94,
		PitchMax = 1.06,
		RollOffMax = 40,
		-- each cut has its own voice (Shared/Anim/SwordMoves): the great one from above is slow and deep, a thrust is short
		Moves = { sword_fell = 1.0, sword_back = 1.07, sword_crown = 0.84, sword_thrust = 1.18 },
	},
	-- a foot coming down, every step of every player: boots on earth, VERY quiet (many players hear them all)
	Steps = {
		Ids = { "rbxassetid://9114523345", "rbxassetid://9114523358" }, -- PSE: a foot stomp, one each (peak 0.26, 0.31)
		Volume = 0.22,
		RunMult = 1.35, -- running is a little louder
		DuckMult = 0.35, -- crouched, hardly anything (that is what crouching is for)
		PitchMin = 0.78,
		PitchMax = 0.92, -- lower: heavier, duller
		RollOffMin = 3,
		RollOffMax = 26,
		-- a jump and coming down again (2026-12-24: the same boots; Roblox's own plain jump and landing, 0.65, stood
		-- out over steps this quiet and are silenced): a light push off, then both feet, duller, by the time in the air
		JumpMult = 0.8,
		LandMult = 1.7,
		LandPitch = 0.68,
	},
	-- the screen's own sounds (flat, not in the world): Client/UI/Sfx
	Ui = {
		-- a typewriter key (ONE strike, 0.04 s into a 0.54 s clip, peak 0.81): every other letter of a line, the whole
		-- strike every time (it was cut at 0.07 s, and a sound starts a frame or two late: some letters lost it all)
		Type = { Id = "rbxassetid://9120299710", Volume = 0.55, PitchMin = 0.97, PitchMax = 1.06, Every = 2 },
		-- a leather-bound book opening (it strikes 0.85 s in, peak 0.33): a speaker's name appearing, the pack opening
		Name = { Id = "rbxassetid://9118835414", Start = 0.78, Volume = 0.9, PitchMin = 1.0, PitchMax = 1.06, Cut = 0.75 },
		Pack = { Id = "rbxassetid://9118835414", Start = 0.78, Volume = 0.8, PitchMin = 1.05, PitchMax = 1.12, Cut = 0.75 },
		-- a deep far blow as the title comes up (strikes 0.26 s in, peak 0.33)
		Title = { Id = "rbxassetid://9119388384", Start = 0.2, Volume = 1.2, PitchMin = 0.85, PitchMax = 0.85 },
		-- the lightning itself: a sharp hissing crack WITH the white flash (it cracks 1.4 s in, peak 0.72)
		Crack = { Id = "rbxassetid://9116282875", Start = 1.3, Volume = 1.0, PitchMin = 0.95, PitchMax = 1.05 },
		-- and the thunder rolling after it (peak 0.19 by nature: a high volume to be heard)
		Thunder = { Ids = { "rbxassetid://9113169432" }, Volume = 1.8, PitchMin = 0.85, PitchMax = 1.0, Delay = 0.7 },
	},
}

return table.freeze(Audio)

--!strict
--[[
	Config: Forest
	The numbers of area 6, the King's Wood (docs/systems/Forest.md): where the wood lies, how dark it is, how the Huntsman
	moves, how the fires are lit, what is written. The stone, the trees and the ground are made by `tools/BuildForest.luau` and
	`tools/ForestDress.luau`, which leave a named mark at each place (`Decorations.Area6.Forest.Marks.<Name>`) for the trial.

	WORDS. *Inner wood* = the part inside the castle walls. *The Hollow* = the old moat beyond the broken west wall, closed on
	its far side by a bank of earth (2026-12-27: the wood beyond it is only looked at). *Watch-fire* = an iron fire basket on a
	stone foot.

	Compass: the party walks toward -z ("south"). The way in from the Great Pit is in the north wall at the east end; the way out to
	the Rows is in the south wall at the west end; the breach is in the west wall.

	Read via: Config.get("Forest")
]]

local Forest = {
	-- The area it replaces: the Great Hall (the old trial is kept in `RetiredTrials`).
	Area = 6,

	--======================================================================
	-- WHERE (studs; the ground inside the walls is at y 2)
	--======================================================================
	-- inside the walls: between the faces of the two cross-walls (z -1244 and -1463; the gate towers and the side towers stand
	-- into the yard, and the builder keeps the trees off every stone of the castle)
	Inner = { X0 = -171, X1 = 171, Z0 = -1246, Z1 = -1461 },
	-- the gap the wood broke in the west wall: between two of its buttresses, north of the side tower (z -1324 .. -1387)
	Breach = { Z0 = -1268, Z1 = -1306, WallX = -188 },
	Hollow = { X0 = -232, X1 = -302, Z0 = -1236, Z1 = -1474, Floor = -6, Channel = { X0 = -260, X1 = -272, Depth = 4 } },
	-- Beyond the moat. AreaService counts this box as area 6 too (outside the walls nothing else is any area).
	Outer = { X0 = -302, X1 = -610, Z0 = -1236, Z1 = -1474 },
	-- the dams that hold the moat's water back at both ends of the Hollow
	Dams = { -1232, -1478 },

	-- The way in (from the Great Pit) and the way out (to the Rows), for the paths
	WayIn = Vector3.new(153, 2, -1248),
	WayOut = Vector3.new(-153, 2, -1460),

	--======================================================================
	-- THE DARK
	--======================================================================
	-- the light zone covers all of it: `configs/LightZones` profile `Forest`
	LightProfile = "Forest",

	--======================================================================
	-- THE WATCH-FIRES
	--======================================================================
	Fires = {
		{ id = "orchard", name = "the old orchard", at = Vector3.new(-96, 2, -1268) },
		{ id = "camp", name = "the charcoal burners' clearing", at = Vector3.new(96, 2, -1436) },
		{ id = "hollow", name = "the Hollow", at = Vector3.new(-266, -6, -1436) },
	},
	Fire = {
		Hold = 3, -- lighting it: your back is to the wood while you do
		CatchSeconds = 5, -- it grows for this long before its light is a safe place
		Glow = 16, -- studs: inside a lit fire's light he does not come
		Range = 34, -- the fire's own light
		Brightness = 2.4,
		Color = Color3.fromRGB(255, 150, 70),
		-- a candle burns at the foot of each until it is lit, so that it is found between the trees
		Candle = { Range = 20, Brightness = 1.5 },
	},
	-- Each fire that burns wakes some of the dead in the leaves, at the Rise marks nearest it: the first fire, the second, the
	-- third. `count` for one player, `full` for eight (Shared/Scaling.many): seven to ten in all.
	Rise = { { count = 2 }, { count = 2, full = 3 }, { count = 3, full = 5 } },

	-- Where the two photographs lie (marks): the shed in the orchard, the charcoal burners' hut
	PictureMarks = { "Pitch4", "Pitch1" },

	--======================================================================
	-- THE HUNTSMAN
	--======================================================================
	Huntsman = {
		Id = "the_huntsman",
		Height = 8, -- to the top of his hood
		Speeds = {
			Stalk = { 8.5, 10, 11.5, 13 }, -- with 0, 1, 2, 3 fires burning (a body walks at 16: you can always walk away)
			Far = 15, -- farther than FarBeyond he hurries
			Away = 18, -- going away
		},
		FarBeyond = 90,
		-- one pair of eyes holds him: this far, this many degrees either side of where you face (as wide as the widest picture,
		-- counted to the edge of him: Shared/World/Sight), along a clear line
		-- (his eyes shine exactly that far; the light of a lantern ends sooner: who sees his eyes has him)
		See = { Reach = 42, HalfAngle = 62, Half = 1.8 },
		-- Domain/HunterGlow: his eyes from so far; and a breath of cold light before the skull, so that at ten studs, where your
		-- lantern ends, it is a skull and two raised hands and not a hole in the mist
		Glow = { Range = 6, Brightness = 0.3, Color = Color3.fromRGB(150, 166, 196), Eyes = 42 },
		Wake = 0.45, -- seconds: a glance away is forgiven
		KillReach = 3.1, -- he is on you
		TouchReach = 1.9, -- you walked into him
		-- nobody stares for ever: the lantern goes out for a breath, and he comes nearer (never this near)
		Gutter = { After = 7, Within = 40, Seconds = 0.75, Speed = 9, Nearest = 9 },
		FirstSeconds = 12, -- the wood is quiet for this long
		AwaySeconds = 24, -- after he has had somebody
		-- (his hands come up to a face: Shared/Anim/ZombieAnims "seize")
		Windup = 1.0,
		Strike = 0.2,
		Recover = 1.2,
		--[[
			WHILE YOU LIGHT A FIRE (Trial/Huntsman.whileLighting). The first one: he is put down a free lane behind you, comes up it
			while your hands are full, and stops `Stop` studs behind you; the horn is blown there. `Lead`: he is so many seconds
			on his way. `Side, Wide, Over, Rise`: Domain/HuntsmanWays.behind. He takes nobody until the fire burns, and is gone
			for `Gone` seconds when nobody looks. `Least`: while it catches he comes this near, if they do not look at him.
		]]
		Behind = { Stop = 9.5, Least = 4, Lead = 2.4, Side = 54, Wide = 1.8, Over = 3, Rise = 4, Gone = 12 },
		--[[
			THE FIRST MEETING (Trial/Huntsman.reads, .goesPast): where the rule is learnt. Whoever reads the gamekeepers' board first has
			him behind them when they put it down, up a free lane so many studs long (`Far`: the first that is free); he does not
			stir until somebody has looked at him, or for `Wait` seconds. On the board lies his shadow (Shared/Fear/Frights/ShadowOnBoard).
			If nobody reads it: when the first of them is `From` studs into the wood a branch breaks, and he stands on the way they
			came, so many studs `Behind`. Then, for `Gentle` seconds, he walks as he always does and takes nobody (`Near`: so near he
			comes); and then he is gone for `Gone`.
		]]
		Meeting = {
			Still = "tilt",
			Far = { 16, 14, 18, 12.5 },
			Wait = 75,
			Near = 9,
			Gentle = 12,
			Gone = 12,
			Past = { From = 58, Behind = { 32, 28, 36, 24 }, Wait = 10 },
		},
		--[[
			THE LAST ROAD (Trial/Huntsman.lastRoad). Three fires burn, the gate is up, and the last of the living comes within `From` studs
			of it: a branch breaks, and he stands so many studs `Behind` them. Now they must run. He is quick, and they are quicker;
			but whenever he is farther than `Lost` behind and nobody looks, he is put down `Again` behind them. Who moves is not taken:
			only who has stood still for `Stood` seconds (`Near`: so near he comes to the others). `Breaks`: a branch, the first time he is
			so near. At the `Edge` of the wood he stops, and looks after them. `Way`: the road (the eyes beside it, on every
			screen: Shared/Fear/Frights/LastRoad).
		]]
		Road = {
			From = 126,
			Behind = 34,
			Wait = 2.2,
			Lost = 30,
			Again = 22,
			Near = 7,
			Stood = 1.5,
			Breaks = { 26, 20, 14 },
			Edge = Vector3.new(-153, 2, -1457),
			Way = { Vector3.new(4, 2, -1330), Vector3.new(-30, 2, -1392), Vector3.new(-96, 2, -1440), Vector3.new(-153, 2, -1462) },
		},
		-- half behind a trunk (Domain/HuntsmanWays.peek): the thinnest that hides him, how far from him it may be, how far from you;
		-- he waits there so long to be looked at, and does it no more often than this
		Peek = { Radius = 0.8, Within = 8, From = 13, To = 34, Wait = 4, Every = 12, Lately = 8 },
		--[[
			ON EACH PLAYER'S OWN SCREEN (Client/Controllers/HuntsmanController). Seen: as far as `Reach`, and `Over` degrees beyond the
			edge of the picture. `Keep`: seconds out of sight before he may be stood elsewhere, `Every` so many. `Ahead`: the
			server walks him on for about so long after he has been seen here; `Least`: but never nearer than this by reckoning.
			`Lost`, `Wait`: so many studs and seconds from where the server has him, and he is put right. `Dark`: seconds he is gone
			beyond Gutter.Seconds.
		]]
		Screen = { Reach = 44, Over = 2, Keep = 0.2, Every = 0.15, Ahead = 0.2, Least = 4, Lost = 4, Wait = 0.8, Dark = 0.2 },
		-- what is heard when he is found so many studs `Nearer` than he was last seen (or a third of the way): farther than `Soft` a
		-- silence, nearer than `Full` all of it; no oftener than `Every` seconds. `Forget`: after so long it does not count
		-- where he was
		Sting = { Nearer = 5, Soft = 24, Full = 12, Every = 6, Silence = 1, Forget = 20 },
		-- once he has been so near, he may be gone when you look again: how surely, for how long, how often in a run
		Vanish = { Within = 20, Chance = 0.3, Seconds = 9, Most = 2 },

		--[[
			HOW HE STANDS WHEN SOMEBODY LOOKS (Shared/Anim/Stills draws it, Domain/HuntsmanWays.still chooses). Nobody ever sees
			him walk, so he can stand otherwise each time: the nearer, the worse, and never the same twice running.
			  from, to      studs to the one he goes for            weight, once   how often; only once in a run
			  pitch, crouch, twist, tilt, nod   the lean of his back, how low his hips are (studs), his chest turned, his head laid
			                to one side and bowed (degrees; Shared/Anim/ZombieMotion.Style)
			  R, L          an arm that hangs: { forward of straight down, out from the side, the elbow's bend }
			  hands         where his hands are: "seize" at your face, "ground", "reach" one for you, "trunk" one on it
			  foot          the foot that is off the ground             away   his back is to you      wide   his feet apart
			  look          0..1: how much his face seeks yours
		]]
		Stills = {
			{ name = "post", from = 24, to = 999, weight = 3, pitch = 0, crouch = 0.02, R = { 2, 0, 5 }, L = { 2, 0, 5 }, look = 1 },
			{ name = "wide", from = 30, to = 999, weight = 2, pitch = 3, crouch = 0.04, nod = -8, R = { 4, 26, 12 }, L = { 4, 26, 12 }, look = 1 },
			{ name = "tilt", from = 15, to = 40, weight = 3, pitch = 4, crouch = 0.05, tilt = 38, R = { 4, 2, 12 }, L = { 0, 2, 8 }, look = 1 },
			{ name = "back", from = 17, to = 32, weight = 2, once = true, away = true, pitch = 7, crouch = 0.05, nod = -26, R = { 6, 1, 14 }, L = { 4, 1, 10 }, look = 0 },
			{ name = "step", from = 12, to = 26, weight = 3, pitch = 15, crouch = 0.16, foot = "Right", twist = 14, R = { -20, 4, 26 }, L = { 36, 2, 34 }, look = 1 },
			{ name = "lean", from = 8, to = 20, weight = 3, pitch = 24, crouch = 0.35, tilt = 16, hands = "reach", R = { 8, 3, 18 }, L = { 40, 2, 20 }, look = 1 },
			{ name = "low", from = 7, to = 19, weight = 3, pitch = 58, crouch = 1.7, hands = "ground", R = { 0, 4, 10 }, L = { 0, 4, 10 }, look = 1 },
			{ name = "stoop", from = 0, to = 13, weight = 3, pitch = 64, crouch = 0.8, tilt = -20, R = { 0, 3, 8 }, L = { 0, 3, 8 }, look = 1 },
			{ name = "reach", from = 0, to = 9, weight = 4, pitch = 34, crouch = 0.5, tilt = 14, hands = "seize", R = { 60, 2, 30 }, L = { 60, 2, 30 }, look = 1 },
			-- (only with a trunk at hand)
			{ name = "peek", from = 0, to = 999, weight = 1, trunk = true, pitch = 8, crouch = 0.12, tilt = 24, hands = "trunk", R = { 6, 2, 14 }, L = { 6, 2, 14 }, look = 1 },
		},
		-- the far places he goes away to
		Hides = {
			Vector3.new(30, 2, -1270),
			Vector3.new(-130, 2, -1400),
			Vector3.new(60, 2, -1380),
			Vector3.new(-266, -6, -1300),
		},
		Spawn = Vector3.new(-60, 2, -1330),
	},
	-- said the first time somebody has him before their eyes
	Met = "He only moves when you look away.",

	--======================================================================
	-- SOUNDS (replace an Id and nothing else changes)
	--======================================================================
	Sounds = {
		-- Measured clips of Roblox's licensed library; the horn is our own (tools/sounds/horn.js). docs/systems/Sound.md
		Horn = { Id = "rbxassetid://111200933621897", Speed = 1, Volume = 0.6, Reach = 420 }, -- the hunting horn: everyone hears it
		Catch = { Id = "rbxassetid://9114463219", Speed = 0.8, Volume = 1.1, Reach = 120 }, -- a fire catching: one breath of flame
		Step = { Id = "rbxassetid://9114523358", Speed = 0.6, Volume = 1.7, Reach = 60 }, -- his step
		Branch = { Id = "rbxassetid://9120800171", Speed = 0.95, Volume = 0.5, Reach = 90, To = 0.6 }, -- a branch breaks under it
		Gate = { Id = "rbxassetid://9119077404", Speed = 0.6, Volume = 1.3, Reach = 400 }, -- a ratchet, far off
	},

	--======================================================================
	-- WHAT IS WRITTEN. English, because it is shown in the game.
	--======================================================================
	-- the gamekeepers' board at the way in
	Rule = {
		title = "Keep the King's Wood",
		sign = "the gamekeepers",
		lines = {
			"- Three fires open the gate.",
			"- The Huntsman moves when nobody looks at him.",
			"- He never comes into firelight.",
		},
	},

	Pages = {
		{
			mark = "Page5", -- by the way in, on the dead gamekeeper
			title = "A gamekeeper's note",
			sign = "Tom Hollis",
			lines = {
				"He stood by the oak all night.",
				"I watched him till dawn.",
				"Then I closed my eyes.",
			},
		},
		{
			mark = "Page6", -- the charcoal burners' hut
			title = "Scratched on a slate",
			sign = "the charcoal burner's wife",
			lines = {
				"Edwin went out for wood.",
				"I see his lantern from here.",
				"It has not moved in three nights.",
			},
		},
	},
	PagesPrize = "deed_forest_pages",
}

-- Whether `p` is in the wood: inside the walls, in the breach, in the Hollow or in the outer wood.
function Forest.contains(p: Vector3): boolean
	local function inBox(box: any): boolean
		return p.X >= math.min(box.X0, box.X1) and p.X <= math.max(box.X0, box.X1) and p.Z >= math.min(box.Z0, box.Z1) and p.Z <= math.max(box.Z0, box.Z1)
	end
	if inBox(Forest.Inner) or inBox(Forest.Hollow) or inBox(Forest.Outer) then
		return true
	end
	-- the strip between the inner wood and the Hollow, outside the wall
	return p.X < -171 and p.X > -232 and p.Z <= Forest.Inner.Z0 and p.Z >= Forest.Inner.Z1
end

return table.freeze(Forest)

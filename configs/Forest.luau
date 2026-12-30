--!strict
--[[
	Config: Forest
	The numbers of area 6, the King's Wood (docs/systems/Forest.md): where the wood lies, how dark it is, how the Huntsman
	moves, how the fires are lit, what is written. The stone, the trees and the ground are made by `tools/BuildForest.luau` and
	`tools/ForestDress.luau`, which leave a named mark at each place (`Decorations.Area6.Forest.Marks.<Name>`) for the trial.

	WORDS. *Inner wood* = the part inside the castle walls. *The Hollow* = the old moat beyond the broken west wall, closed on
	its far side by a bank of earth (2026-12-27: the wood beyond it is only looked at). *Watch-fire* = an iron fire basket on a
	stone foot.

	Compass: the party walks toward -z ("south"). The way in from the Smithy is in the north wall at the east end; the way out to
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

	-- The way in (from the Smithy) and the way out (to the Rows), for the paths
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
	Rise = { { count = 2, full = 3 }, { count = 2, full = 3 }, { count = 3, full = 4 } },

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
		-- one pair of eyes holds him: this far, this many degrees either side of where you face, along a clear line
		-- (his eyes shine exactly that far; the light of a lantern ends sooner: who sees his eyes has him)
		See = { Reach = 42, HalfAngle = 50 },
		Glow = { Eyes = 42 }, -- Domain/HunterGlow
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

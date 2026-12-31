--!strict
--[[
	Config: Pit
	Every number and every word of the GREAT PIT (area 5, docs/systems/GreatPit.md): how the road winds down, where he stands and
	how his light goes round, how one turns to stone and gets free again, what the cart does, where the stations are, the ride out.
	The rock, the timber and the cart are made by `tools/BuildPit.luau`, which leaves a named mark at each place
	(`Decorations.Area5.Pit.Marks.<Name>`) for the trial (Server/World/Trial/Pit).

	THE RULE: "His light turns you to stone. Hide."

	THE PLACE is an ellipse. Its points are told by two numbers: DEGREES round the middle (0 east, 90 north, 180 west, 270 south; the
	second round goes on after 360) and `w`, how many studs they lie in from the rim (Shared/World/Track). Along the road a place is
	told by `s`, studs from its beginning, and by how far it lies to the side: + the side of the pit, - the side of the wall.

	Compass: the party comes in at the north-west (gate 4) and leaves at the south-east. "North" is +z.

	Read via: Config.get("Pit")
]]

local Pit = {
	Area = 5,
	LightProfile = "Pit",

	--======================================================================
	-- THE GROUND
	--======================================================================
	Centre = Vector3.new(0, 0, -1105),
	Rim = { A = 115, B = 90 }, -- half its length from east to west, and from north to south
	Ground = 2,
	Floor = -40,
	Heap = { Radius = 15, Top = -34 }, -- what he stands on

	--[[
		THE ROAD: the line between the rails. Each key: { degrees, w, height }. After the last one it goes straight on for `Tail` studs,
		into the fallen tunnel.
	]]
	Road = {
		Keys = {
			{ 141, -12, 2 },
			{ 150, -8, 2 },
			{ 160, -1, 1.7 },
			{ 172, 7, 0.6 },
			{ 186, 12.6, -1.2 },
			{ 238, 15.8, -5.8 },
			{ 250, 16.6, -6.4 },
			{ 264, 17.5, -6.6 },
			{ 276, 18.2, -7.4 },
			{ 360, 23.5, -14 },
			{ 420, 27.2, -18.7 },
			{ 434, 28.1, -19.6 },
			{ 450, 29.1, -20 },
			{ 540, 34.8, -26.8 },
			{ 602, 38.7, -32.2 },
			{ 618, 39.7, -32.8 },
			{ 632, 40.6, -33.6 },
			{ 692, 44.4, -39.4 },
			{ 704, 45.2, -40 },
			{ 720, 46, -40 },
		},
		Tail = 40,
		-- from the line between the rails: so far to the pit's side it goes on, and so far to the wall's
		Inner = 5,
		Outer = 8.5,
	},
	-- nobody walks up what is steeper than this (degrees); they slide down it
	Slope = 48,

	--======================================================================
	-- THE CART OF POWDER (Shared/World/Track.roll)
	--======================================================================
	Cart = {
		Start = 13, -- where its middle stands at first (studs along the road)
		Size = Vector3.new(5, 6.6, 9.4),
		Speeds = { 9.5, 11, 12.5 }, -- one pushes, two, three and more
		Gain = 13, -- how quickly it comes to its speed (studs a second, each second)
		Brake = 24,
		-- who pushes: walks against its back, no farther from it than this, no farther to the side than that
		Reach = 3.4,
		Beside = 3.6,
		Slack = 2.6, -- what the server forgives for the way of the message
		Lost = 0.35, -- so long the server waits when it has heard nothing more
	},

	--======================================================================
	-- HE (Domain/OverseerBrain, Trial/Overseer, Shared/Anim/OverseerMotion)
	--======================================================================
	Overseer = {
		Id = "the_overseer",
		HeartFrom = 74,
		Scale = 4.1,
		Tall = 30,
		Eyes = 27, -- how high his eyes are over his feet
		Root = 9.95, -- and the middle of his body (its HumanoidRootPart)
		Breast = 21.5, -- and the place where his hands hold the mast
		Mast = 54,
		Chain = 4.4, -- from the end of the mast to the middle of the crystal
		Hook = 3.4, -- how far under it the hook hangs
		Speed = 11,
		Stride = 9,
		Turn = 2.6, -- radians a second when he turns to somebody
		-- he comes no nearer to a wall than this, and not nearer than that (level) to whom he comes for
		Wall = 9,
		Near = 32,
	},

	--======================================================================
	-- HIS LIGHT (Shared/World/Lamp)
	--======================================================================
	Lamp = {
		Colour = Color3.fromRGB(206, 226, 222),
		Before = 14, -- so far before him it hangs while he goes round
		Over = 9, -- so high over the cart
		High = 3, -- never higher
		Low = -28, -- nor lower
		Half = 19, -- half the width of the fan (degrees)
		Up = 40,
		Down = 64,
		Reach = 118,
		Close = 25, -- when it hangs over somebody: so far round it
		Ledge = { Side = 2, Up = 10 }, -- where it hangs then: from the line between the rails, and over it
		-- one round, in seconds: to the bridge, to the crane, after it; after the blast
		Rounds = { 8, 7, 6.2 },
		Red = 3.6,
		-- once in so many rounds (from the second stretch on) he lets the light go past the cart by `Past` degrees, stops, and comes
		-- back, `Beyond` it; then on again as before, or, as often as not, round the other way from then on
		Cheats = { From = 2, Every = { 3, 4 }, Past = { 36, 58 }, Beyond = { 36, 52 }, Halt = 0.8, Again = 0.55, Turns = 0.5 },
		-- a noise: he swings to it, and stays
		Point = { Swing = 0.8, Rate = 2.3, Stay = 3 }, -- (`Rate`: radians a second; a long way takes longer)
		Search = { Seconds = 6, Side = 18 },
		Back = 3,
		Take = 2.4,
		Coming = 0.45, -- so long he stands before he comes: he has felt it
		Lowers = 0.9, -- and so long the hook takes, when he is there
		Quickest = 4.6, -- never sooner than this has he anybody,
		There = 2.2, -- but whoever turns to stone under his lamp, while he looks for them, has only so long
		-- nobody moves anything for so long: he goes and looks where they are
		Bored = 45,
	},

	--======================================================================
	-- STONE (Trial/Stone, Controllers/StoneController)
	--======================================================================
	Stone = {
		After = 0.42, -- seconds in the light (one pass takes about 0.7, 0.6, 0.5 at the three speeds)
		RedAfter = 0.26, -- (0.3)
		Fades = 2, -- in the dark it goes so many times as fast
		Slow = 0.45, -- how fast one still walks when it is nearly over one
		Presses = 20,
		MostPresses = 9, -- a second: more are not counted
		Friend = 2.5, -- a friend's hands (hold E)
		FriendNear = 7,
		Safe = 1.6, -- afterwards the light does nothing for so long
		Comes = 0.3, -- so long the grey takes to go over a body
		Marks = 2, -- how many of the four marks of a body the light must reach
		Shatter = 26, -- pieces of stone that fly off
	},
	-- the dead turn to stone too, and stay: a box somebody can hide behind
	Dead = {
		Wakes = 62, -- so far before them (along the road) somebody has to be: until then nobody stands there
		After = 0.45,
		Box = Vector3.new(3, 5.8, 2.6),
		Groups = {
			-- (`count` for one player, `full` for eight)
			{ id = "undead_shambler", count = 2, full = 3, Marks = { "DeadA1", "DeadA2", "DeadA3" } },
			{ id = "undead_runner", count = 1, full = 2, Marks = { "DeadG1", "DeadG3" } },
			{ id = "undead_shambler", count = 1, full = 1, Marks = { "DeadG2" } },
			{ id = "undead_shambler", count = 2, full = 3, Marks = { "DeadC1", "DeadC2", "DeadC3" } },
		}, -- with the one of the showing: seven to ten
		Tune = { detection = 24, leash = 60, maxDrop = 3 },
	},
	-- those whom he has taken stand at his feet
	Statues = { Most = 6, Round = 9.5 },

	--======================================================================
	-- THE FIRST SHOWING: one of the dead comes up the road, and the light goes over him
	--======================================================================
	Showing = {
		Pace = 5.4, -- studs a second he walks
		First = 0.8, -- the round after it greys the living so far and no farther
		Unit = "undead_shambler",
		At = 112, -- where he stands (studs along the road)
		Side = -3.6, -- and beside its line: between the rails and the wall
		Then = 0.9, -- so long he stands there as a stone, and then the light goes on
		Walks = 82, -- how far up he comes
		Near = 62, -- somebody is so near him (along the road, or looks at him from the edge)
		Look = 0.55, -- he is so near the middle of their eyes
		Latest = 9, -- if nobody looks: so long after somebody is at the cart
		Before = 3.4, -- the light reaches him so long after he has begun to walk
		Safe = 178, -- degrees: above this his mast is too short to fetch anybody
	},

	--======================================================================
	-- THE STATIONS (all by `s`, or by degrees where the builder wants them)
	--======================================================================
	Bridge = {
		From = 253, -- degrees: here the road is broken off,
		To = 262.5, -- and here it goes on
		Wide = 9,
		Up = 80, -- degrees: so it stands before it is let down
		Seconds = 5, -- of turning, for one pair of hands
		More = 0.7, -- each further pair counts so much
		Falls = 1.5, -- the bridge comes down
		Stop = 6.4, -- the cart's middle stands so far before the edge
		Adit = 241.5,
	},
	Gallery = { From = 395, To = 414 },
	Crane = {
		At = 440, -- degrees
		Out = 15, -- how far the arm reaches over the drop
		Points = 447.5, -- where the rails part; the cart's middle stands `Stop` before it
		Stop = 6.2,
		Lean = -34, -- degrees: so the lever stands; pulled, it leans as far the other way
		Hold = 2.2,
		Turns = 1.2,
		Adit = 426,
	},
	Rock = {
		At = 621,
		Radius = 4.2,
		-- the bucket hangs from this height, on so long a rope, and is held back by so many degrees
		Pivot = 1,
		Rope = 25.9,
		Back = 42,
		Stop = 9.6,
		Hold = 0.8,
		Swings = 1.15, -- the bucket is there
		Falls = 2.1, -- and the rock is on the floor
		Adit = 606,
	},
	Ladder = { At = 541, Top = 181 },
	Fuse = {
		Hold = 1.5,
		Seconds = 8,
		Throws = 15, -- whoever is so near is thrown down
		Stop = 7.5, -- the cart's middle stands so far before the fallen stones
	},
	-- so far apart may two shelters be (tools/luau/checks/pit.js)
	Shelter = 30,
	-- degrees of the boards that stand on the edge, and of the pockets in the wall
	Screens = { 179, 204, 222, 246, 277, 302, 324, 344, 367, 421, 453, 465, 482, 508, 530, 566, 588, 628.5, 642, 662, 682 },
	Pockets = { 211, 290, 334, 378, 470, 498, 556, 646, 690 },
	Miners = { 197, 232, 286, 313, 455, 490, 548, 577 }, -- the stone ones on the road; those at the bottom are the builder's

	--======================================================================
	-- THE TUNNEL AND THE END (Shared/World/Lamp.end_)
	--======================================================================
	Tunnel = {
		Mouth = 721, -- degrees: from here on there is rock over the rails
		Wide = 11,
		High = 10,
		Room = { From = 16, To = 38, Wide = 17, High = 12 }, -- studs behind the mouth
		-- the tunnel goes into a shoulder of rock that stands out from the wall: north of the mouth, so far in (w) at the floor, as
		-- far as `Full` degrees, and none of it from `To` on
		Shoulder = { Z = -1103.4, W = 58, Full = 30, To = 48, Top = 50 },
	},
	End = {
		-- he kneels here, and looks into the mouth
		Kneel = Vector3.new(58.5, -40, -1109.5),
		Mouth = Vector3.new(69, -36, -1101),
		Hand = Vector3.new(70, -33.6, -1106.4), -- his left hand, over the rails
		LampAt = Vector3.new(60.5, -25.5, -1111),
		--[[
			While the cart runs. Each key: { seconds, feet x, feet z, degrees he looks, lamp x, y, z, kneel 0..1, reach 0..1 }. He is
			kneeling, his arm over the mouth; gets up and turns with them, his lamp in their backs; goes through the middle to meet them on
			the south side, and strikes over the rails at the third beat (462 degrees); turns after them, and reaches for them once more
			as they fly over the edge. (He goes through all of these without stopping at any: Lamp's `through`.)
		]]
		Ride = {
			{ 0, 58.5, -1109.5, 39, 60.5, -25.5, -1111, 1, 0.4 },
			{ 1.8, 58.5, -1109.5, 39, 66, -28.6, -1108, 1, 0.6 },
			{ 2.7, 58, -1109.5, 14, 67, -27, -1112, 0.95, 0.7 },
			{ 3.7, 55.5, -1109, -48, 58, -21, -1130, 0.55, 0.6 },
			{ 4.8, 50.5, -1107, -98, 40, -15.5, -1137, 0, 0.45 },
			{ 6.4, 40, -1101, -134, 14, -13, -1127, 0, 0.4 },
			{ 8.3, 28, -1094, -162, -6, -10, -1107, 0, 0.4 },
			{ 9.9, 19.5, -1087.5, -186, -17, -9, -1086, 0, 0.5 },
			{ 10.9, 15.5, -1085, -212, -18, -8.5, -1056, 0, 0.9 },
			{ 11.5, 14.5, -1084.5, -228, -13.5, -9.5, -1045.5, 0, 1 },
			{ 12, 14.5, -1084.5, -232, -17.6, -12.6, -1046.2, 0, 1 },
			{ 12.5, 14.6, -1085, -240, -23, -8.5, -1050, 0, 1 },
			{ 13.6, 16.5, -1087, -286, 14, -5, -1053, 0, 0.8 },
			{ 14.6, 21, -1090.5, -318, 46, -3, -1063, 0, 0.7 },
			{ 15.5, 28, -1095.5, -345, 68, -1, -1082, 0, 0.9 },
			{ 16.2, 32.5, -1099, -365, 81, -0.5, -1103, 0, 1 },
			{ 17.2, 33.5, -1101, -378, 72, -8, -1114, 0.15, 0.9 },
			{ 18.3, 30, -1102, -380, 55, -20, -1113, 0.5, 0.6 },
			{ 20, 25, -1102, -380, 42, -31, -1111, 0.75, 0.3 },
		},
	},

	--======================================================================
	-- THE WAY OUT: the ride (Shared/World/Track.ride)
	--======================================================================
	Ride = {
		Size = Vector3.new(5, 3.4, 10),
		Seats = 8,
		-- where one sits: four planks (studs behind the middle of the cart), two on each; so high over the line of the road
		Rows = { -3.3, -1.1, 1.1, 3.3 },
		Beside = 1.05,
		SeatAt = 3.2,
		Sits = 1.25, -- the middle of a body that sits is so high over the plank
		Under = 4.6, -- what hangs over the rails hangs so high: one who crouches passes under it
		Start = 0, -- (its middle, studs along the ride)
		PostSide = 5, -- the post with the rope one cuts: so far to its side
		From = 26, -- its middle stands so far inside the tunnel (studs behind the mouth)
		--[[
			Here it leaves the road, onto a trestle that hangs over the drop; it climbs, crosses over the road, and ends in the air. Each key:
			{ degrees, to the side of the road's own line (+ the pit), height }. From `Leap` on there is nothing under the cart until the rim.
		]]
		Leaves = 394,
		Switch = 381, -- between the two its rails lie across the road's: they are laid only when the ride begins
		Ramp = {
			{ 391, 0.8, -16.4 },
			{ 386, 3, -15.5 },
			{ 380.5, 6.2, -14.1 },
			{ 373, 8.8, -11.8 },
			{ 366, 7.9, -9.2 },
			{ 359.5, 4.4, -6.4 },
			{ 354.5, 0, -4 },
			{ 349.5, -6, -0.6 },
			{ 345.4, -12, 2.2 },
			{ 341.4, -18.4, 3.3 },
		},
		Leap = { 350.4, 343.6 }, -- degrees: where the trestle ends, and where the rim begins
		-- and on the rim, to a heap of straw by the gate
		Rim = {
			Vector3.new(112, 2.35, -1149),
			Vector3.new(119, 2.35, -1165),
			Vector3.new(126, 2.35, -1181),
			Vector3.new(133, 2.35, -1197),
		},
		-- how fast: { seconds, share }. The whole way is gone in `Seconds`.
		Seconds = 20,
		Pace = { { 0, 0 }, { 0.5, 0.03 }, { 1.5, 0.62 }, { 5, 0.92 }, { 10, 1 }, { 16, 1.12 }, { 18.6, 0.9 }, { 20, 0 } },
		Bank = 13, -- degrees, at the most
		-- what comes over the cart, and when: whoever does not crouch gets a blow
		-- (`deg`: where on the road)
		Beats = {
			{ deg = 717, kind = "arm" }, -- he kneels at the mouth, and his arm is over it
			{ deg = 621, kind = "bucket" }, -- the ore bucket swings back
			{ deg = 462, kind = "mast" }, -- he has got up and come through the middle, and strikes
			{ deg = 402, kind = "beam" }, -- a beam of the gallery has come down
		},
		Forgives = 0.28, -- seconds before and after
		Blow = 12, -- of a hundred
		Wait = 12, -- after the first is in, whoever is ready may cut the rope
		Most = 20, -- and then it goes by itself
		Hold = 0.9,
	},

	--======================================================================
	-- SOUNDS (Trial/Cue on the server; Controllers/PitController, OverseerController, StoneController). Roblox's licensed library.
	--======================================================================
	Sounds = {
		Turn = { Id = "rbxassetid://9114400413", Speed = 0.8, Volume = 1, Reach = 110 }, -- the winch (goes round and round)
		Roll = { Id = "rbxassetid://9112778661", Speed = 0.62, Volume = 0.75, Reach = 150 }, -- the cart on its rails (round and round)
		Chock = { Id = "rbxassetid://9120950231", Speed = 0.5, Volume = 1, Reach = 90 }, -- it stands still against something
		Creak = { Id = "rbxassetid://9120829478", Speed = 0.5, Volume = 1.4, Reach = 200 }, -- the bridge gives; a beam
		Timber = { Id = "rbxassetid://9126260819", Speed = 0.55, Volume = 1.8, Reach = 340 }, -- timber comes down on timber
		Boom = { Id = "rbxassetid://9119388384", Speed = 0.7, Volume = 2.2, Reach = 460 }, -- what is felt more than heard
		Iron = { Id = "rbxassetid://9113561873", Speed = 0.72, Volume = 1.2, Reach = 180 }, -- the points, a chain
		Rope = { Id = "rbxassetid://9120805879", Speed = 0.7, Volume = 1.2, Reach = 90 },
		Swing = { Id = "rbxassetid://9120972321", Speed = 0.38, Volume = 2, Reach = 170 }, -- the bucket comes
		Struck = { Id = "rbxassetid://9118627392", Speed = 0.5, Volume = 2, Reach = 260 }, -- stone on stone
		Stones = { Id = "rbxassetid://9118627630", Speed = 0.7, Volume = 1.2, Reach = 180 }, -- what comes down after it
		Fuse = { Id = "rbxassetid://9114463219", Speed = 1.9, Volume = 0.8, Reach = 120 },
		Blast = { Id = "rbxassetid://9119388384", Speed = 0.5, Volume = 3, Reach = 900 },
		-- he
		Step = { Id = "rbxassetid://9114523345", Speed = 0.32, Volume = 3, Reach = 300 },
		Groan = { Id = "rbxassetid://9116799404", Speed = 0.42, Volume = 2.4, Reach = 380 }, -- he has heard something, he comes: iron groaning
		Chain = { Id = "rbxassetid://9113561873", Speed = 0.5, Volume = 1.5, Reach = 260 }, -- the chain clanks: he has stopped the lamp
		Hum = { Id = "rbxassetid://9125742262", Speed = 1.9, Volume = 0.7, Reach = 190 }, -- the lamp itself (round and round)
		-- stone
		Turned = { Id = "rbxassetid://9118627392", Speed = 0.36, Volume = 1.5, Reach = 120 }, -- somebody turns to stone
		Crack = { Id = "rbxassetid://9113445305", Speed = 1.1, Volume = 0.5, Reach = 60 }, -- one press
		Shatter = { Id = "rbxassetid://9118627630", Speed = 0.85, Volume = 1.6, Reach = 130 },
		-- the ride
		Wind = { Id = "rbxassetid://9125742262", Speed = 1.1, Volume = 0.8 },
		Straw = { Id = "rbxassetid://9113484814", Speed = 0.5, Volume = 1.2, Reach = 120 },
	},

	--======================================================================
	-- WORDS
	--======================================================================
	Words = {
		Push = "Push the cart of powder down to the fallen tunnel",
		Bridge = "The bridge is up. The winch is in the tunnel",
		Crane = "The lever hangs at the end of the crane",
		Rock = "Cut the rope over the rock",
		Light = "Light the fuse",
		Away = "GET AWAY FROM IT!",
		Tunnel = "Into the tunnel!",
		Board = "Get in the cart!",
		Cut = "Cut the rope!",
		Hold = "Hold on!",
		Rule = "His light turns you to stone. Hide.",
		HowToPush = "Walk against the cart to push it",
		Friend = "%s is stone. Break them free!",
		Heard = "He has heard it.",
		Coming = "He is coming.",
		Looks = "He is looking for you.",
		Duck = "Duck!",
		Free = "The way is free.",
	},
	Page = {
		Title = "To whoever comes down",
		Lines = {
			"The way out is under the fallen stones.",
			"Bring the powder. Push it.",
			"When his light comes, get behind something.",
		},
		Sign = "the last miner",
	},
	Board = "HE SEES WHAT HIS LIGHT SEES",
	-- what is in the chests at the marks Chest1 and Chest2 (configs/Loot)
	Chests = { "pit_chest", "deed_pit_count" },
	Prompts = {
		Winch = { "Turn", "Winch" },
		Lever = { "Pull", "Lever" },
		Rope = { "Cut", "Rope" },
		Fuse = { "Light", "Fuse" },
		Friend = { "Break", "Stone" },
		Press = { "Again and again!", "Break the stone" },
		Board = { "Get in", "Cart" },
		Go = { "Cut", "Rope" },
	},
}

return Pit

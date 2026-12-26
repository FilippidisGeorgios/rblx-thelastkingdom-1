--!strict
--[[
	Config: Movement
	How every player moves (docs/systems/Movement.md): one walk for everybody, running on Shift with stamina, and the dash on Q. The developer's numbers (2026-11-05), modelled on the Roblox game
	"Command An Army":

	  STAMINA  is counted in SECONDS OF RUNNING. A full bar is 6 seconds of Shift held down while moving. A roll costs 1.5
	           of them, so a full bar is exactly four rolls. The bar starts to fill 1 second after the last run or roll,
	           and fills from empty to full in 15 seconds.
	  RUN      Shift, held. When the bar runs dry the run stops, and it needs a NEW press of Shift (a held key does not
	           start again by itself the moment a drop has come back: that would flutter).
	  ROLL     Q: a forward tumble (the head goes under) toward the keys held (W, A, S, D, as the camera sees them;
	           none held = straight ahead). About half a second, and it covers about twice the ground that walking does
	           in the same time.
	  JUMP     Space: a low hop (`Jump.Height`), the same for everybody.
	  THE VIEW  is first person and the mouse is always held (configs/View): the old mouse lock switch is gone.

	Read via: Config.get("Movement")
]]

local Movement = {
	-- Which of the three movement sets everybody walks with (Shared/Anim/PlayerMoveAnims: 1 the soldier, 2 the ranger,
	-- 3 the veteran). For a test in Studio, set the workspace attribute `TLK_MoveStyle` to 1, 2 or 3: everybody changes
	-- at once.
	-- (2026-11-15: the developer chose 2, the RANGER, after seeing the three in docs/media/moves: low and quiet, the knees
	-- a little bent, long soft steps, the run long and low.)
	Style = 2,

	Stamina = {
		Max = 6, -- seconds of running on a full bar
		RefillSeconds = 15, -- from empty to full
		RefillDelay = 1, -- seconds after the last run or roll before it starts to fill
		MovingSpeed = 3, -- studs a second: below this a held Shift is not running (standing still costs nothing)
	},

	Run = {
		Key = "LeftShift",
		SpeedMult = 1.5, -- of the walking speed (16 -> 24)
	},

	Roll = {
		Key = "Q",
		Cost = 1.5, -- seconds of the bar
		Seconds = 0.58, -- how long the tumble lasts; control comes back at the end
		Distance = 20, -- studs covered: 2.15 times what walking covers in the same time (9.3), more than running (13.9)
		Gap = 0.12, -- seconds after a roll ends before the next one may start
		Ease = 0.55, -- how the speed falls off: 0 = even, 1 = all at the start (a push that dies away)
	},

	-- How high a jump goes, in studs. (2026-12-27, the developer: "40% lower". It was Roblox's own: 7.2 in the lobby, and
	-- 6.37 in the castle, whose place counts a jump by its push. Both are 0.6 of what they were.)
	Jump = {
		Height = { Hub = 4.32, World = 3.82 },
	},

	-- The stamina bar: right under the health bar (configs/Hud.HealthBar), as wide, thinner, blue.
	Bar = {
		Height = 7,
		Gap = 3,
		Color = Color3.fromRGB(70, 140, 226),
		ColorLow = Color3.fromRGB(50, 92, 170), -- below one roll's worth: a roll is not possible
	},
}

return table.freeze(Movement)

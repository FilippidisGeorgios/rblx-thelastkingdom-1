--!strict
--[[
	FixtureMotion
	How the things of a room move when a hand is laid on them: the lid of a chest, a lever on a wall, a bell and the rope of
	another one, the smith's bellows, a key in a lock, a beam that has been cut through. Numbers only: seconds in, an angle or a place out, so
	it can be tested without a place (Tests/FixtureMotion.spec) and every player's own machine draws it at its own frame rate
	(Client/Controllers/FixtureController). The server says what was touched and when (Server/World/Trial/Fixture).

	Each has weight in it: a lid sticks before it gives, falls the last of the way and knocks; a lever is stiff, then goes;
	a clapper is late; a bellows is pushed down fast and fills slowly; a beam drops one end first and rocks; a door stirs,
	swings and knocks on its wall; a gate goes up heave by heave and sits back on its pawl after each.

	Location: ReplicatedStorage.Shared.Anim.FixtureMotion
]]

local FixtureMotion = {}

local sin, cos, pi, clamp, exp = math.sin, math.cos, math.pi, math.clamp, math.exp

local function smooth(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

--==========================================================================
-- The lid of a chest: degrees open
--==========================================================================
local STICK = 0.24 -- it gives a little, and stops: old damp wood
FixtureMotion.LID = 1.75

function FixtureMotion.lid(t: number, full: number): number
	if t <= 0 then
		return 0
	elseif t < STICK then
		return 5 * smooth(t / STICK)
	end
	local lift, fall = 0.62, 0.30
	local s = t - STICK - 0.07
	if s < 0 then
		return 5
	elseif s < lift then
		-- pushed up to where it stands on its hinge
		return 5 + (full * 0.80 - 5) * (0.5 - cos(pi * s / lift) / 2)
	elseif s < lift + fall then
		-- and goes over by its own weight
		local k = (s - lift) / fall
		return full * (0.80 + 0.20 * k * k)
	end
	local after = s - lift - fall
	return full - 5.5 * exp(-after / 0.10) * math.abs(sin(after * pi / 0.17))
end
FixtureMotion.LID_KNOCK = STICK + 0.07 + 0.62 + 0.30

-- The same lid put down again: lifted off its hinge's rest, let go of the last of the way, a knock. Degrees still open.
FixtureMotion.LID_SHUT = 1.25
FixtureMotion.LID_SHUT_KNOCK = 0.80

function FixtureMotion.lidShut(t: number, full: number): number
	if t <= 0 then
		return full
	end
	local lift, fall = 0.42, FixtureMotion.LID_SHUT_KNOCK - 0.42
	if t < lift then
		return full * (1 - 0.30 * smooth(t / lift))
	elseif t < lift + fall then
		local k = (t - lift) / fall
		return full * 0.70 * (1 - (0.35 * k + 0.65 * k * k))
	end
	local s = t - lift - fall
	return 4.5 * exp(-s / 0.09) * math.abs(sin(s * pi / 0.15))
end

--==========================================================================
-- A lever: degrees from upright, thrown from one side to the other
--==========================================================================
FixtureMotion.LEVER = 1.3
FixtureMotion.LEVER_STOP = 0.50

function FixtureMotion.lever(t: number, from: number, to: number): number
	if t <= 0 then
		return from
	end
	local stiff = 0.17
	if t < stiff then
		return from + (to - from) * 0.05 * smooth(t / stiff)
	end
	local go = FixtureMotion.LEVER_STOP - stiff
	if t < stiff + go then
		local k = (t - stiff) / go
		return from + (to - from) * (0.05 + 0.95 * k ^ 1.9)
	end
	local s = t - stiff - go
	return to + (from - to) * 0.075 * exp(-s / 0.12) * math.abs(sin(s * pi / 0.19))
end

--==========================================================================
-- The leaf of a heavy door: degrees open (`full` may be below zero: it turns the other way)
--==========================================================================
local STIRS, SWINGS = 0.42, 1.95
FixtureMotion.DOOR = 3.1
FixtureMotion.DOOR_KNOCK = STIRS + SWINGS

function FixtureMotion.door(t: number, full: number): number
	if t <= 0 then
		return 0
	elseif t < STIRS then
		-- the first push only makes it stir in its frame
		return full * 0.016 * sin(pi * t / STIRS)
	end
	local k = (t - STIRS) / SWINGS
	if k < 1 then
		return full * k * k * (2.2 - 1.2 * k)
	end
	local s = t - STIRS - SWINGS
	return full * (1 - 0.035 * exp(-s / 0.15) * math.abs(sin(s * pi / 0.27)))
end

-- And pulled to behind somebody: degrees still open.
FixtureMotion.DOOR_SHUT = 1.7
FixtureMotion.DOOR_SHUT_KNOCK = 1.25

function FixtureMotion.doorShut(t: number, full: number): number
	if t <= 0 then
		return full
	end
	local k = t / FixtureMotion.DOOR_SHUT_KNOCK
	if k < 1 then
		return full * (1 - k * k * (2.2 - 1.2 * k))
	end
	local s = t - FixtureMotion.DOOR_SHUT_KNOCK
	return full * 0.022 * exp(-s / 0.10) * math.abs(sin(s * pi / 0.16))
end

--==========================================================================
-- A key: studs still out of its hole, and degrees turned
--==========================================================================
FixtureMotion.KEY = 1.45
FixtureMotion.KEY_BITES = 0.80 -- it meets the wards of the lock
FixtureMotion.KEY_HOME = 1.12

function FixtureMotion.key(t: number, full: number): (number, number)
	if t <= 0 then
		return 0.62, 0
	elseif t < 0.42 then
		-- pushed in, the last of the way slowly
		local k = 1 - t / 0.42
		return 0.62 * k * k, 0
	elseif t < 0.56 then
		return 0, 0
	elseif t < FixtureMotion.KEY_BITES then
		return 0, full * 0.24 * smooth((t - 0.56) / (FixtureMotion.KEY_BITES - 0.56 - 0.08))
	elseif t < FixtureMotion.KEY_HOME then
		local k = (t - FixtureMotion.KEY_BITES) / (FixtureMotion.KEY_HOME - FixtureMotion.KEY_BITES)
		return 0, full * (0.24 + 0.76 * k ^ 1.7)
	end
	local s = t - FixtureMotion.KEY_HOME
	return 0, full * (1 - 0.03 * exp(-s / 0.06) * math.abs(sin(s * pi / 0.11)))
end

--==========================================================================
-- A gate drawn up on chains: 0 (down) to 1 (up)
--==========================================================================
local HEAVES, HEAVE = 9, 0.37
FixtureMotion.GATE = HEAVES * HEAVE

function FixtureMotion.gate(t: number): number
	if t <= 0 then
		return 0
	end
	local i = math.floor(t / HEAVE)
	if i >= HEAVES then
		return 1
	end
	local k = t / HEAVE - i
	-- up past the tooth, and back down on to it
	local up = if k < 0.7 then 1.09 * smooth(k / 0.7) else 1.09 - 0.09 * smooth((k - 0.7) / 0.18)
	return (i + up) / HEAVES
end

--==========================================================================
-- A bell that hangs from a pin: its own swing, and its clapper's against it (degrees)
--==========================================================================
FixtureMotion.BELL = 9
local PERIOD, WIDE = 1.5, 27
local TOUCH = 17 -- where the clapper meets the bronze

local function swing(t: number): number
	if t <= 0 or t >= FixtureMotion.BELL then
		return 0
	end
	return WIDE * smooth(t / 0.5) * exp(-t / 3.0) * sin(2 * pi * t / PERIOD) * (1 - smooth((t - 7) / 2))
end

function FixtureMotion.bell(t: number): (number, number)
	local own = swing(t)
	-- it hangs from the same pin: it goes on the way it was going when the bell turns back
	local loose = swing(t - 0.24) * 1.5
	return own, clamp(loose - own, -TOUCH, TOUCH)
end

-- the moments it strikes in its first swings, for the sound
FixtureMotion.STROKES = { 0.52, 1.27, 2.02, 2.77, 3.52 }

--==========================================================================
-- The rope of a bell, pulled: studs down, and degrees it sways after
--==========================================================================
FixtureMotion.ROPE = 4

function FixtureMotion.rope(t: number): (number, number)
	if t <= 0 or t >= FixtureMotion.ROPE then
		return 0, 0
	end
	local down
	if t < 0.24 then
		down = 0.75 * smooth(t / 0.24)
	elseif t < 0.62 then
		down = 0.75 - 0.93 * smooth((t - 0.24) / 0.38)
	else
		down = -0.18 * exp(-(t - 0.62) / 0.28) * cos((t - 0.62) * 2 * pi / 0.6)
	end
	return down, 3.4 * smooth((t - 0.2) / 0.5) * exp(-t / 1.4) * sin(2 * pi * t / 1.9) * (1 - smooth((t - 3) / 1))
end

--==========================================================================
-- The smith's bellows: how far its upper board is pressed down, 0 to 1
--==========================================================================
FixtureMotion.BELLOWS = 1.25
FixtureMotion.BELLOWS_TURN = 12.5 -- degrees at 1

function FixtureMotion.bellows(t: number): number
	if t <= 0 or t >= FixtureMotion.BELLOWS then
		return 0
	elseif t < 0.27 then
		local k = 1 - t / 0.27
		return 1 - k * k
	elseif t < 0.36 then
		return 1
	end
	local k = (t - 0.36) / (FixtureMotion.BELLOWS - 0.36)
	return 1 - smooth(k) + 0.03 * sin(k * pi * 3) * (1 - k)
end

--==========================================================================
-- Something that falls from where it was wedged to where it will lie
--==========================================================================
local PULL = 74 -- studs a second each second

function FixtureMotion.fallTime(from: CFrame, to: CFrame): number
	return math.max(0.16, math.sqrt(2 * math.max(from.Y - to.Y, 0) / PULL))
end

function FixtureMotion.fallEnds(from: CFrame, to: CFrame): number
	return FixtureMotion.fallTime(from, to) + 0.62
end

function FixtureMotion.fall(from: CFrame, to: CFrame, t: number): CFrame
	local long = FixtureMotion.fallTime(from, to)
	if t <= 0 then
		return from
	elseif t >= long + 0.62 then
		return to
	end
	if t < long then
		local k = t / long
		local at = from.Position:Lerp(to.Position, k)
		-- one end lets go first: most of its turn is done on the way down
		return CFrame.new(at.X, from.Y + (to.Y - from.Y) * k * k, at.Z) * from.Rotation:Lerp(to.Rotation, 0.9 * k ^ 1.4)
	end
	-- it rocks on the ground and lies still
	local s = t - long
	local left = exp(-s / 0.13)
	local up = 0.42 * left * math.abs(sin(s * pi / 0.21))
	local turned = (from.Rotation:Lerp(to.Rotation, 0.9 + 0.1 * smooth(s / 0.24)))
	return CFrame.new(to.X, to.Y + up, to.Z) * turned
end

return FixtureMotion

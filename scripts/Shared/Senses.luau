--!strict
--[[
	Senses
	How a wound and a fear are FELT, as numbers (2026-12-30): how far the edges of the picture redden after a blow, and on
	which side; what one beat of a heart looks like; how fast it goes when a hunter is near. Pure arithmetic: no frame, no
	sound and no part is made here, so all of it can be tested. Who uses it: Client/Controllers/HitFeelController (wounds),
	Client/Controllers/DreadController (the heart), Client/UI/ScreenEdges draws what they say.

	THERE IS NO BLOOD IN THIS GAME (the developer's rule, 2026-12-30). A wound is a soft colour at the edge of the picture
	and nothing else: no drop, no stain, no streak, no vein.

	Location: ReplicatedStorage.Shared.Senses
]]

local Senses = {}

-- configs/HitFeel.Hurt.Edge
export type Rules = {
	All: number, -- how much of the colour a heavy blow puts all round the picture
	Side: number, -- and how much more on the side it came from
	Most: number, -- never more than this, however many blows
	Rise: number, -- seconds until it is there
	Seconds: { number }, -- how long it lasts: after a light blow, after a heavy one
	Heavy: number, -- the share of a full life that a heavy blow takes
	Least: number, -- how strong the lightest blow is beside a heavy one (0..1)
}

export type Wound = {
	at: number,
	strength: number, -- 0..1
	seconds: number,
	top: number,
	right: number,
	bottom: number,
	left: number,
}

--[[
	Which edges look toward `way`, a direction in the space of the eyes (+X right, -Z ahead; up and down do not count): the
	share of the top, right, bottom and left edge, 0..1. Ahead is the top edge, behind is the bottom one. Half way between two
	sides both of them have most of it. No direction: none of them.
]]
function Senses.sides(way: Vector3?): (number, number, number, number)
	if not way then
		return 0, 0, 0, 0
	end
	local x, z = way.X, way.Z
	local far = math.sqrt(x * x + z * z)
	if far < 1e-3 or far ~= far then
		return 0, 0, 0, 0
	end
	x /= far
	z /= far
	return math.max(0, -z), math.max(0, x), math.max(0, z), math.max(0, -x)
end

-- How much is left of something felt `age` seconds ago that came in `rise` seconds and is gone after `seconds`: 0..1, quick
-- to come, slow to go, and without a corner anywhere.
function Senses.fade(age: number, rise: number, seconds: number): number
	if age < 0 or age >= seconds then
		return 0
	end
	if age < rise then
		local s = age / rise
		return s * s * (3 - 2 * s)
	end
	local left = 1 - (age - rise) / math.max(1e-3, seconds - rise)
	return left * left * (3 - 2 * left)
end

-- A blow that took `share` of a full life (0..1), from the side `way` (in the space of the eyes; nil: nobody knows).
function Senses.wound(now: number, share: number, way: Vector3?, rules: Rules): Wound
	local heavy = math.clamp(share / math.max(1e-3, rules.Heavy), 0, 1)
	local top, right, bottom, left = Senses.sides(way)
	return {
		at = now,
		strength = rules.Least + (1 - rules.Least) * heavy,
		seconds = rules.Seconds[1] + (rules.Seconds[2] - rules.Seconds[1]) * heavy,
		top = top,
		right = right,
		bottom = bottom,
		left = left,
	}
end

--[[
	What the four edges show at `now` for all of `wounds`: top, right, bottom, left, each 0..rules.Most. Two blows are more than
	one but never twice as much (each covers a share of what the last one left clear). Wounds that are over are taken out of
	the list, so the list is empty when there is nothing to draw.
]]
function Senses.edges(wounds: { Wound }, now: number, rules: Rules): (number, number, number, number)
	local top, right, bottom, left = 0, 0, 0, 0
	for i = #wounds, 1, -1 do
		local w = wounds[i]
		local age = now - w.at
		if age >= w.seconds then
			table.remove(wounds, i)
			continue
		end
		local much = w.strength * Senses.fade(age, rules.Rise, w.seconds)
		local function over(have: number, side: number): number
			local more = math.clamp(much * (rules.All + rules.Side * side), 0, 1)
			return have + more - have * more
		end
		top, right, bottom, left = over(top, w.top), over(right, w.right), over(bottom, w.bottom), over(left, w.left)
	end
	local most = rules.Most
	return math.min(top, most), math.min(right, most), math.min(bottom, most), math.min(left, most)
end

-- How near the end somebody is: 0 with more than `from` of their life left (a share, 0..1), 1 with none. 0 for the dead: there
-- is nobody to feel it.
function Senses.low(share: number, from: number): number
	if share <= 0 or share >= from or from <= 0 then
		return 0
	end
	return 1 - share / from
end

--==========================================================================
-- The heart
--==========================================================================
-- One blow of it: up in `rise` seconds, gone after `fall` more.
local function thump(t: number, rise: number, fall: number): number
	if t <= 0 or t >= rise + fall then
		return 0
	end
	if t < rise then
		local s = t / rise
		return s * s * (3 - 2 * s)
	end
	local left = 1 - (t - rise) / fall
	return left * left
end

-- The two blows of a beat ("lub", "dub"): when the second comes and how strong it is beside the first. They are where the
-- blows are in assets/Audio/Heart (0.006 s and 0.256 s), so the picture and the sound are one thing.
Senses.SECOND_AFTER = 0.25
Senses.SECOND_STRENGTH = 0.55

-- What one beat looks like, `t` seconds after it began: 0..1.
function Senses.beat(t: number): number
	return math.max(thump(t, 0.05, 0.24), Senses.SECOND_STRENGTH * thump(t - Senses.SECOND_AFTER, 0.05, 0.26))
end

-- Its FIRST blow alone, and a softer end: for what must not change more often than the heart itself does, the light and the
-- dark at the edges (two blows of a heart that races would be five changes in a second).
function Senses.first(t: number): number
	return thump(t, 0.05, 0.36)
end

-- Beats a minute of a heart whose hunter is `near` (0 far .. 1 at your feet): `rest` to `most`, and quicker the nearer he is.
function Senses.rate(near: number, rest: number, most: number): number
	local n = math.clamp(near, 0, 1)
	return rest + (most - rest) * n * (0.45 + 0.55 * n)
end

-- How near a hunter is, 0..1, `far` studs away: 0 from `from` studs on, 1 at `to` and nearer.
function Senses.nearness(far: number, from: number, to: number): number
	if from <= to then
		return if far <= to then 1 else 0
	end
	return math.clamp(1 - (far - to) / (from - to), 0, 1)
end

return Senses

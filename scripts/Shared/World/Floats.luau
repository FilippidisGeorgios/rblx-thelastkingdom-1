--!strict
--[[
	Floats
	How high the things lie that float on the lake of the Drowned Yards, for both sides (docs/systems/DrownedYards.md). The
	server says of each float only what changes seldom: whether somebody stands on it, how worn it was then and when that was,
	when it went under, when it was struck, since when it is lost (attributes of its Model: `On`, `Worn`, `WornAt`, `Under`, `Struck`,
	`Lost`; server time).
	Where its top lies at this moment follows from that by the same line everywhere, so what a player jumps on is where the
	server believes it to be.

	    Floats.read(model)                       its state, from the attributes
	    Floats.worn(F, state, now, bears)        how worn it is (seconds)
	    Floats.top(F, level, rest, state, now, bears)   how high its top lies
	    Floats.on(home, size, at, margin)        is this point (its x and z) over its deck
	    Floats.lost(state, now)                  it has gone down for good (it lies on the bed of the lake, or is on its way there)

	Pure, but for `read`.

	Location: ReplicatedStorage.Shared.World.Floats
]]

local Floats = {}

export type State = { on: boolean, worn: number, wornAt: number, under: number?, struck: number?, lost: number? }

local function number(value: any): number?
	return if typeof(value) == "number" then value else nil
end

function Floats.read(model: Instance): State
	return {
		on = model:GetAttribute("On") == true,
		worn = number(model:GetAttribute("Worn")) or 0,
		wornAt = number(model:GetAttribute("WornAt")) or 0,
		under = number(model:GetAttribute("Under")),
		struck = number(model:GetAttribute("Struck")),
		lost = number(model:GetAttribute("Lost")),
	}
end

-- `F`: configs/Yards.Float. `bears`: how many seconds it bears on this run.
function Floats.worn(F: any, s: State, now: number, bears: number): number
	local since = math.max(0, now - s.wornAt)
	return math.clamp(s.worn + (if s.on then since else -since * bears / F.Rest), 0, bears)
end

-- 0..1: how far it has gone under (it goes in half a second, and comes back up in the last three quarters of a second)
function Floats.dip(F: any, s: State, now: number): number
	local under = s.under
	if not under then
		return 0
	end
	local t = now - under
	if t <= 0 or t >= F.Gone then
		return 0
	end
	local down = math.clamp(t / 0.5, 0, 1)
	local up = math.clamp((F.Gone - t) / 0.75, 0, 1)
	local share = math.min(down, up)
	return share * share * (3 - 2 * share)
end

-- how far it is thrown up by the blow from below
function Floats.thrown(F: any, s: State, now: number): number
	local struck = s.struck
	if not struck then
		return 0
	end
	local t = (now - struck) / F.UpFor
	if t <= 0 or t >= 1 then
		return 0
	end
	return F.Up * math.sin(t * math.pi)
end

-- Is there water enough under it? (Otherwise it lies on the ground, as firm as that.)
function Floats.afloat(F: any, level: number, rest: number): boolean
	return level + F.Over > rest + 0.06
end

function Floats.lost(s: State, now: number): boolean
	return s.lost ~= nil and now >= (s.lost :: number)
end

function Floats.top(F: any, level: number, rest: number, s: State, now: number, bears: number): number
	if not Floats.afloat(F, level, rest) then
		return rest
	end
	if Floats.lost(s, now) then
		-- slowly at first, and then as heavy as wet oak
		local t = now - (s.lost :: number)
		return math.max(rest, level + F.Over - F.Down * t * t / (t + 0.7))
	end
	local worn = Floats.worn(F, s, now, bears)
	local gives = if worn > 0 then (if s.on then F.Sink else 0) + F.Slow * worn / bears else 0
	return math.max(rest - 0.5, level + F.Over - gives - F.Under * Floats.dip(F, s, now) + Floats.thrown(F, s, now))
end

-- `home`: where it lies (x, z and the way it is turned), `size`: its deck.
function Floats.on(home: CFrame, size: Vector3, at: Vector3, margin: number): boolean
	local p = home:PointToObjectSpace(Vector3.new(at.X, home.Position.Y, at.Z))
	return math.abs(p.X) <= size.X / 2 + margin and math.abs(p.Z) <= size.Z / 2 + margin
end

return Floats

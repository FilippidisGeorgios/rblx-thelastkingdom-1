--!strict
--[[
	TorchFlame
	The torch of the Pest House as a clock (docs/systems/PestHouse.md): how long a new flame burns, how much is left of it a moment later,
	how wide it shines, how large it is, when it dips. Plain reckoning: Server/World/TorchService burns it down by these rules and every
	screen draws it by them (Controllers/FlameController), so that what one sees is what is left.

	The numbers are configs/PestHouse.Torch.

	Location: ReplicatedStorage.Shared.World.TorchFlame (pure; scripts/Tests/Torch.spec).
]]

export type Rules = {
	Full: number,
	Hard: number,
	Rate: number,
	RunRate: number,
	Fast: number,
	Range: number,
	Least: number,
	Wide: number,
	Gutter: number,
	Ring: number,
	Low: number,
	Friend: number,
}

local TorchFlame = {}

-- How long a new flame burns. `danger`: how hard the run is, 0 to 1 (Shared/Scaling.getRunDanger of its 100 points).
function TorchFlame.full(rules: Rules, danger: number): number
	return rules.Full + (rules.Hard - rules.Full) * math.clamp(danger, 0, 1)
end

-- What is left of `left` seconds after `dt` more, for a bearer who goes `speed` studs a second: the wind of a run eats it.
function TorchFlame.burn(left: number, dt: number, speed: number, rules: Rules): number
	return math.max(0, left - dt * (if speed > rules.Fast then rules.RunRate else rules.Rate))
end

-- How far its light reaches. It is whole while more than `Wide` of the flame is left, and from there it draws in evenly.
function TorchFlame.range(left: number, full: number, rules: Rules): number
	if left <= 0 or full <= 0 then
		return 0
	end
	local share = left / full
	if share >= rules.Wide then
		return rules.Range
	end
	return rules.Least + (rules.Range - rules.Least) * share / rules.Wide
end

-- How large the flame itself is, 1 for a new one: it is seen to go down long before the light draws in.
function TorchFlame.size(left: number, full: number): number
	if left <= 0 or full <= 0 then
		return 0
	end
	local share = math.clamp(left / full, 0, 1)
	return 0.42 + 0.58 * share ^ 0.8
end

local BEATS = 1.4 -- dips in a second
local HURRY = 0.25 -- by how much of itself the beat may hurry or linger
local LOW = 0.18 -- where in a beat the flame is lowest

--[[
	The dips of its last seconds: 1 is a quiet flame, 0 none at all. They come more than once and less than twice in a second (never
	quicker, docs/systems/Fear.md), and each is deeper than the one before. How deep, the flame that is `left` says; when, the seconds
	until it is out (`ends`, else: as for one who walks). A run burns three seconds of flame in one, and must not dip three times as often.
]]
function TorchFlame.gutter(left: number, rules: Rules, ends: number?): number
	if left <= 0 then
		return 0
	elseif left >= rules.Gutter then
		return 1
	end
	local gone = 1 - left / rules.Gutter -- 0 to 1 over the last seconds
	-- (counted from the end: the last dip is the one that ends it, out of that one the flame does not come up again)
	local to = (ends or left) * BEATS
	local dip = if to >= 0 and to < LOW then 1 else math.max(0, 1 - math.abs(to % 1 - LOW) / LOW)
	return 1 - dip * (0.3 + 0.45 * gone)
end

--[[
	The seconds until it is out, as the dips count them (`was`: a moment ago, nil when they begin). Whoever begins to run has at once only
	a third of them; the beat does not leap there: it goes on, and hurries or lingers a little until the last dip falls on the end again.
]]
function TorchFlame.ends(was: number?, left: number, rate: number, dt: number): number
	local real = left / rate
	if not was then
		return real
	end
	local now = was - dt
	local beside = ((real - now) * BEATS + 0.5) % 1 - 0.5 -- (in beats, the nearer way round)
	beside -= math.clamp(beside, -dt * HURRY * BEATS, dt * HURRY * BEATS)
	return real - beside / BEATS
end

-- Whether its bearer may take fire anew: it is out, or low enough.
function TorchFlame.mayTake(lit: boolean, left: number, full: number, rules: Rules): boolean
	return not lit or left <= full * rules.Low
end

--[[
	WHO IS OFFERED WHAT. Sixty flames of the house can be used, but by one at a time and for one thing: a candle gives fire only to somebody
	who needs it, a dead one takes it only from somebody who has it. What a prompt asks for is written on it (`Needs`); a screen shows only
	what applies to its own player (Controllers/FlameController), and the server asks the same question again when E was held.
	  torch   he carries none               fire    he carries one, and it is out or low
	  flame   his is burning                any     he carries none, or one that is out or low
]]
function TorchFlame.offers(needs: string, has: boolean, lit: boolean, left: number, full: number, rules: Rules): boolean
	if needs == "torch" then
		return not has
	elseif needs == "flame" then
		return has and lit
	elseif needs == "fire" then
		return has and TorchFlame.mayTake(lit, left, full, rules)
	elseif needs == "any" then
		return not has or TorchFlame.mayTake(lit, left, full, rules)
	end
	return true
end

--[[
	A friend's torch gives what it has itself and no more: two who stay together burn down together, and have to go to a candle like one
	alone. It is offered to whoever has no flame, or one that is `Friend` seconds shorter than `his`.
]]
function TorchFlame.fromFriend(has: boolean, lit: boolean, left: number, hisLit: boolean, his: number, rules: Rules): boolean
	return has and hisLit and (not lit or his - left >= rules.Friend)
end

return TorchFlame

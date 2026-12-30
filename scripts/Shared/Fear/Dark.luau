--!strict
--[[
	Fear.Dark (2026-12-30)
	The light that fails: every flame near this player's eyes sinks, or is gone for a breath, on their own screen only. The lantern
	in their hand, the lanterns of the friends beside them, the candles round them, and the small burning balls of all of these
	(they shine by themselves and would hang in the black like stars).

	TWO RULES THAT HOLD FOR EVERY FRIGHT, whoever asks:
	  * never more than `PerSecond` hard changes of light in any one second (a flicker can hurt people);
	  * never quite dark for longer than `Longest` seconds: nobody is made to walk blind.
	What would break the first is refused (the answer is false, and nothing happens); what would break the second is made shorter.
	For somebody who has asked for less motion (`Dark.calm`) there are no hard changes at all: the light sinks and comes back.

	    Dark.dim(0.6, 1.5, 0.8, 0.5)   -- to six tenths within 0.5 s, for 1.5 s, and back within 0.8
	    Dark.out(0.9, 0.1)             -- black at once, for 0.9 s
	    Dark.one(light, 0, 1.6, 0.4)   -- one candle alone goes out
	    Dark.lift(0.3)                 -- whatever is dark comes back: the fright was broken off

	The own lantern asks `Dark.share()` at every picture (Client/Controllers/DreadController writes its light). Everything else is
	written here, by `Dark.step`, and is put back as it was.

	Location: ReplicatedStorage.Shared.Fear.Dark (client only; stepped by Client/Controllers/FrightController)
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Dark = {}

export type Rules = {
	PerSecond: number, -- hard changes of the light in any one second
	Longest: number, -- seconds of real darkness
	Candles: number, -- studs: flames so near go with the lantern (and a great fire from as far as it really shines)
}

type Dim = {
	share: number, -- what is left of the light
	from: number, -- when it begins to sink
	down: number, -- when it has sunk
	up: number, -- when it begins to come back
	till: number, -- when it is all there again
}
type One = { light: Light, base: number, flames: { BasePart }, was: number, dim: Dim, enabled: boolean }

local HARD = 0.3 -- so much of the light within QUICK seconds is a hard change
local QUICK = 0.25
local STEEP = 1.5 -- (a flame that comes back is quickest in the middle of its coming)
local BLACK = 0.12 -- under this it is dark
local SLOW = 0.21 -- (a flame that comes back is still under BLACK for so much of its coming)
local OTHERS = 0.3 -- under this the lanterns of the others and the candles are out too (they know only on and off)
local REACH = 0.8 -- so much of its own range a light must be away to be left burning (a watch-fire lights the black from 27 studs)

local rules: Rules = { PerSecond = 2, Longest = 1.2, Candles = 14 }
local clock: () -> number = os.clock
local dims: { Dim } = {}
local ones: { [Light]: One } = {}
local hard: { number } = {} -- when the light changed, or will change, hard
local shareNow = 1

-- what the eye has really been shown: the light of the last quarter of a second, and the quick changes of the last whole one
type Shown = { t: number, s: number }
local shown = { path = {} :: { Shown }, way = 0, still = 0, told = false, quick = {} :: { number } }
local STILL = 0.1 -- seconds without a change: what comes then is another change

local out: { Light } = {} -- the flames of others that are out just now, with what they were
local wasOn: { [Light]: boolean } = {}
local hidden: { [BasePart]: number } = {} -- a burning ball and how far one saw through it

Dark.calm = false

function Dark.start(with: Rules, time: (() -> number)?)
	rules = with
	clock = time or os.clock
end

--==========================================================================
-- ONE CHANGE
--==========================================================================
local function at(d: Dim, now: number): number
	if now <= d.from or now >= d.till then
		return 1
	elseif now < d.down then
		return 1 - (1 - d.share) * (now - d.from) / (d.down - d.from)
	elseif now <= d.up then
		return d.share
	end
	-- (a flame comes back slowly at first, then all at once)
	local k = (now - d.up) / math.max(d.till - d.up, 1e-6)
	return d.share + (1 - d.share) * k * k * (3 - 2 * k)
end

-- Is it a hard one: `change` of the light within `seconds`? (`steep`: how much quicker than evenly.)
local function isHard(change: number, seconds: number, steep: number): boolean
	return change >= HARD and (seconds <= 0 or change * steep * QUICK / seconds >= HARD)
end

-- May the light change hard at these moments too? Then they are written down.
local function allowed(more: { number }, now: number): boolean
	if #more == 0 then
		return true
	end
	local all: { number } = {}
	for _, h in hard do
		if h > now - 1.001 then
			table.insert(all, h)
		end
	end
	for _, h in more do
		table.insert(all, h)
	end
	table.sort(all)
	for i = 1, #all - rules.PerSecond do
		if all[i + rules.PerSecond] - all[i] < 1 then
			return false
		end
	end
	hard = all
	return true
end

local function plan(share: number, seconds: number, back: number, fall: number, now: number): Dim?
	if Dark.calm then
		share, back, fall = math.max(share, 0.25), math.max(back, 1), math.max(fall, 0.65)
	end
	if share < BLACK then
		-- (the end of the sinking and the beginning of the coming back are dark too)
		seconds = math.max(0, math.min(seconds, rules.Longest - fall * BLACK - back * SLOW))
	end
	local down = now + fall
	local up = down + seconds
	local more: { number } = {}
	if isHard(1 - share, fall, 1) then
		table.insert(more, now)
	end
	if isHard(1 - share, back, STEEP) then
		table.insert(more, up)
	end
	if not allowed(more, now) then
		return nil
	end
	return { share = share, from = now, down = down, up = up, till = up + back }
end

--[[
	All the light near the eyes sinks to `share` of itself within `fall` seconds (0: at once), stays there for `seconds` and comes
	back within `back`. False: the light has changed too often already, and nothing happens.
]]
function Dark.dim(share: number, seconds: number, back: number, fall: number?): boolean
	local d = plan(math.clamp(share, 0, 1), math.max(seconds, 0), math.max(back, 0), math.max(fall or 0, 0), clock())
	if d then
		table.insert(dims, d)
	end
	return d ~= nil
end

-- Black, at once.
function Dark.out(seconds: number, back: number): boolean
	return Dark.dim(0, seconds, back, 0)
end

-- What shines by itself with this light: its flame, and the wax of the same candle that glows with it.
local function flamesOf(light: Instance): { BasePart }
	local list: { BasePart } = {}
	local p = light.Parent
	local candle = if p then p.Parent else nil
	if p and p:IsA("BasePart") then
		local parts: { Instance } = if candle and candle:IsA("Model") then candle:GetChildren() else { p }
		for _, q in parts do
			if q:IsA("BasePart") and q.Material == Enum.Material.Neon and (q.Position - p.Position).Magnitude < 2 then
				table.insert(list, q)
			end
		end
	end
	return list
end

local function hide(p: BasePart, on: boolean)
	if on then
		-- (what a fright has made unseen itself is its own to bring back)
		if not hidden[p] and p.Transparency < 1 then
			hidden[p] = p.Transparency
			p.Transparency = 1
		end
	elseif hidden[p] then
		p.Transparency = hidden[p]
		hidden[p] = nil
	end
end

-- One flame alone (a candle): the same, and the same rules (what is one candle's is not counted among the hard changes of all).
function Dark.one(light: Light, share: number, seconds: number, back: number, fall: number?)
	local now = clock()
	local have = ones[light]
	local base = if have then have.base else light.Brightness
	local down = now + math.max(fall or 0, 0)
	ones[light] = {
		light = light,
		base = base,
		flames = if have then have.flames else flamesOf(light),
		was = base,
		enabled = if have then have.enabled else light.Enabled,
		dim = { share = math.clamp(share, 0, 1), from = now, down = down, up = down + seconds, till = down + seconds + math.max(back, 0) },
	}
end

-- Whatever is dark comes back within `seconds` (or slower, when the light has just changed hard twice).
function Dark.lift(seconds: number)
	local now = clock()
	for i = #hard, 1, -1 do
		if hard[i] > now then
			table.remove(hard, i) -- (what was still to come does not come)
		end
	end
	local least = 1
	for _, d in dims do
		least = math.min(least, at(d, now))
	end
	local change = 1 - least
	if isHard(change + 0.02, seconds, STEEP) then
		if allowed({ now }, now) then
			seconds = math.max(seconds, 0.05)
		else
			seconds = change * STEEP * QUICK / HARD * 1.05
		end
	end
	for _, d in dims do
		if d.till > now + seconds then
			-- (from where it is now: what had not begun to sink never does)
			local is = at(d, now)
			d.share, d.from, d.down, d.up, d.till = is, now - 1, now - 1, now, now + math.max(seconds, 0.01)
		end
	end
	for _, one in ones do
		if one.dim.till > now + seconds then
			local is = at(one.dim, now)
			one.dim = { share = is, from = now - 1, down = now - 1, up = now, till = now + math.max(seconds, 0.01) }
		end
	end
end

-- What is left of the light near the eyes, 0..1.
function Dark.share(): number
	return shareNow
end

--==========================================================================
-- THE FLAMES OF OTHERS
--==========================================================================
local function lanternsOfOthers(): { { light: Light, parts: { BasePart } } }
	local list: { { light: Light, parts: { BasePart } } } = {}
	for _, other in Players:GetPlayers() do
		local body = if other ~= Players.LocalPlayer then other.Character else nil
		local held = body and body:FindFirstChild("HeldLantern")
		local light = held and held:FindFirstChild("LanternLight", true)
		if held and light and light:IsA("Light") then
			local parts: { BasePart } = {}
			for _, name in { "Flame", "FlameTip" } do
				local p = held:FindFirstChild(name)
				if p and p:IsA("BasePart") then
					table.insert(parts, p)
				end
			end
			table.insert(list, { light = light, parts = parts })
		end
	end
	return list
end

local balls: { BasePart } = {}

local function putOut(eye: Vector3)
	if #out > 0 then
		return
	end
	local function off(light: Light)
		wasOn[light] = light.Enabled
		light.Enabled = false
		table.insert(out, light)
	end
	for _, l in lanternsOfOthers() do
		off(l.light)
		for _, p in l.parts do
			hide(p, true)
			table.insert(balls, p)
		end
	end
	for _, light in CollectionService:GetTagged("TLK_Lod") do
		local p = light.Parent
		if light:IsA("PointLight") and p and p:IsA("BasePart") and (p.Position - eye).Magnitude <= math.max(rules.Candles, light.Range * REACH) and light:GetAttribute("LodWant") == nil then
			light:SetAttribute("LodWant", false) -- (DetailLodController would light it again)
			off(light)
			for _, flame in flamesOf(light) do
				hide(flame, true)
				table.insert(balls, flame)
			end
		end
	end
end

local function lightAgain()
	for _, light in out do
		if light.Parent then
			if light:GetAttribute("LodWant") == false then
				light:SetAttribute("LodWant", nil)
			end
			light.Enabled = wasOn[light] ~= false
		end
	end
	table.clear(out)
	table.clear(wasOn)
	for _, p in balls do
		hide(p, false)
	end
	table.clear(balls)
end

--[[
	The first rule, held once more where it matters: at what is shown. What many ask for together, each allowed by itself, may still
	add up to a flicker; then the light goes on toward `want`, but softly.
]]
local function soft(want: number, now: number): number
	local v = shown
	local is, path = shareNow, v.path
	if want == is then
		if now - v.still > STILL then
			table.clear(path)
			v.told = false
		end
	else
		v.still = now
		if (want - is) * v.way < 0 then
			table.clear(path)
			v.told = false
		end
		v.way = want - is
	end
	while path[1] and now - path[1].t > QUICK do
		table.remove(path, 1)
	end
	if #path == 0 then
		path[1] = { t = now, s = is }
	end
	-- (it goes only one way since the last turn: the farthest is the first)
	if want ~= is and not v.told and math.abs(want - path[1].s) >= HARD then
		while v.quick[1] and now - v.quick[1] >= 1 do
			table.remove(v.quick, 1)
		end
		if #v.quick < rules.PerSecond then
			v.told = true
			table.insert(v.quick, now)
		else
			want = path[1].s + (if want > is then 1 else -1) * HARD * 0.95
		end
	end
	table.insert(path, { t = now, s = want })
	return want
end

-- At every picture. `eye`: where the player looks from; `own`: the lantern in their hand, if there is one.
function Dark.step(eye: Vector3, own: Instance?)
	local now = clock()
	local least = 1
	for i = #dims, 1, -1 do
		if now >= dims[i].till then
			table.remove(dims, i)
		else
			least = math.min(least, at(dims[i], now))
		end
	end
	least = soft(least, now)
	shareNow = least
	if least < OTHERS then
		putOut(eye)
	elseif #out > 0 then
		lightAgain()
	end
	if own then
		for _, name in { "Flame", "FlameTip" } do
			local p = own:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				hide(p, least < BLACK)
			end
		end
	end
	for light, one in ones do
		local is = at(one.dim, now)
		if now >= one.dim.till or not light.Parent then
			ones[light] = nil
			light.Brightness = one.base
			if light:GetAttribute("LodWant") == false then
				light:SetAttribute("LodWant", nil)
			end
			if one.enabled and not wasOn[light] then
				light.Enabled = true
			end
			for _, flame in one.flames do
				hide(flame, false)
			end
		else
			light.Brightness = one.base * is
			-- (put out it is no point of light from afar either: GlintController asks for LodWant)
			local gone = is < BLACK
			if gone ~= (light:GetAttribute("LodWant") == false) and wasOn[light] == nil then
				light:SetAttribute("LodWant", if gone then false else nil)
				light.Enabled = not gone and one.enabled
			end
			for _, flame in one.flames do
				hide(flame, gone)
			end
		end
	end
end

-- Everything as it was, at once (the place is left, the player is dead).
function Dark.clear()
	table.clear(dims)
	table.clear(hard)
	table.clear(shown.quick)
	table.clear(shown.path)
	shown.told, shown.way = false, 0
	shareNow = 1
	lightAgain()
	for light, one in ones do
		ones[light] = nil
		if light.Parent then
			light.Brightness = one.base
			light:SetAttribute("LodWant", nil)
			light.Enabled = one.enabled
		end
		for _, flame in one.flames do
			hide(flame, false)
		end
	end
	for p, was in hidden do
		if p.Parent then
			p.Transparency = was
		end
	end
	table.clear(hidden)
end

return Dark

--!strict
--[[
	Pass (domain)
	The battle pass (configs/Pass): how far along the road a player is, and the claim of a step, which like a prize of the
	levels is the player's own act and happens ONCE.

	In the profile:  pass = { season = id, xp = number, claimed = { ["3"] = when } }
	A new season id empties the road (xp and claims); the skins, titles and gold already taken are the player's for good,
	because they live elsewhere in the profile.

	Pure: a profile table and the config tables in, the profile changed and a result out.

	Location: ServerScriptService.Server.Domain.Pass
]]

local Skins = require(script.Parent.Skins)

local Pass = {}

export type StepView = {
	step: number,
	reached: boolean,
	claimed: boolean,
	gold: number,
	title: string?,
	skins: { { id: string, name: string, rarity: string } },
}

export type View = {
	season: string,
	name: string,
	line: string,
	step: number, -- steps reached so far
	steps: number,
	xpInto: number, -- into the step being walked
	xpPerStep: number,
	waiting: number, -- reached and not taken yet
	road: { StepView },
}

export type Claimed = { step: number, gold: number, title: string?, skins: { string } }

local function box(profile: { [string]: any }, cfg: any): { season: string, xp: number, claimed: { [string]: any } }
	local pass = profile.pass
	if type(pass) ~= "table" or pass.season ~= cfg.Season.Id then
		pass = { season = cfg.Season.Id, xp = 0, claimed = {} }
		profile.pass = pass
	end
	pass.xp = pass.xp or 0
	pass.claimed = pass.claimed or {}
	return pass
end

-- The experience of a run also moves the pass. It stops at the end of the road. Returns the steps newly reached.
function Pass.addXp(profile: { [string]: any }, cfg: any, xp: number): number
	local pass = box(profile, cfg)
	local before = Pass.stepOf(profile, cfg)
	pass.xp = math.clamp(pass.xp + math.max(0, xp), 0, #cfg.Steps * cfg.XpPerStep)
	return Pass.stepOf(profile, cfg) - before
end

-- How many steps have been reached.
function Pass.stepOf(profile: { [string]: any }, cfg: any): number
	return math.min(#cfg.Steps, math.floor(box(profile, cfg).xp / cfg.XpPerStep + 1e-6))
end

function Pass.waiting(profile: { [string]: any }, cfg: any): number
	local pass = box(profile, cfg)
	local n = 0
	for step = 1, Pass.stepOf(profile, cfg) do
		if pass.claimed[tostring(step)] == nil then
			n += 1
		end
	end
	return n
end

--[[
	Takes what is on `step`. Returns the claim, or nil and why ("no such step", "not reached", "already taken"). `now` is
	os.time().
]]
function Pass.claim(profile: { [string]: any }, cfg: any, skinCfg: any, step: number, now: number): (Claimed?, string?)
	local reward = cfg.Steps[step]
	if not reward then
		return nil, "no such step"
	end
	if step > Pass.stepOf(profile, cfg) then
		return nil, "not reached"
	end
	local pass = box(profile, cfg)
	if pass.claimed[tostring(step)] ~= nil then
		return nil, "already taken"
	end
	pass.claimed[tostring(step)] = now
	local gold = math.max(0, math.floor(reward.Gold or 0))
	profile.currency = (profile.currency or 0) + gold
	if reward.Title then
		profile.prizes = profile.prizes or { claimed = {}, titles = {} }
		profile.prizes.titles = profile.prizes.titles or {}
		profile.prizes.titles[reward.Title] = true
	end
	local skins: { string } = {}
	for _, id in reward.Skins or {} do
		if Skins.give(profile, skinCfg, id, now) then
			table.insert(skins, id)
		end
	end
	return { step = step, gold = gold, title = reward.Title, skins = skins }, nil
end

-- The Battle pass page for one player.
function Pass.view(profile: { [string]: any }, cfg: any, skinCfg: any): View
	local pass = box(profile, cfg)
	local reached = Pass.stepOf(profile, cfg)
	local road: { StepView } = {}
	for step, reward in cfg.Steps do
		local skins = {}
		for _, id in reward.Skins or {} do
			local skin = skinCfg.List[id]
			if skin then
				table.insert(skins, { id = id, name = skin.Name, rarity = skin.Rarity })
			end
		end
		road[step] = {
			step = step,
			reached = step <= reached,
			claimed = pass.claimed[tostring(step)] ~= nil,
			gold = reward.Gold or 0,
			title = reward.Title,
			skins = skins,
		}
	end
	return {
		season = cfg.Season.Id,
		name = cfg.Season.Name,
		line = cfg.Season.Line,
		step = reached,
		steps = #cfg.Steps,
		xpInto = if reached >= #cfg.Steps then cfg.XpPerStep else pass.xp - reached * cfg.XpPerStep,
		xpPerStep = cfg.XpPerStep,
		waiting = Pass.waiting(profile, cfg),
		road = road,
	}
end

return Pass

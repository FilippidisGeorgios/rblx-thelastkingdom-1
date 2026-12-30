--!strict
--[[
	Scaling
	Reads the player-count difficulty curves from `configs/Difficulty` and returns the
	scaling parameters for a given party size — the "balanced, not linear" rule in one
	place. Shared so rewards/other systems can reuse it; only the server acts on it.

	Location: ReplicatedStorage.Shared.Scaling
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Danger = require(script.Parent.Danger)

local Scaling = {}

-- The run's DANGER (0..100, Shared/Danger): set once by the server when a run begins, folded into every
-- `forPlayers` answer so the waves, the trials, the King and the pay all feel it without being edited.
-- It is 0 in the Hub, and the client never sets it.
local runDanger = 0

export type Params = {
	enemyCountMult: number, -- always 1 since 2026-12-30 (see `many`); only trials that are no longer played read it
	enemyHealthMult: number,
	eliteWeight: number,
	rewardMult: number,
}

local DEFAULT: Params = {
	enemyCountMult = 1,
	enemyHealthMult = 1,
	eliteWeight = 0,
	rewardMult = 1,
}

local FULL_PARTY = 8

--[[
	HOW MANY of a group come: `count` for one player, `full` for a party of eight (none written: as many as for one), a
	straight line between the two. The one place where it is decided. The developer, 2026-12-30: "few zombies, 7 to 10 in
	each area, and the rest is the main boss", so neither the depth nor the Danger of a run adds a body.
]]
function Scaling.many(group: { count: number, full: number? }, playerCount: number): number
	local one = group.count
	local share = math.clamp((playerCount - 1) / (FULL_PARTY - 1), 0, 1)
	return math.max(0, math.floor(one + ((group.full or one) - one) * share + 0.5))
end

-- Scaling params for `playerCount`. Falls back to the largest defined entry <= count
-- (so 8 players uses the [8] row even if only some counts are defined).
function Scaling.forPlayers(playerCount: number): Params
	local difficulty = Config.get("Difficulty")
	local byCount = difficulty.PlayerCount
	local n = math.max(1, playerCount)

	local entry = byCount[n]
	if not entry then
		local bestKey = -1
		for k, v in byCount do
			if k <= n and k > bestKey then
				bestKey = k
				entry = v
			end
		end
	end
	if not entry then
		return DEFAULT
	end

	local params: Params = {
		enemyCountMult = 1,
		enemyHealthMult = entry.EnemyHealthMult or 1,
		eliteWeight = entry.EliteWeight or 0,
		rewardMult = entry.RewardMult or 1,
	}
	if runDanger > 0 then
		local extra = Scaling.forDanger(runDanger)
		params = {
			enemyCountMult = 1,
			enemyHealthMult = params.enemyHealthMult * extra.enemyHealthMult,
			eliteWeight = params.eliteWeight + extra.eliteWeight,
			rewardMult = params.rewardMult * extra.rewardMult,
		}
	end
	return params
end

--[[
	What `total` points of Danger do to the enemies and the pay (see configs/Difficulty.Danger). Pure of the
	run: `forPlayers` adds the run's own figure; this answers for any figure, so the train can preview one.
]]
function Scaling.forDanger(total: number): Danger.Multipliers
	return Danger.multipliers(total, Config.get("Difficulty").Danger)
end

-- How much quicker whoever hunts the players is in this run (1 = as written in its own config).
function Scaling.hunterPace(): number
	return if runDanger > 0 then Scaling.forDanger(runDanger).hunterMult else 1
end

-- A hunter's speeds in this run: a copy of `speeds` (numbers, or lists of them), each as much quicker as that.
function Scaling.paced(speeds: { [any]: any }): { [any]: any }
	local by = Scaling.hunterPace()
	local out: { [any]: any } = {}
	for key, v in speeds do
		out[key] = if type(v) == "number" then v * by else Scaling.paced(v)
	end
	return out
end

-- The server sets the run's Danger when the run begins (World/RunDifficultyService); 0 clears it.
function Scaling.setRunDanger(total: number)
	runDanger = math.max(0, total)
end

function Scaling.getRunDanger(): number
	return runDanger
end

--[[
	Scaling params for DEPTH: how much harder the castle gets as you go in.

	The second of the two curves in `configs/Difficulty`, and the one that had
	been sitting there written and unread. Area 5 is the spike; see the comment
	over the Areas table for the shape and why it is that shape.
]]
function Scaling.forArea(areaIndex: number): Params
	local difficulty = Config.get("Difficulty")
	local entry = difficulty.Areas and difficulty.Areas[areaIndex]
	if not entry then
		return DEFAULT
	end
	return {
		enemyCountMult = 1,
		enemyHealthMult = entry.EnemyHealthMult or 1,
		eliteWeight = 0, -- depth does not add elites; party size does
		rewardMult = 1,
	}
end

--[[
	The two curves multiplied, which is the whole point of them being separate:
	party size says how much the room can chew through, depth says what the
	castle is willing to send, and a solo player deep in and a full party near
	the door should both be working hard.
]]
function Scaling.combine(a: Params, b: Params): Params
	return {
		enemyCountMult = a.enemyCountMult * b.enemyCountMult,
		enemyHealthMult = a.enemyHealthMult * b.enemyHealthMult,
		eliteWeight = math.max(a.eliteWeight, b.eliteWeight),
		rewardMult = a.rewardMult * b.rewardMult,
	}
end

return Scaling

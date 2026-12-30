--!strict
--[[
	DeathGroup.spec
	Validates the pure group rules: alive counting, total-wipe detection (needs at
	least one participant), reviver availability, status filtering, who is alone, and
	that whoever is alone gets up for nothing and at once.

	Location: TestService.Tests.DeathGroup.spec
]]

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DeathGroup = require(ServerScriptService.Server.Domain.DeathGroup)
local Enums = require(ReplicatedStorage.Shared.Death.Enums)
local Economy: any = require(ReplicatedStorage.Config.Economy)

local S = Enums.DeathStatus

return function(t: any)
	t.test("aliveCount counts only Alive", function()
		local statuses = { a = S.Alive, b = S.Down, c = S.Alive, d = S.Waiting }
		assert(DeathGroup.aliveCount(statuses) == 2, "two alive")
	end)

	t.test("isWipe is true only when everyone has resolved to Waiting/Left", function()
		assert(not DeathGroup.isWipe({}), "empty is not a wipe")
		assert(not DeathGroup.isWipe({ a = S.Alive, b = S.Waiting }), "one alive: not a wipe")
		assert(not DeathGroup.isWipe({ a = S.Down, b = S.Left }), "someone still deciding: not a wipe")
		assert(DeathGroup.isWipe({ a = S.Waiting, b = S.Left }), "all resolved down: wipe")
	end)

	t.test("canReviveTeammates needs a living player", function()
		assert(DeathGroup.canReviveTeammates({ a = S.Alive, b = S.Down }), "an alive teammate can revive")
		assert(not DeathGroup.canReviveTeammates({ a = S.Down, b = S.Waiting }), "no reviver when all down")
	end)

	t.test("alone is whoever has nobody else in the run, from the start or since the others went", function()
		assert(DeathGroup.alone({ a = S.Down }, "a"), "nobody else was ever there")
		assert(DeathGroup.alone({}, "a"), "nor here")
		assert(DeathGroup.alone({ a = S.Waiting, b = S.Left }, "a"), "the friend went home")
		assert(not DeathGroup.alone({ a = S.Down, b = S.Alive }, "a"), "a friend stands")
		assert(not DeathGroup.alone({ a = S.Down, b = S.Down }, "a"), "a friend lies there and may get up")
		assert(not DeathGroup.alone({ a = S.Down, b = S.Waiting, c = S.Left }, "a"), "one went, one waits")
	end)

	t.test("whoever is alone wakes for nothing and at once; with friends it has its price", function()
		local gold, seconds = DeathGroup.wakes(true, Economy.Revive)
		assert(gold == 0 and seconds == 0, "alone: free, however poor and however soon")
		gold, seconds = DeathGroup.wakes(false, Economy.Revive)
		assert(gold == Economy.Revive.GoldCost and gold > 0, "with friends: gold")
		assert(seconds == Economy.Revive.CooldownSeconds and seconds > 0, "and not twice in a row")
		gold, seconds = DeathGroup.wakes(false, {})
		assert(gold == 0 and seconds == 0, "no rule, no price")
	end)

	t.test("withStatus returns the matching keys", function()
		local statuses = { a = S.Waiting, b = S.Alive, c = S.Waiting }
		local waiting = DeathGroup.withStatus(statuses, S.Waiting)
		table.sort(waiting)
		assert(#waiting == 2 and waiting[1] == "a" and waiting[2] == "c", "a and c are waiting")
	end)
end

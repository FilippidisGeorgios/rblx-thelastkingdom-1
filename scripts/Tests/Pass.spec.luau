--!strict
--[[
	Pass.spec
	The battle pass: the experience of the runs moves it, a step is taken once and only when reached, a new season begins it
	again without taking anything back, and nothing on it is ever strength.

	Location: TestService.Tests.Pass.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Pass = require(ServerScriptService.Server.Domain.Pass)
local Skins = require(ServerScriptService.Server.Domain.Skins)
local real: any = require(ReplicatedStorage.Config.Pass)
local skinCfg: any = require(ReplicatedStorage.Config.Skins)

local cfg = {
	Season = { Id = "one", Name = "One", Line = "" },
	XpPerStep = 100,
	Steps = { { Gold = 10 }, { Title = "Tester" }, { Skins = { "bow_raven" } } },
}

return function(t: any)
	t.test("experience moves it a step at a time and stops at the end of the road", function()
		local p: { [string]: any } = {}
		assert(Pass.addXp(p, cfg, 99) == 0 and Pass.stepOf(p, cfg) == 0, "not yet")
		assert(Pass.addXp(p, cfg, 1) == 1 and Pass.stepOf(p, cfg) == 1, "the first step")
		assert(Pass.addXp(p, cfg, 5000) == 2 and Pass.stepOf(p, cfg) == 3, "to the end")
		assert(p.pass.xp == 300, "and no further")
		assert(Pass.addXp(p, cfg, -50) == 0 and p.pass.xp == 300, "it never goes back")
	end)

	t.test("a step is taken once, and only when it is reached", function()
		local p: { [string]: any } = { currency = 0 }
		Pass.addXp(p, cfg, 200)
		assert(Pass.waiting(p, cfg) == 2, "two are waiting")
		local early, why = Pass.claim(p, cfg, skinCfg, 3, 1)
		assert(early == nil and why == "not reached", "the third is ahead")
		assert(Pass.claim(p, cfg, skinCfg, 1, 1) ~= nil and p.currency == 10, "gold")
		local again, why2 = Pass.claim(p, cfg, skinCfg, 1, 1)
		assert(again == nil and why2 == "already taken" and p.currency == 10, "once")
		assert(Pass.claim(p, cfg, skinCfg, 2, 1) ~= nil and p.prizes.titles.Tester, "a title")
		local none, why3 = Pass.claim(p, cfg, skinCfg, 9, 1)
		assert(none == nil and why3 == "no such step", "no ninth step")
		Pass.addXp(p, cfg, 100)
		local third = Pass.claim(p, cfg, skinCfg, 3, 1)
		assert(third and third.skins[1] == "bow_raven" and Skins.owns(p, skinCfg, "bow_raven"), "a skin")
		assert(Pass.waiting(p, cfg) == 0, "all taken")
	end)

	t.test("a new season begins the road again and takes nothing back", function()
		local p: { [string]: any } = { currency = 0 }
		Pass.addXp(p, cfg, 300)
		Pass.claim(p, cfg, skinCfg, 1, 1)
		Pass.claim(p, cfg, skinCfg, 3, 1)
		local nextSeason = { Season = { Id = "two", Name = "Two", Line = "" }, XpPerStep = 100, Steps = cfg.Steps }
		assert(Pass.stepOf(p, nextSeason) == 0 and Pass.waiting(p, nextSeason) == 0, "at the foot again")
		assert(p.currency == 10 and Skins.owns(p, skinCfg, "bow_raven"), "what was taken is kept")
	end)

	t.test("the page tells how far into the step, what is reached and what is taken", function()
		local p: { [string]: any } = { currency = 0 }
		Pass.addXp(p, cfg, 250)
		Pass.claim(p, cfg, skinCfg, 1, 1)
		local view = Pass.view(p, cfg, skinCfg)
		assert(view.step == 2 and view.steps == 3 and view.xpInto == 50 and view.waiting == 1, "half way to the third")
		assert(view.road[1].claimed and view.road[2].reached and not view.road[3].reached, "each step")
		assert(view.road[3].skins[1].rarity == "Epic", "what a step holds")
	end)

	t.test("the real pass: twelve steps, each with something, looks, titles and gold only", function()
		assert(#real.Steps == 12, "twelve")
		local finest = 0
		for step, reward in real.Steps do
			local any = false
			for key, value in reward do
				assert(key == "Gold" or key == "Skins" or key == "Title", ("step %d has '%s': the pass never gives strength"):format(step, tostring(key)))
				any = true
				if key == "Skins" then
					for _, id in value do
						assert(skinCfg.List[id], id .. " exists")
						finest = math.max(finest, Skins.rank(skinCfg, skinCfg.List[id].Rarity))
					end
				end
			end
			assert(any, "step " .. step .. " is not empty")
		end
		assert(finest == 5, "the end of it is worth the walk")
	end)
end

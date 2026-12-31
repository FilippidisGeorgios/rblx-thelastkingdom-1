--[[
	BuildNewMap.luau (2026-12-31)

	WHERE  Forgotten Lands, Edit mode, after a sync (tools/mksync.js).   RUN  loadstring(game.ServerStorage.TLK_Tools.BuildNewMap.Source)()()
	       or only some:  …()("pest nurse")      names, in this order: pit pest nurse women rows optimise

	Puts into the place what was built and tried without Studio: the Great Pit (5), the Pest House and its Nurse (1), the women and the street
	of the Weeping Rows (7). Each of them is its own tool and moves what stood there to ServerStorage.Assets.Retired; this one only calls them one
	after the other, goes on when one of them fails, and says what each has answered. It never saves and never publishes.

	NOTE: a tool, not game code. What it leaves lives in the place.
]]
local ServerStorage = game:GetService("ServerStorage")
local tools = (ServerStorage :: any).TLK_Tools

local function open(name: string): any
	local source = tools:FindFirstChild(name)
	assert(source, name .. " is not in TLK_Tools (sync first)")
	local made, wrong = loadstring(source.Source)
	assert(made, wrong)
	return made
end

local STEPS: { { any } } = {
	{ "pit", function() return open("BuildPit")()("all") end },
	{ "pest", function() return open("BuildPestHouse")()() end },
	{ "nurse", function() return open("BuildNurse")() end },
	{ "women", function() return open("BuildMourner")() end },
	{ "rows", function() return open("BuildRows")()("all") end },
	{ "optimise", function() return open("OptimiseCastle")() end },
}

return function(which: string?): string
	local said: { string } = {}
	for _, step in STEPS do
		if not which or string.find(" " .. which .. " ", " " .. step[1] .. " ", 1, true) then
			local began = os.clock()
			local ok, answer = xpcall(step[2], debug.traceback)
			table.insert(said, ("%s: %s (%.1f s) %s"):format(step[1], if ok then "done" else "FAILED", os.clock() - began, string.sub(tostring(answer), 1, 400)))
			task.wait()
		end
	end
	return table.concat(said, "\n")
end

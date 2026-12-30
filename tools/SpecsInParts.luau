--[[
	SpecsInParts — run in a place in EDIT MODE (command bar or the Studio tool), after SyncFromBundle.

	The specs (TestService.Tests) one case after the other, with a breath between them. `TestRunner.run()` does the same in one go,
	but the frights' specs alone take minutes, Studio stands still for as long, and a script that never yields is stopped by
	Studio itself ("exhausted allowed execution time").

	    local run = loadstring(game.ServerStorage.TLK_Tools.SpecsInParts.Source)()
	    run("Fright")          -- starts and answers at once; every spec whose name holds this ("" = all)
	    run()                  -- how far it is, and what failed

	EVERY RUN BEGINS WITH NEW MODULES. In edit mode a ModuleScript is run once and its answer kept, so after a sync the specs would go
	on testing the old text. The folders of code are therefore replaced by copies of themselves first (a copy has never been
	required). Nothing else is touched.

	NOTE: a tool, not game code. Not synced by Rojo.
]]

local ServerStorage = game:GetService("ServerStorage")
local REPORT = "TLK_SpecReport"

local function report(): StringValue
	local have = ServerStorage:FindFirstChild(REPORT)
	if not have then
		have = Instance.new("StringValue")
		have.Name = REPORT
		have.Archivable = false
		have.Parent = ServerStorage
	end
	return have :: StringValue
end

local function renew()
	for _, path in { "ReplicatedStorage.Shared", "ReplicatedStorage.Modules", "ReplicatedStorage.Config", "ServerScriptService.Server", "TestService.Tests" } do
		local at: Instance? = game
		for name in string.gmatch(path, "[^.]+") do
			at = at and at:FindFirstChild(name)
		end
		if at then
			local copy = at:Clone()
			local parent = at.Parent
			at:Destroy()
			copy.Parent = parent
		end
	end
end

return function(pattern: string?): string
	local box = report()
	if pattern == nil then
		return box.Value
	end
	if box:GetAttribute("Running") then
		return "one is running already: " .. box.Value
	end
	box:SetAttribute("Running", true)
	box.Value = "begins"
	task.spawn(function()
		local t0 = os.clock()
		renew()
		task.wait()
		local specs = {}
		for _, m in game:GetService("TestService").Tests:GetChildren() do
			if m:IsA("ModuleScript") and string.match(m.Name, "%.spec$") and string.find(m.Name, pattern, 1, true) then
				table.insert(specs, m)
			end
		end
		table.sort(specs, function(a, b)
			return a.Name < b.Name
		end)
		local passed, bad, slow = 0, {}, {}
		for i, m in specs do
			local cases = {}
			local ok, make = pcall(require, m)
			if ok and type(make) == "function" then
				local made, why = pcall(make, {
					test = function(name: string, fn: () -> ())
						table.insert(cases, { name = name, fn = fn })
					end,
				})
				if not made then
					table.insert(bad, m.Name .. ": " .. tostring(why))
				end
			else
				table.insert(bad, m.Name .. " does not load: " .. tostring(make))
			end
			for _, case in cases do
				task.wait()
				local began = os.clock()
				local fine, why = pcall(case.fn)
				local took = os.clock() - began
				if fine then
					passed += 1
				elseif string.find(tostring(why), "exhausted allowed execution time") then
					table.insert(slow, ("%s › %s (%.0f s)"):format(m.Name, case.name, took))
				else
					table.insert(bad, ("%s › %s — %s"):format(m.Name, case.name, tostring(why)))
				end
				box.Value = ("%d of %d specs, %.0f s: %d right, %d wrong, %d too long for Studio\n%s\n%s"):format(i, #specs, os.clock() - t0, passed, #bad, #slow, table.concat(bad, "\n"), table.concat(slow, "\n"))
			end
		end
		box.Value = "done. " .. box.Value
		box:SetAttribute("Running", nil)
	end)
	return "started"
end

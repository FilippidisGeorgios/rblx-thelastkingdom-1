--[[
	PlayServer (tools/play): the hands of whoever tries the game in Studio from outside. Never part of the game.

	The Studio tool's own code has another set of modules than the running game, so it cannot call a service. This Script can: it is
	put into the RUNNING game (never into the place), and takes its orders as attributes on ServerScriptService.

	    -- in Play, on the Server (ServerStorage.TLK_Tools comes with SyncFromBundle):
	    return require(game.ServerStorage.TLK_Tools.play.PlaySetup:Clone())
	    -- and then, in any later call:
	    _G.cmd("me")                       _G.cmd("where", { x, y, z, degrees })       _G.cmd("god", { on = true })
	    _G.cmd("spawn", { id = "shambler", z = -12 })      _G.cmd("enemies")       _G.cmd("killall")
	    _G.cmd("areas")                    _G.area(4)         -- the areas before the 4th are done: one stands before it
	    _G.dev(6, "fires", "light", "orchard")             -- what a trial offers for trying (its field `dev`)
	    _G.call("World.DeathService", "isAlive", "P")      -- any function of a server module; "P" is the player, { v = { x, y, z } } a Vector3
	    _G.go(Vector3.new(...), Vector3.new(...))          -- there, looking thither, when the ground has come

	The profile of whoever plays is kept in memory only: nothing of a trial run is ever saved.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local S = ServerScriptService:WaitForChild("Server")
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants) :: any
local Data = require(S.Services.DataService) :: any
local Memory = require(S.Domain.InMemoryStore) :: any
local Save = require(S.Services.SaveService) :: any

task.wait(1.5)
Save.setStore(Memory.new())

local World = S:FindFirstChild("World")
local function world(name: string): any
	return require((World :: any)[name])
end
local function me(): Player
	return Players:GetPlayers()[1]
end
local function entity(): any
	return world("CombatService").getEntity(Constants.CombatId.PlayerPrefix .. me().UserId)
end
local function root(): BasePart
	return ((me().Character :: any).HumanoidRootPart :: any) :: BasePart
end
local function round(v: number): number
	return math.round(v * 10) / 10
end
local function hit(id: string, source: string?, amount: number)
	world("CombatService").applyDamage({ targetId = id, sourceId = source, amount = amount, damageType = "True", flags = { ignoreInvulnerability = true } })
end

local cmds: { [string]: (a: any) -> any } = {}

function cmds.me()
	local e, character = entity(), me().Character
	local h = character and character:FindFirstChildOfClass("Humanoid")
	local r = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return HttpService:JSONEncode({
		hp = h and round(h.Health),
		entity = e and round(e.health.current),
		safe = e and e:isInvulnerable(),
		at = r and { round(r.Position.X), round(r.Position.Y), round(r.Position.Z) },
		anchored = r and r.Anchored,
		alive = world("DeathService").isAlive(me()),
		area = tostring(world("AreaService").areaOf(me())),
		hand = tostring(world("WeaponVisualService").inHand(me())),
		arrows = world("GearService").arrows(me()),
	})
end
function cmds.where(a)
	(me().Character :: Model):PivotTo(CFrame.new(a[1], a[2], a[3]) * CFrame.Angles(0, math.rad(a[4] or 0), 0))
	return "moved"
end
function cmds.god(a)
	entity().invulnerableUntil = if a.on then math.huge else 0
	return tostring(entity().invulnerableUntil)
end
function cmds.hurt(a)
	entity().invulnerableUntil = 0
	hit(entity().id, a.by, a.amount or 20)
	return round(entity().health.current)
end
function cmds.heal()
	entity().health.current = entity().health.max
	return round(entity().health.current)
end
function cmds.spawn(a)
	return world("EnemyService").spawn(a.id, (root().CFrame * CFrame.new(a.x or 0, 0, a.z or -12)).Position)
end
function cmds.killall()
	local n = 0
	for _, e in world("CombatService").getAllEntities() do
		if e.faction == "Enemies" and e.model and e.health.current > 0 then
			n += 1
			e.invulnerableUntil = 0
			hit(e.id, entity().id, 99999)
		end
	end
	return n
end
function cmds.enemies()
	local here = root().Position
	local list = {}
	for _, e in world("CombatService").getAllEntities() do
		if e.faction == "Enemies" and e.model then
			table.insert(list, ("%s %d studs, %d life"):format(tostring(e.model:GetAttribute("EnemyId")), (e.model:GetPivot().Position - here).Magnitude, e.health.current))
		end
	end
	return #list .. " | " .. table.concat(list, ", ", 1, math.min(#list, 25))
end
function cmds.areas()
	local A, T, o = world("AreaService"), world("TrialService"), {}
	for i = 1, 9 do
		table.insert(o, ("%d %s%s%s"):format(i, if A.isCleared(i) then "clear" else "shut", if T.isRunning(i) then " runs" else "", if A.hasEntered(i) then " entered" else ""))
	end
	return table.concat(o, " | ")
end
function cmds.clear(a)
	world("AreaService").clear(a.area)
	return "ok"
end
function cmds.force(a)
	world("TrialService").forceComplete(a.area)
	return "ok"
end
function cmds.done(a)
	world("TrialService").devDone(a.area, a.id)
	return "ok"
end
function cmds.profile()
	local p = Data.get(me())
	return HttpService:JSONEncode({ level = p.level, currency = p.currency, stats = p.stats, frights = p.frights, album = p.album })
end
function cmds.level(a)
	local p = Data.get(me())
	p.level, p.xp = a.level, a.xp or 0
	return p.level
end
-- what a trial offers for trying
function cmds.dev(a)
	local handle = world("TrialService").devHandle(a.area, a.id)
	local dev = handle and handle.dev
	if not dev then
		return if handle then "no dev" else "no handle"
	end
	if not a.fn then
		local names = {}
		for name in dev do
			table.insert(names, name)
		end
		table.sort(names)
		return table.concat(names, ", ")
	end
	return dev[a.fn](table.unpack(a.args))
end
function cmds.call(a)
	local m: any = S
	for _, name in string.split(a.path, ".") do
		m = m[name]
	end
	return (require(m) :: any)[a.fn](table.unpack(a.args))
end

local function given(list: { any }?): { any }
	local out = {}
	for i, x in list or {} do
		out[i] = if x == "P" then me() elseif type(x) == "table" and x.v then Vector3.new(x.v[1], x.v[2], x.v[3]) else x
	end
	return out
end
local function said(v: any): string
	if typeof(v) == "table" then
		local ok, text = pcall(HttpService.JSONEncode, HttpService, v)
		if ok then
			return text
		end
		local parts = {}
		for k, x in v do
			table.insert(parts, tostring(k) .. "=" .. tostring(x))
		end
		return table.concat(parts, " ")
	end
	return tostring(v)
end

ServerScriptService:GetAttributeChangedSignal("TLKCmd"):Connect(function()
	local text = ServerScriptService:GetAttribute("TLKCmd")
	if type(text) ~= "string" or text == "" then
		return
	end
	local order = HttpService:JSONDecode(text)
	local a = order.a or {}
	a.args = given(a.args)
	local fn = cmds[order.cmd]
	local ok, answer = pcall(function()
		return if fn then said(fn(a)) else "no such command: " .. tostring(order.cmd)
	end)
	ServerScriptService:SetAttribute("TLKAns", ("%d:%s%s"):format(order.n, if ok then "" else "ERROR ", tostring(answer)))
end)
ServerScriptService:SetAttribute("TLKAns", "ready " .. tostring(Config.get("Testing").On))

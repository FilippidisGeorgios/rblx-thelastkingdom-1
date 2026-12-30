--!strict
--[[
	Trial.Fixture
	Says that a thing of the room was touched, and when: a chest opened, a lever thrown, a bell struck, a rope pulled, the
	bellows worked, a door or a gate opened, a beam cut loose. Only that is sent (attributes on the thing itself); how it moves is drawn by each player's
	own game (Client/Controllers/FixtureController, Shared/Anim/FixtureMotion), so it is smooth, and one who comes later or
	walks up later finds it as it was left.

	The things are made ready by a tool (tools/DressVault, tools/DressGarth): tag `TLK_Fixture`, `Fixture` = what it is.
	Doors and gates, plain parts since they were built, are made ready here (`ready`). They are the ones that stand in the
	way: a player's own body meets them where his own game draws them; for everyone else (the dead, a shot) the server stops
	them being solid when they stand open.

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local FixtureMotion = require(game:GetService("ReplicatedStorage").Shared.Anim.FixtureMotion)

local Fixture = {}

local TAG = "TLK_Fixture"

-- Opens a lid or throws a lever, for good (until `rest`). `rate`: so many times quicker than it goes by itself.
function Fixture.turn(thing: Instance?, rate: number?)
	if thing and not thing:GetAttribute("Turned") then
		thing:SetAttribute("Shut", nil)
		thing:SetAttribute("Rate", rate)
		thing:SetAttribute("At", Workspace:GetServerTimeNow())
		thing:SetAttribute("Turned", true)
	end
end

-- Strikes a bell, pulls its rope, presses the bellows: it comes back by itself.
function Fixture.strike(thing: Instance?)
	if thing then
		thing:SetAttribute("At", Workspace:GetServerTimeNow())
	end
end

-- As it was built: a second run in the same server.
function Fixture.rest(thing: Instance?)
	if thing then
		thing:SetAttribute("Shut", nil)
		thing:SetAttribute("Rate", nil)
		thing:SetAttribute("At", nil)
		thing:SetAttribute("Turned", nil)
	end
end

-- A door's leaf ("door") or a gate ("gate"), made ready to be moved: `full` is degrees about `hinge`'s Y, or studs up.
function Fixture.ready(thing: Model, kind: string, hinge: CFrame, full: number, sound: string?)
	if thing:GetAttribute("Fixture") then
		return
	end
	thing.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	thing:SetAttribute("Fixture", kind)
	thing:SetAttribute("Hinge", hinge)
	thing:SetAttribute("Full", full)
	thing:SetAttribute("Sound", sound)
	CollectionService:AddTag(thing, TAG)
end

local function solid(thing: Instance, on: boolean)
	for _, p in thing:GetDescendants() do
		if p:IsA("BasePart") then
			if not on and p.CanCollide then
				p:SetAttribute("Solid", true)
				p.CanCollide = false
				p.CanQuery = false
			elseif on and p:GetAttribute("Solid") then
				p:SetAttribute("Solid", nil)
				p.CanCollide = true
				p.CanQuery = true
			end
		end
	end
end

function Fixture.open(thing: Instance?, rate: number?)
	if not thing or thing:GetAttribute("Turned") then
		return
	end
	Fixture.turn(thing, rate)
	local began = thing:GetAttribute("At")
	task.delay((if thing:GetAttribute("Fixture") == "gate" then FixtureMotion.GATE else FixtureMotion.DOOR) / (rate or 1), function()
		if thing:GetAttribute("At") == began then
			solid(thing, false)
		end
	end)
end

-- A locked door: the key goes in and turns (a `KeyTurn` in one of its leaves: tools/DressDoors), and then the leaves open.
function Fixture.unlock(leaves: { Instance? })
	local wait = 0
	for _, leaf in leaves do
		local key = leaf and leaf:FindFirstChild("KeyTurn", true)
		if key then
			Fixture.turn(key)
			wait = FixtureMotion.KEY
		end
	end
	task.delay(wait, function()
		for _, leaf in leaves do
			Fixture.open(leaf)
		end
	end)
end

-- An open door falls shut again, and everybody sees it and hears it (`shut` puts it back at once). `rate`: so many times quicker than
-- the door of a castle goes. Nobody may be standing in its way: that is for whoever calls this to look at.
function Fixture.close(thing: Instance?, rate: number?)
	if not thing or not thing:GetAttribute("Turned") then
		return
	end
	thing:SetAttribute("Turned", nil)
	thing:SetAttribute("Shut", true)
	thing:SetAttribute("Rate", rate)
	thing:SetAttribute("At", Workspace:GetServerTimeNow()) -- (last: the screens begin when this changes)
	solid(thing, true)
end

function Fixture.shut(thing: Instance?)
	if thing then
		Fixture.rest(thing:FindFirstChild("KeyTurn", true))
		Fixture.rest(thing)
		solid(thing, true)
	end
end

-- Lets `piece` fall to `to`. The server puts it there when it has landed.
function Fixture.fall(piece: BasePart, to: CFrame)
	piece:SetAttribute("Fixture", "fall")
	piece:SetAttribute("Falls", to)
	piece:SetAttribute("At", Workspace:GetServerTimeNow())
	CollectionService:AddTag(piece, TAG)
	task.delay(FixtureMotion.fallEnds(piece.CFrame, to) + 0.1, function()
		if piece.Parent and piece:GetAttribute("Falls") == to then
			piece.CFrame = to
		end
	end)
end

return Fixture

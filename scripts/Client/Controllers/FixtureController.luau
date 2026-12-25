--!strict
--[[
	FixtureController
	Draws the things of a room as they are touched: chests that open, levers, bells and their ropes, doors, gates, the smith's
	bellows, beams that fall. The server only says what was touched and when (attributes `At` and `Turned` on the thing, tag `TLK_Fixture`:
	Server/World/Trial/Fixture); Shared/Anim/FixtureMotion says how it moves; every frame between is this player's own.

	  Fixture = "lid"      children of its `Lid` turn about `Hinge` (a world CFrame, X along the hinge) to `Full` degrees
	            "lever"    children of `Throw` turn about `Hinge` (Z out of the wall) from `From` to `Full`
	            "bell"     children of `Swing` and `Clapper` about `Hinge` (Z along the pin)
	            "rope"     children of `Rope` go down and sway about `Hinge`
	            "door"     the whole leaf about `Hinge` (Y along the hinge) to `Full` degrees; `Sound` names what it is made of
	            "gate"     the whole of it straight up, `Full` studs
	            "key"      children of the thing: unseen until it is touched, then in along `Hinge`'s Z (out of the door = -Z) and
	                       round it by `Full` degrees; it was built where it ends, and then goes with its door
	            "bellows"  Bellows_Top, Bellows_Tacks and Bellows_Fold_1..4 about `Hinge`
	            "fall"     the part itself, from where it is to `Falls`

	A "lid" or a "door" can be shut again: `Shut` = true beside a new `At`. `Rate` = how many times quicker than it is
	written it goes (a house door is not a castle's).

	A thing far away (streamed out) is simply not here; when it comes, it is drawn as it was left.

	Place: client (both places: the Trials' rooms, and the lobby's inn door and chests, Server/Hub/HouseService).

	Location: StarterPlayer.StarterPlayerScripts.Client.Controllers.FixtureController
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Motion = require(ReplicatedStorage.Shared.Anim.FixtureMotion)
local AudioController = require(script.Parent.AudioController)

local FixtureController = {}

FixtureController.Name = "FixtureController"

local TAG = "TLK_Fixture"
local rad = math.rad

type Held = { part: BasePart, rest: CFrame }
type Kind = {
	long: number, -- seconds until it is still
	draw: (number) -> (), -- the seconds since it was touched; a very long time = as it was left
	cues: { { at: number, name: string, share: number?, dust: boolean? } },
	shut: Kind?, -- the way back, for what can be closed again
}

-- Where each part stood when it was first seen: the server never moves one, so that is always its place at rest, however
-- late it came in and whatever has been drawn since.
local first: { [BasePart]: CFrame } = {}

local function gather(from: Instance?, hinge: CFrame, only: { [string]: boolean }?): { Held }
	local l: { Held } = {}
	if from then
		for _, p in from:GetDescendants() do
			if p:IsA("BasePart") and p.Name ~= "Body" and (not only or only[p.Name]) then
				local stood = first[p] or p.CFrame
				first[p] = stood
				table.insert(l, { part = p, rest = hinge:ToObjectSpace(stood) })
			end
		end
	end
	return l
end

local function place(l: { Held }, frame: CFrame)
	for _, h in l do
		h.part.CFrame = frame * h.rest
	end
end

local kinds: { [string]: (Instance, CFrame) -> Kind } = {}

function kinds.lid(thing: Instance, hinge: CFrame): Kind
	local lid = gather(thing:FindFirstChild("Lid"), hinge)
	local full = tonumber(thing:GetAttribute("Full")) or 100
	return {
		long = Motion.LID,
		draw = function(t: number)
			place(lid, hinge * CFrame.Angles(rad(Motion.lid(t, full)), 0, 0))
		end,
		cues = { { at = 0.02, name = "LidCreak" }, { at = Motion.LID_KNOCK, name = "LidKnock" } },
		shut = {
			long = Motion.LID_SHUT,
			draw = function(t: number)
				place(lid, hinge * CFrame.Angles(rad(Motion.lidShut(t, full)), 0, 0))
			end,
			cues = { { at = 0.02, name = "LidCreak", share = 0.6 }, { at = Motion.LID_SHUT_KNOCK, name = "LidKnock", share = 1.3 } },
		},
	}
end

function kinds.lever(thing: Instance, hinge: CFrame): Kind
	local from, full = tonumber(thing:GetAttribute("From")) or 35, tonumber(thing:GetAttribute("Full")) or -35
	-- it was built standing at `From`
	local bar = gather(thing:FindFirstChild("Throw"), hinge * CFrame.Angles(0, 0, rad(from)))
	return {
		long = Motion.LEVER,
		draw = function(t: number)
			place(bar, hinge * CFrame.Angles(0, 0, rad(Motion.lever(t, from, full))))
		end,
		cues = { { at = 0.04, name = "LeverThrow" } },
	}
end

function kinds.bell(thing: Instance, hinge: CFrame): Kind
	local bronze, clapper = gather(thing:FindFirstChild("Swing"), hinge), gather(thing:FindFirstChild("Clapper"), hinge)
	local cues: { { at: number, name: string, share: number?, dust: boolean? } } = {}
	for i, at in Motion.STROKES do
		table.insert(cues, { at = at, name = "BellStroke", share = 1 - (i - 1) * 0.17 })
	end
	return {
		long = Motion.BELL,
		draw = function(t: number)
			local own, loose = Motion.bell(t)
			local frame = hinge * CFrame.Angles(0, 0, rad(own))
			place(bronze, frame)
			place(clapper, frame * CFrame.Angles(0, 0, rad(loose)))
		end,
		cues = cues,
	}
end

function kinds.rope(thing: Instance, hinge: CFrame): Kind
	local rope = gather(thing:FindFirstChild("Rope"), hinge)
	return {
		long = Motion.ROPE,
		draw = function(t: number)
			local down, sway = Motion.rope(t)
			place(rope, hinge * CFrame.new(0, -down, 0) * CFrame.Angles(rad(sway * 0.4), 0, rad(sway)))
		end,
		cues = { { at = 0.05, name = "RopePull" } },
	}
end

function kinds.door(thing: Instance, hinge: CFrame): Kind
	local leaf = gather(thing, hinge)
	local full = tonumber(thing:GetAttribute("Full")) or 90
	local made = thing:GetAttribute("Sound")
	return {
		long = Motion.DOOR,
		draw = function(t: number)
			place(leaf, hinge * CFrame.Angles(0, rad(Motion.door(t, full)), 0))
		end,
		cues = if typeof(made) == "string" then { { at = 0.05, name = made }, { at = Motion.DOOR_KNOCK, name = "DoorKnock" } } else {},
		shut = {
			long = Motion.DOOR_SHUT,
			draw = function(t: number)
				place(leaf, hinge * CFrame.Angles(0, rad(Motion.doorShut(t, full)), 0))
			end,
			cues = if typeof(made) == "string" then { { at = 0.03, name = made, share = 0.7 }, { at = Motion.DOOR_SHUT_KNOCK, name = "DoorKnock" } } else {},
		},
	}
end

function kinds.gate(thing: Instance, hinge: CFrame): Kind
	local bars = gather(thing, hinge)
	local full = tonumber(thing:GetAttribute("Full")) or 8
	return {
		long = Motion.GATE,
		draw = function(t: number)
			place(bars, hinge * CFrame.new(0, full * Motion.gate(t), 0))
		end,
		cues = { { at = 0, name = "GateRise" }, { at = Motion.GATE - 0.1, name = "GateStop" } },
	}
end

function kinds.key(thing: Instance, hinge: CFrame): Kind
	local key = gather(thing, hinge)
	local full = tonumber(thing:GetAttribute("Full")) or 180
	return {
		long = Motion.KEY,
		draw = function(t: number)
			for _, h in key do
				h.part.Transparency = if t > 0 then 0 else 1
			end
			-- once it is home the door it hangs on has it
			if t > 0 and t < Motion.KEY then
				local out, turned = Motion.key(t, full)
				place(key, hinge * CFrame.new(0, 0, -out) * CFrame.Angles(0, 0, rad(turned - full)))
			end
		end,
		cues = { { at = 0.30, name = "KeyIn" }, { at = Motion.KEY_BITES + 0.05, name = "KeyTurn" } },
	}
end

function kinds.bellows(thing: Instance, hinge: CFrame): Kind
	local groups: { { list: { Held }, share: number } } = {
		{ list = gather(thing, hinge, { Bellows_Top = true, Bellows_Tacks = true }), share = 1 },
	}
	for i = 1, 4 do
		table.insert(groups, { list = gather(thing, hinge, { [("Bellows_Fold_%d"):format(i)] = true }), share = (i - 0.5) / 4 })
	end
	return {
		long = Motion.BELLOWS,
		draw = function(t: number)
			local turned = Motion.bellows(t) * Motion.BELLOWS_TURN
			for _, g in groups do
				place(g.list, hinge * CFrame.Angles(rad(turned * g.share), 0, 0))
			end
		end,
		cues = { { at = 0, name = "BellowsBlow" } },
	}
end

-- what a weight throws up when it comes down on an old floor
local function dust(at: Vector3, wide: number)
	local anchor = Instance.new("Part")
	anchor.Name = "Dust"
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(wide, 0.4, wide)
	anchor.Position = at
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(96, 86, 72))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(0.5, 0.86), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 3.2) })
	e.Lifetime = NumberRange.new(0.8, 1.7)
	e.Speed = NumberRange.new(1.5, 4.5)
	e.SpreadAngle = Vector2.new(80, 80)
	e.Drag = 2.4
	e.LightEmission = 0
	e.LightInfluence = 1
	e.Enabled = false
	e.Parent = anchor
	anchor.Parent = Workspace
	e:Emit(9)
	Debris:AddItem(anchor, 2)
end

local function fall(piece: BasePart): Kind?
	local to = piece:GetAttribute("Falls")
	if typeof(to) ~= "CFrame" then
		return nil
	end
	local from = piece.CFrame
	return {
		long = Motion.fallEnds(from, to),
		draw = function(t: number)
			piece.CFrame = Motion.fall(from, to, t)
		end,
		cues = if piece.Name == "Rope_Heap"
			then { { at = 0, name = "RopePull", share = 0.5 }, { at = Motion.fallTime(from, to), name = "RopeFall" } }
			else { { at = Motion.fallTime(from, to), name = if piece.Name == "Rubble" then "StoneFall" else "BeamFall", dust = piece.Size.Magnitude > 1.2 } },
	}
end

local function watch(thing: Instance)
	local made: Kind? = nil
	local loop: RBXScriptConnection? = nil
	-- What it is, where it turns, and the parts that turn. The server writes the first two beside the tag, and the tag can
	-- reach a player before them, or before the thing's own parts (the lobby's door, 2026-12-25: it was made with no leaf
	-- in it and never moved): so it is made anew every time it is touched, and when a part of it comes in late.
	local function make()
		local kindName = thing:GetAttribute("Fixture")
		local hinge = thing:GetAttribute("Hinge")
		if typeof(kindName) == "string" and kinds[kindName] and typeof(hinge) == "CFrame" then
			made = kinds[kindName](thing, hinge)
		end
	end
	make()

	local function sound(name: string, share: number?)
		local at = if thing:IsA("BasePart") then thing else thing:FindFirstChildWhichIsA("BasePart", true)
		if at then
			AudioController.at(name, at, share)
		end
	end

	local function begin()
		if loop then
			loop:Disconnect()
			loop = nil
		end
		if thing:IsA("BasePart") then
			made = fall(thing)
		else
			make()
		end
		local kind = made
		if not kind then
			return
		end
		local began = tonumber(thing:GetAttribute("At"))
		if not began then
			kind.draw(0)
			return
		end
		if thing:GetAttribute("Shut") == true and kind.shut then
			kind = kind.shut
		end
		local rate = tonumber(thing:GetAttribute("Rate")) or 1
		local t = (Workspace:GetServerTimeNow() - began) * rate
		if t > kind.long then
			kind.draw(1e6)
			return
		end
		local cue = 1
		-- one who comes in the middle of it does not hear its beginning
		while kind.cues[cue] and kind.cues[cue].at < t - 0.4 do
			cue += 1
		end
		loop = RunService.RenderStepped:Connect(function()
			local now = math.max(0, Workspace:GetServerTimeNow() - began) * rate
			while kind.cues[cue] and now >= kind.cues[cue].at do
				sound(kind.cues[cue].name, kind.cues[cue].share)
				if kind.cues[cue].dust and thing:IsA("BasePart") then
					dust(thing.Position - Vector3.new(0, 0.3, 0), 1.6)
				end
				cue += 1
			end
			if now > kind.long then
				kind.draw(1e6)
				if loop then
					loop:Disconnect()
					loop = nil
				end
			else
				kind.draw(now)
			end
		end)
	end

	thing:GetAttributeChangedSignal("At"):Connect(begin)
	local again = false
	thing.DescendantAdded:Connect(function(d: Instance)
		if d:IsA("BasePart") and not again then
			again = true
			task.defer(function() -- (once for all that come together)
				again = false
				begin()
			end)
		end
	end)
	thing.DescendantRemoving:Connect(function(d: Instance)
		if d:IsA("BasePart") then
			task.defer(function() -- (moved to another folder of the same thing, it is still the same part)
				if not d:IsDescendantOf(Workspace) then
					first[d] = nil
				end
			end)
		end
	end)
	thing.Destroying:Connect(function()
		for p in first do
			if p:IsDescendantOf(thing) then
				first[p] = nil
			end
		end
		if loop then
			loop:Disconnect()
			loop = nil
		end
	end)
	begin()
end

function FixtureController.Init() end

function FixtureController.Start()
	local function add(thing: Instance)
		if thing:IsDescendantOf(Workspace) then
			task.spawn(watch, thing)
		end
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	for _, thing in CollectionService:GetTagged(TAG) do
		add(thing)
	end
end

return FixtureController

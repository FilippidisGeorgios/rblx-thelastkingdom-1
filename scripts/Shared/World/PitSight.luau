--!strict
--[[
	PitSight (2026-12-31)
	What a screen knows of the Great Pit at this moment (docs/systems/GreatPit.md): the trial's words on the place, his state, and
	from them where the cart is and where his lamp hangs. Asked by Controllers/PitController, RideController, OverseerController and
	StoneController, so that all four see the same pit.

	    PitSight.place()        Decorations.Area5.Pit, or nil (another place; not built; not here yet)
	    PitSight.facts()        what has begun there (PitMoves.Facts), read again when it changes
	    PitSight.him()          his model, or nil; PitSight.state() what he does (Lamp.State)
	    PitSight.pose(now)      where he and his lamp are
	    PitSight.cart(now)      how far down the road the cart is, and how fast it goes; PitSight.lift() how high its middle is over it
    PitSight.wagon(now)     the miners' cart: its frame on the line of its rails, how fast it goes
	    PitSight.has(point)     is it in the pit, or on its rim?

	Everywhere else (the Hub, a castle without a pit) it says nil and costs a look a second.

	Location: ReplicatedStorage.Shared.World.PitSight (asked by the clients only).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Lamp = require(script.Parent.Lamp)
local PitMoves = require(script.Parent.PitMoves)
local Track = require(script.Parent.Track)

local PitSight = {}

local LOOKS = 1 -- seconds between two looks for what is not there

export type Numbers = { P: any, shape: any, road: any, ride: any }

local numbers: Numbers? = nil
local folder: Instance? = nil
local folderAt = -math.huge
local link: RBXScriptConnection? = nil
local facts: PitMoves.Facts? = nil
local him: Model? = nil
local himAt = -math.huge
local state: Lamp.State? = nil

-- The config and the lines worked out from it (once; they are long to make).
function PitSight.numbers(): Numbers
	local n = numbers
	if not n then
		local P = Config.get("Pit")
		local road = Track.spiral(P)
		n = { P = P, shape = Track.shape(P), road = road, ride = Track.ride(P, road) }
		numbers = n
	end
	return n :: Numbers
end

function PitSight.now(): number
	return Workspace:GetServerTimeNow()
end

function PitSight.place(): Instance?
	local f = folder
	if f and f.Parent then
		return f
	end
	local now = os.clock()
	if now - folderAt < LOOKS then
		return nil
	end
	folderAt = now
	folder, facts = nil, nil
	if link then
		link:Disconnect()
		link = nil
	end
	local found: Instance? = Workspace
	for _, name in { "Gameplay", "Battleground", "Decorations", "Area" .. Config.get("Pit").Area, "Pit" } do
		found = found and found:FindFirstChild(name)
	end
	if found then
		folder = found
		link = found.AttributeChanged:Connect(function()
			facts = nil
		end)
	end
	return found
end

function PitSight.facts(): PitMoves.Facts?
	local f = PitSight.place()
	if not f then
		return nil
	end
	local have = facts
	if not have then
		have = PitMoves.read(f)
		facts = have
	end
	return have
end

function PitSight.him(): Model?
	local m = him
	if m and m.Parent == Workspace then
		return m
	end
	local now = os.clock()
	if now - himAt < LOOKS * 0.4 then
		return nil
	end
	himAt = now
	him, state = nil, nil
	for _, d in Workspace:GetChildren() do
		if d.Name == "Overseer" and d:IsA("Model") and d:GetAttribute("Seq") then
			him = d
			return d
		end
	end
	return nil
end

function PitSight.state(): Lamp.State?
	local m = PitSight.him()
	if not m then
		return nil
	end
	local s = state
	if not s or s.seq ~= m:GetAttribute("Seq") then
		s = Lamp.read(m)
		state = s
	end
	return s
end

function PitSight.cart(now: number): (number, number)
	local n = PitSight.numbers()
	local f = PitSight.facts()
	if not f then
		return n.P.Cart.Start, 0
	end
	return PitMoves.cart(n.P, f, now)
end

function PitSight.lift(): number
	local place = PitSight.place()
	local stations = place and place:FindFirstChild("Stations")
	local cart = stations and stations:FindFirstChild("Cart")
	local up = cart and cart:GetAttribute("Lift")
	return if type(up) == "number" then up else 3.8
end

function PitSight.wagon(now: number): (CFrame, number)
	local n = PitSight.numbers()
	local f = PitSight.facts()
	local line, speed = PitMoves.wagon(n.P, n.ride, f and f.ride, now)
	return line, speed
end

function PitSight.pose(now: number): Lamp.Pose?
	local s = PitSight.state()
	if not s then
		return nil
	end
	local n = PitSight.numbers()
	local cart = PitSight.cart(now)
	return Lamp.pose(n.P, n.road, s, now, n.road:at(cart).Position.Y)
end

function PitSight.has(at: Vector3): boolean
	local P = Config.get("Pit")
	local x, z = at.X - P.Centre.X, at.Z - P.Centre.Z
	return math.abs(x) < 188 and math.abs(z) < 118 and at.Y > P.Floor - 30 and at.Y < 120
end

return PitSight

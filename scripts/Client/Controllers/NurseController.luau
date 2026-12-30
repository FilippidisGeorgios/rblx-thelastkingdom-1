--!strict
--[[
	NurseController (2026-12-31)
	What the Nurse of the Pest House looks like on THIS player's screen (docs/systems/PestHouse.md). The server puts her where she is ten
	times a second and says two things of her: `Hunts` (0: she is on her way under the floor, or waits there) and `Takes` (whom she has).
	Everything that moves on her is made here, by Shared/Anim/NurseMotion: she has no steps, all of her leans into the way she goes, the falls
	of her gown and her veils come after, and when she stands nothing of her moves any more but her face, which turns to whoever is nearest.

	So ZombieAnimController is told to let her stand (`stand`) and to ask here for her pose at every picture; it goes on drawing her place
	smoothly between the server's words. The welds of her cloth (`Sewn`, tools/BuildNurse) are this screen's own: they are written in the
	same moment as her joints, so that a veil is never a picture behind the head it hangs on.

	Her song is a sound on her head that the server put there; her cry it plays itself (Trial/Nurse). Neither needs a screen.

	Place: client, both places (in the lobby there is no such body: it looks twice a second and does nothing).
	Folder: Client/Controllers, booted by the Loader; it only draws. The numbers: configs/PestHouse.Nurse.Drawn.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ZombieAnimController = require(script.Parent.ZombieAnimController)

local Config = require(ReplicatedStorage.Shared.Config)
local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)
local NurseMotion = require(ReplicatedStorage.Shared.Anim.NurseMotion)

local NurseController = {}

NurseController.Name = "NurseController"

local TAG = "TLK_Undead"
local STEP = "TLK_Nurse"
local FAR = 130 -- studs from the eyes: beyond it she stands as she is

type Sewn = { weld: Weld, row: NurseMotion.Sewn }

local player = Players.LocalPlayer
local N: any = nil -- configs/PestHouse.Nurse

local her: Model? = nil
local stand: ZombieAnimController.Stand? = nil
local motion: NurseMotion.Motion? = nil
local sewn: { Sewn } = {}
local hosts: { [string]: CFrame } = {}
local seen: NurseMotion.Seen = { eyes = nil, prey = nil }
local lastAt = 0
local lookedAt: Player? = nil

--==========================================================================
-- Whom she looks at
--==========================================================================
local function headOf(p: Player): Vector3?
	local character = p.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	return if humanoid and humanoid.Health > 0 and head and head:IsA("BasePart") then head.Position else nil
end

-- the nearest who lives; she does not let go of one for another who is only a step nearer
local function choose(at: Vector3)
	local best, nearest: number = nil :: Player?, math.huge
	for _, p in Players:GetPlayers() do
		local head = headOf(p)
		if head then
			local far = (head - at).Magnitude - (if p == lookedAt then 4 else 0)
			if far < nearest then
				best, nearest = p, far
			end
		end
	end
	lookedAt = best
end

local function whom(m: Model)
	local takes = m:GetAttribute("Takes")
	seen.prey = nil
	if type(takes) == "number" then
		local who = Players:GetPlayerByUserId(takes)
		local character = who and who.Character
		local head = character and character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			seen.prey = head.Position
		end
	end
	seen.eyes = if lookedAt then headOf(lookedAt) else nil
end

--==========================================================================
-- Her pose, at every picture
--==========================================================================
local open = { Right = 0, Left = 0 } -- her fingers (ZombieMotion.fingers: -1 spread wide, 1 a fist)
local function make(rig: ClipPlayer.Rig, at: CFrame): ({ [string]: CFrame }, { [string]: number })
	local m = her
	local now = os.clock()
	local dt = now - lastAt
	lastAt = now
	local s = motion
	if not s or s.rig ~= rig then
		local sole = m and m:GetAttribute("Sole")
		s = NurseMotion.new(rig, N.Drawn, if type(sole) == "number" then sole else 3.6)
		motion = s
	end
	if m then
		whom(m)
	end
	local pose = NurseMotion.step(s :: NurseMotion.Motion, dt, at, seen)
	NurseMotion.hosts(s :: NurseMotion.Motion, pose, hosts)
	for _, piece in sewn do
		piece.weld.C0 = NurseMotion.cloth(s :: NurseMotion.Motion, hosts, piece.row)
	end
	open.Right = -0.12 - 0.5 * math.max((s :: NurseMotion.Motion).hands, (s :: NurseMotion.Motion).take)
	open.Left = open.Right
	return pose, open
end

local function step()
	local m, s, camera = her, stand, Workspace.CurrentCamera
	local root = m and m.PrimaryPart
	if not (m and s and root and camera) then
		return
	end
	-- (0: she goes down through the floor as she stood; under it she is not drawn at all)
	local hunts = m:GetAttribute("Hunts")
	if (type(hunts) == "number" and hunts > 0 or m:GetAttribute("Takes") ~= nil) and (root.Position - camera.CFrame.Position).Magnitude < FAR then
		s.again = true
	else
		lastAt = os.clock()
	end
end

--==========================================================================
-- She comes, she goes
--==========================================================================
local function adopt(m: Model)
	her, motion = m, nil
	table.clear(sewn)
	for _, p in m:GetChildren() do
		local how = NurseMotion.CLOTH[p.Name]
		local weld = p:FindFirstChild("Sewn")
		if how and weld and weld:IsA("Weld") and weld.Part0 then
			table.insert(sewn, { weld = weld, row = { host = weld.Part0.Name, hangs = how.hangs, home = weld.C0, at = how.at } })
		end
	end
	lastAt = os.clock()
end

local function isShe(d: Instance): boolean
	return d:IsA("Model") and d.PrimaryPart ~= nil and (d:GetAttribute("Type") == N.Id or d:GetAttribute("Unit") == N.Id) and d:IsDescendantOf(Workspace)
end

local function lookForHer(): boolean
	local m = her
	if not (m and m:IsDescendantOf(Workspace)) then
		her, stand, motion = nil, nil, nil
		for _, d in CollectionService:GetTagged(TAG) do
			if isShe(d) then
				adopt(d :: Model)
				break
			end
		end
		m = her
	end
	if not m then
		return false
	end
	if not stand then
		-- (`again` is set at every picture: `step`)
		local s: ZombieAnimController.Stand = { at = nil, again = true, make = make }
		if ZombieAnimController.stand(m, s) then
			stand = s
		end
	end
	local root = m.PrimaryPart
	if root then
		choose(root.Position)
	end
	return true
end

--==========================================================================
-- What is so just now, for a check or a test (nothing in the game asks).
function NurseController.state(): any
	local s = motion
	return {
		her = her,
		stands = stand ~= nil,
		sewn = #sewn,
		looksAt = lookedAt and lookedAt.Name,
		motion = s,
		pose = s and { yaw = math.deg(s.yaw), pitch = math.deg(s.pitch), tilt = math.deg(s.tilt), hands = s.hands, take = s.take, speed = math.sqrt(s.x * s.x + s.z * s.z) },
	}
end

function NurseController.Init() end

function NurseController.Start()
	N = Config.get("PestHouse").Nurse
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, step)
	task.spawn(function()
		while true do
			task.wait(if lookForHer() then 0.25 else 0.5)
		end
	end)
	if player then
		player.CharacterAdded:Connect(function()
			lookedAt = nil
		end)
	end
end

return NurseController

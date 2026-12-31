--!strict
--[[
	MournerController (2026-12-31)
	The seven women of the Weeping Rows on THIS player's screen (docs/plans/designs/weeping-rows.md): their poses at every picture
	(Shared/Anim/MournerMotion), and their weeping.

	THE SILENCE WARNS. A woman's weeping stops in a fifth of a second when she has noticed something, and comes back slowly. The server says
	only what she does (attributes of her body, Server/World/Trial/Mourner):
	    Doing   weep listen stare rise run look knock sit hold after long rouse wander home inside
	    Pose    how she sits here (MournerMotion.SEATS)
	    LookAt  a place her head turns to; LookWho: the UserId of a player instead

	Place: client. Folder: Client/Controllers, booted by the Loader; it only draws and sounds. The body itself is carried and smoothed by
	ZombieAnimController (`stand`).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ZombieAnimController = require(script.Parent.ZombieAnimController)
local Config = require(ReplicatedStorage.Shared.Config)
local ClipPlayer = require(ReplicatedStorage.Shared.Anim.ClipPlayer)
local MournerMotion = require(ReplicatedStorage.Shared.Anim.MournerMotion)

local MournerController = {}

MournerController.Name = "MournerController"

local TAG = "TLK_Undead"
local IDS: { [string]: boolean } = { mourner = true, old_mother = true } -- the seven, and the one who goes about with a lantern
local FAR = 150
local QUIET, AGAIN = 12, 0.8 -- how fast the weeping goes, and comes back

type Woman = { m: Model, stand: ZombieAnimController.Stand, motion: MournerMotion.Motion?, last: number, voice: Sound?, loud: number, full: number }
local women: { [Model]: Woman } = {}

local function lookOf(m: Model): Vector3?
	local who = m:GetAttribute("LookWho")
	if type(who) == "number" and who ~= 0 then
		local p = Players:GetPlayerByUserId(who)
		local head = p and p.Character and p.Character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head.Position
		end
	end
	local at = m:GetAttribute("LookAt")
	return if typeof(at) == "Vector3" then at else nil
end

local function adopt(m: Model)
	local w: Woman = { m = m, stand = nil :: any, motion = nil, last = os.clock(), voice = nil, loud = 0, full = 0 }
	local open = { Right = 0.25, Left = 0.25 }
	local seed = (#m:GetFullName() + (tonumber(m:GetAttribute("Seed")) or 1)) * 1.37
	local function make(rig: ClipPlayer.Rig, at: CFrame): ({ [string]: CFrame }, { [string]: number })
		local now = os.clock()
		local dt = now - w.last
		w.last = now
		local s = w.motion
		if not s or s.rig ~= rig then
			local sole = m:GetAttribute("Sole")
			s = MournerMotion.new(rig, if type(sole) == "number" then sole else 3, seed)
			w.motion = s
		end
		local pose, fingers = MournerMotion.step(s :: MournerMotion.Motion, dt, at, {
			doing = tostring(m:GetAttribute("Doing") or "weep"),
			seat = tostring(m:GetAttribute("Pose") or "heels"),
			look = lookOf(m),
		})
		open.Right, open.Left = fingers, fingers
		return pose, open
	end
	w.stand = { at = nil, again = true, make = make }
	if ZombieAnimController.stand(m, w.stand) then
		women[m] = w
	end
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	for m, w in women do
		local root = m.PrimaryPart
		if not (root and m:IsDescendantOf(Workspace)) then
			women[m] = nil
			continue
		end
		w.stand.again = camera == nil or (root.Position - camera.CFrame.Position).Magnitude < FAR
		-- HER FEET, bare on the stones: as loud and as quick as she goes
		local feet = root:FindFirstChild("Feet")
		local s = w.motion
		if feet and feet:IsA("Sound") and s then
			local go = math.clamp((s.speed - 3) / 12, 0, 1)
			feet.Volume = (tonumber(feet:GetAttribute("Full")) or 0) * go
			feet.PlaybackSpeed = 0.75 + s.speed * 0.028
		end
		-- HER WEEPING
		local voice = w.voice
		if not voice then
			local head = m:FindFirstChild("Head")
			local s = head and head:FindFirstChild("Weep")
			if s and s:IsA("Sound") then
				w.voice, w.full, voice = s, s.Volume, s
				w.loud = 1
			end
		end
		if voice then
			local doing = m:GetAttribute("Doing")
			local goal = if doing == "weep" then 1 elseif doing == "after" then 0.5 else 0
			w.loud += (goal - w.loud) * (1 - math.exp(-dt * (if goal < w.loud then QUIET else AGAIN)))
			voice.Volume = w.full * w.loud
		end
	end
end

local function isOne(d: Instance): boolean
	return d:IsA("Model") and d.PrimaryPart ~= nil and (IDS[d:GetAttribute("Type") :: any] or IDS[d:GetAttribute("Unit") :: any]) == true and d:IsDescendantOf(Workspace)
end

-- For a check: what is so just now.
function MournerController.state(): any
	local list = {}
	for m, w in women do
		table.insert(list, { model = m, doing = m:GetAttribute("Doing"), loud = w.loud, motion = w.motion })
	end
	return list
end

function MournerController.Init() end

function MournerController.Start()
	if not Config.get("Rows") then
		return
	end
	local function look()
		for _, d in CollectionService:GetTagged(TAG) do
			if isOne(d) and not women[d :: Model] then
				adopt(d :: Model)
			end
		end
	end
	RunService:BindToRenderStep("TLK_Mourners", Enum.RenderPriority.Character.Value + 1, step)
	task.spawn(function()
		while true do
			look()
			task.wait(0.5)
		end
	end)
end

return MournerController

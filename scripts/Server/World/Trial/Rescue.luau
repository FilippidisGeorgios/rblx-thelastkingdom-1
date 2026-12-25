--!strict
--[[
	Trial task: `rescue`
	A villager is tied to a chair in the tavern. Untie him (a held 20 seconds,
	progress kept if you break off, ropes falling away as it goes), and get him
	to the gate alive.

	HE SITS (2026-12-25)
	The body on the chair is drawn by each player's own game (Shared/Anim/CaptiveMotion:
	he hangs in the ropes, tries them, lifts his head to whoever comes). This side only
	says who he is and what has happened to him, as attributes: `Work` = "bound",
	`Helped` while hands are on the ropes, `Loose` = how many are off, `Rise` = when the
	last one fell. The four ropes are the chair's own (tools/DressPrisoner); each goes at
	its share of the time (CaptiveMotion.ROPES) and falls to the floor. Then he gets up,
	and the SAME body, where it stands, becomes the unit that walks.

	THE HOLD
	One continuous press, but banked: every second a player has held the prompt is
	kept, summed across players (two people untie him twice as fast: faster,
	never required). The prompt's ring is set to the time that REMAINS at the
	start of each hold, so it never lies about how long is left. It is a held
	interaction because it is meant to be the long, exposed thing in the chamber:
	you stand still in a tavern in the Rows while the dead come.

	THE WALK
	Once free he is a real unit (\`prisoner_villager\`: Players side, a body and
	health, does not fight) that follows the party. The dead target the nearest
	thing that is not one of them, which is now sometimes him. The task is done
	when he stands within \`reach\` studs of the passage out, alive.

	IF HE DIES
	It must never leave the chamber impossible. A second prisoner is found tied
	to the chair after \`respawnDelay\` seconds, and a third; when those are spent
	the Rows give up no one else, the way opens, and the team's bonus is lost
	(\`RunModService\` party flag \`prisonerAlive\` goes false). He keeps walking
	with the party after the gate and the flag follows him: dead at any later
	point, the bonus is gone.

	Params (configs/Trials):
	  chair          dotted path of the chair model (a child `SeatPoint`, a folder `Ropes`; dressed by tools/DressPrisoner)
	  enemy          the configs/Enemies id
	  seconds        total held time to free him
	  reach          studs from the passage that counts as "at the gate"
	  retries        extra prisoners after a death
	  respawnDelay   seconds before the next one is found
	  lines          what he says when freed

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CaptiveMotion = require(ReplicatedStorage.Shared.Anim.CaptiveMotion)

local AreaService = require(script.Parent.Parent.AreaService)
local CombatService = require(script.Parent.Parent.CombatService)
local EnemyService = require(script.Parent.Parent.EnemyService)
local RunModService = require(script.Parent.Parent.RunModService)
local Fixture = require(script.Parent.Fixture)
local Util = require(script.Parent.Util)

local Rescue = {}

local rng = Random.new()

-- one left on the chair by a run that was lost: a second run in the same server ties its own
local leftOver: Model? = nil

function Rescue.create(ctx: any, def: any)
	local banked = 0
	local holds: { [Player]: number } = {}
	local prompt: ProximityPrompt? = nil
	local captive: Model? = nil
	local ropes: { BasePart } = {} -- in the order they are undone
	local off = 0 -- how many are
	local heap: BasePart? = nil -- what a fallen rope looks like
	local fallen: { BasePart } = {}
	local seat: BasePart? = nil
	local seatPos = Vector3.zero
	local feetY = 0
	local facing = Vector3.zero

	local freed = false
	local finished = false
	local retriesLeft: number = def.retries
	local entityId: string? = nil
	local watching = false
	local ticker: RBXScriptConnection? = nil
	local diedConnection: any = nil

	local function progress(): number
		local total = banked
		local now = os.clock()
		for _, startedAt in holds do
			total += now - startedAt
		end
		return total
	end

	-- rope number `i` lets go: gone from him, and lying on the floor where it fell
	local function drop(i: number)
		local rope, on = ropes[i], seat
		if not rope or not on then
			return
		end
		rope.Transparency = 1
		local from = heap
		if not from then
			return
		end
		local floor = feetY - on.Position.Y
		for _, f in CaptiveMotion.ROPES[i].falls do
			local piece = from:Clone()
			piece.Name = "Rope_Heap"
			piece.Transparency = 0
			piece.Size = from.Size * f.size
			local lie = floor + piece.Size.Y * 0.40
			local turn = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			piece.CFrame = on.CFrame * CFrame.new(f.from) * turn * CFrame.Angles(0.5, 0, 0.35)
			piece.Parent = ctx.folder
			table.insert(fallen, piece)
			Fixture.fall(piece, on.CFrame * CFrame.new(f.to.X, lie, f.to.Z) * turn)
		end
	end

	local function paintRopes()
		local fraction = progress() / def.seconds
		while off < #ropes and off < #CaptiveMotion.ROPES - 1 and fraction >= CaptiveMotion.ROPES[off + 1].share do
			off += 1
			drop(off)
			if captive then
				captive:SetAttribute("Loose", off)
			end
		end
		if captive then
			captive:SetAttribute("Helped", next(holds) ~= nil)
		end
	end

	local function clearCaptive()
		if captive then
			captive:Destroy()
			captive = nil
		end
		leftOver = nil
		for _, piece in fallen do
			piece:Destroy()
		end
		table.clear(fallen)
	end

	local function spawnCaptive()
		banked = 0
		holds = {}
		freed = false
		off = 0
		clearCaptive()
		for _, rope in ropes do
			rope.Transparency = 0
		end
		-- The body stands where he will stand when he is up, a step before the seat; that he sits is how he is drawn.
		local at = seatPos + facing * CaptiveMotion.STEP
		local body = EnemyService.spawnStatic(def.enemy, Vector3.new(at.X, feetY, at.Z), at + facing * 10, feetY)
		captive = body
		leftOver = body
		if body then
			local link = Instance.new("ObjectValue")
			link.Name = "Chair"
			link.Value = seat
			link.Parent = body
			body:SetAttribute("Work", "bound")
			body:SetAttribute("Loose", 0)
		end
		if prompt then
			prompt.HoldDuration = def.seconds
			prompt.ObjectText = "The prisoner - bound"
			prompt.Enabled = true
		end
		paintRopes()
	end

	local function onSuccess()
		finished = true
		RunModService.setFlag("prisonerAlive", true)
		ctx.hint(nil)
		ctx.note("He is through the gate road alive. He will remember it, and so will the Rows.", 5)
		ctx.done()
	end

	local function onDeath()
		entityId = nil
		if finished then
			-- Dead after the gate: the bonus goes, the chamber is long done.
			RunModService.setFlag("prisonerAlive", false)
			ctx.note("The prisoner is dead.", 4)
			return
		end
		ctx.note("He is dead.", 4)
		if retriesLeft > 0 then
			retriesLeft -= 1
			ctx.hint("Free the prisoner")
			task.delay(def.respawnDelay, function()
				if finished then
					return
				end
				ctx.note("Another voice, from the cellar stair: someone else was kept. The chair is tied again.", 5)
				spawnCaptive()
			end)
		else
			finished = true
			RunModService.setFlag("prisonerAlive", false)
			ctx.hint(nil)
			ctx.note("The Rows give up no one else. The way is open, and the price is paid.", 6)
			ctx.done()
		end
	end

	-- on his feet: the body that sat there is a unit from now on
	local function walk()
		local body = captive
		captive = nil
		leftOver = nil
		local at = seatPos + facing * CaptiveMotion.STEP
		if body and body.Parent then
			body:SetAttribute("Work", nil)
			body:SetAttribute("Helped", nil)
		else
			body = nil
		end
		local id = EnemyService.spawn(def.enemy, Vector3.new(at.X, feetY, at.Z), nil, feetY, body)
		entityId = id
		RunModService.setFlag("prisonerAlive", true)
		ctx.hint("Get him to the gate alive")
		local line = def.lines[math.random(#def.lines)]
		ctx.note(line, 6)
		if diedConnection then
			diedConnection()
		end
		diedConnection = CombatService.EntityDied:connect(function(entity: any)
			if entity.id == entityId then
				onDeath()
			end
		end)
		watching = true
	end

	local function free()
		if freed then
			return
		end
		freed = true
		if prompt then
			prompt.Enabled = false
		end
		while off < #ropes do
			off += 1
			drop(off)
		end
		local body = captive
		if body then
			body:SetAttribute("Loose", off)
			body:SetAttribute("Helped", false)
			body:SetAttribute("Rise", Workspace:GetServerTimeNow())
		end
		task.delay(CaptiveMotion.RISE, function()
			if freed and captive == body and not finished then
				walk()
			end
		end)
	end

	return {
		start = function()
			local chair = Util.find(def.chair)
			if not chair then
				ctx.warn("rescue: no chair at " .. tostring(def.chair))
				return
			end
			local point = chair:FindFirstChild("SeatPoint", true)
			if not (point and point:IsA("BasePart")) then
				ctx.warn("rescue: the chair has no SeatPoint (run tools/DressPrisoner)")
				return
			end
			seat = point
			seatPos = point.Position
			-- The floor is said by the tool that set the chair down: a ray from above would find the roof.
			feetY = tonumber(point:GetAttribute("Floor")) or seatPos.Y - 1.34
			-- The chair faces the way its seat part's front faces; the prisoner looks out the same way.
			facing = Vector3.new(point.CFrame.LookVector.X, 0, point.CFrame.LookVector.Z).Unit

			local tied = chair:FindFirstChild("Ropes")
			for _, r in CaptiveMotion.ROPES do
				local rope = tied and tied:FindFirstChild(r.name)
				if rope and rope:IsA("BasePart") then
					table.insert(ropes, rope)
				end
			end
			local loose = tied and tied:FindFirstChild("Rope_Heap")
			heap = if loose and loose:IsA("BasePart") then loose else nil
			if leftOver then
				leftOver:Destroy()
				leftOver = nil
			end

			prompt = Util.prompt(ctx.folder, Vector3.new(seatPos.X, feetY + 2.7, seatPos.Z) + facing * 1.1, "UntiePrompt", "Untie him", "The prisoner - bound", def.seconds, 11)
			local p = prompt :: ProximityPrompt
			p.PromptButtonHoldBegan:Connect(function(player: Player)
				holds[player] = os.clock()
			end)
			p.PromptButtonHoldEnded:Connect(function(player: Player)
				local startedAt = holds[player]
				if startedAt then
					banked += os.clock() - startedAt
					holds[player] = nil
				end
				if not freed then
					p.HoldDuration = math.max(0.6, def.seconds - banked)
					local left = math.max(0, math.ceil(def.seconds - banked))
					p.ObjectText = if banked > 0.5 then ("The prisoner - %ds more"):format(left) else "The prisoner - bound"
				end
			end)
			p.Triggered:Connect(function()
				free()
			end)
			Players.PlayerRemoving:Connect(function(player)
				holds[player] = nil
			end)

			spawnCaptive()
			ctx.hint("Free the prisoner in the tavern")

			ticker = RunService.Heartbeat:Connect(function()
				if not freed and not finished then
					paintRopes()
					if progress() >= def.seconds then
						free()
					end
				end
				if watching and entityId and not finished then
					local entity = CombatService.getEntity(entityId)
					local model = entity and entity.model
					if model and entity and entity:isAlive() then
						local gate = AreaService.passageOf(ctx.area)
						local pos = model:GetPivot().Position
						if Vector3.new(pos.X - gate.X, 0, pos.Z - gate.Z).Magnitude <= def.reach then
							watching = false
							onSuccess()
						end
					end
				end
			end)
		end,

		stop = function()
			-- The task is done (or the trial over): he stays alive and keeps following; only the chair is finished with.
			if ticker then
				ticker:Disconnect()
				ticker = nil
			end
			if prompt then
				prompt.Enabled = false
			end
		end,

		progress = function(): (number, number)
			return math.floor(progress()), def.seconds
		end,
	}
end

return Rescue

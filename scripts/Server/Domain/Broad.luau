--!strict
--[[
	Broad
	Makes one of the dead broader and deeper than it was modelled, and hardly taller (2026-12-30, the developer, about the Doctor
	of the Catacombs: "15 to 20% thicker, in width and in depth; not a larger circle of harm, he is only to LOOK bulkier").

	A body of one skin (tools/zombie/OneBody) is fifteen pieces that turn about joints. Each piece is made wider and deeper in its
	own space and keeps its length, and everything that is fixed to it goes along: the joints (so they stay at the same place of
	the skin), the bones of the fingers and the back, what is worn on it (a mask, a hat) and what the body says about its own
	limbs (the attributes Bulk and BulkFrame, by which it is laid on the ground). The head and the hands grow the same in all
	directions: a face that is only wider is a joke, a hand that is only wider is a flipper.

	The root is not touched: every reach, every hit and every sight is measured from it.

	    Broad.make(model, { Trunk = 1.18, Limbs = 1.17, Head = 1.08, Hands = 1.15 })

	Done once to the master a unit is made from, before it is cloned (Server/World/EnemyService.Init): nothing is uploaded and
	the saved place is not changed. A second call does nothing.

	Location: ServerScriptService.Server.Domain.Broad
]]

local Broad = {}

export type Shares = { Trunk: number, Limbs: number, Head: number, Hands: number }

local function each(k: number): Vector3
	return Vector3.new(k, k, k)
end

local function round(k: number): Vector3
	return Vector3.new(k, 1, k)
end

-- How much each of the fifteen pieces grows, in its own space.
local function shares(by: Shares): { [string]: Vector3 }
	local out: { [string]: Vector3 } = {
		LowerTorso = round(by.Trunk),
		UpperTorso = round(by.Trunk),
		Head = each(by.Head),
	}
	for _, side in { "Right", "Left" } do
		for _, piece in { "UpperArm", "LowerArm", "UpperLeg", "LowerLeg", "Foot" } do
			out[side .. piece] = round(by.Limbs)
		end
		out[side .. "Hand"] = each(by.Hands)
	end
	return out
end

local function moved(at: CFrame, grow: Vector3): CFrame
	return at.Rotation + at.Position * grow
end

-- How much a thing that lies at `turn` in a space that grows by `grow` grows along its own three sides.
local function along(turn: CFrame, grow: Vector3): Vector3
	return Vector3.new((turn.XVector * grow).Magnitude, (turn.YVector * grow).Magnitude, (turn.ZVector * grow).Magnitude)
end

-- The bones and the marks inside a piece: each hangs in the one above it, so its place is worked out in the piece's own space.
local function marks(above: Instance, was: CFrame, now: CFrame, grow: Vector3)
	for _, mark in above:GetChildren() do
		if mark:IsA("Attachment") then -- (a Bone is one too)
			local restWas = was * mark.CFrame
			local restNow = moved(restWas, grow)
			mark.CFrame = now:Inverse() * restNow
			marks(mark, restWas, restNow, grow)
		end
	end
end

type Worn = { part: BasePart, host: BasePart, weld: Instance }
type Tie = { other: BasePart, weld: Instance }

function Broad.make(model: Model, by: Shares)
	if model:GetAttribute("Broad") then
		return
	end
	model:SetAttribute("Broad", true)
	local grow: { [BasePart]: Vector3 } = {}
	for name, share in shares(by) do
		local piece = model:FindFirstChild(name)
		if piece and piece:IsA("BasePart") then
			grow[piece] = share
		end
	end

	-- what is worn, and on what: found before anything moves
	local held: { [BasePart]: { Tie } } = {}
	local function tie(from: BasePart, other: BasePart, weld: Instance)
		local list: { Tie }? = held[from]
		if list then
			table.insert(list, { other = other, weld = weld })
		else
			held[from] = { { other = other, weld = weld } }
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("Weld") then
			local a, b = (d :: any).Part0 :: BasePart?, (d :: any).Part1 :: BasePart?
			if a and b then
				tie(a, b, d)
				tie(b, a, d)
			end
		end
	end
	local worn: { Worn } = {}
	local known: { [BasePart]: boolean } = {}
	local queue: { BasePart } = {}
	for piece in grow do
		known[piece] = true
		table.insert(queue, piece)
	end
	local i = 1
	while i <= #queue do
		local host = queue[i]
		i += 1
		local ties: { Tie }? = held[host]
		if ties then
			for _, one in ties do
				if not known[one.other] and one.other.Name ~= "HumanoidRootPart" then
					known[one.other] = true
					table.insert(worn, { part = one.other, host = host, weld = one.weld })
					table.insert(queue, one.other)
				end
			end
		end
	end

	-- the joints: where they sit in a piece grows with it
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			local a, b = d.Part0, d.Part1
			if a and grow[a] then
				d.C0 = moved(d.C0, grow[a])
			end
			if b and grow[b] then
				d.C1 = moved(d.C1, grow[b])
			end
		end
	end

	-- the pieces themselves
	for piece, share in grow do
		piece.Size *= share
		marks(piece, CFrame.identity, CFrame.identity, share)
		local size, frame = piece:GetAttribute("Bulk"), piece:GetAttribute("BulkFrame")
		if typeof(size) == "Vector3" and typeof(frame) == "CFrame" then
			piece:SetAttribute("Bulk", size * along(frame.Rotation, share))
			piece:SetAttribute("BulkFrame", moved(frame, share))
		end
	end

	-- what is worn on them (the nearest to the skin first: a feather goes with the hat, the hat with the head)
	local wasAt: { [BasePart]: CFrame } = {}
	for _, w in worn do
		wasAt[w.part] = w.part.CFrame
	end
	for _, w in worn do
		local host, part, weld = w.host, w.part, w.weld
		local hostWas = wasAt[host] or host.CFrame -- (the pieces have not moved)
		local share = grow[host]
		local rest = hostWas:ToObjectSpace(wasAt[part])
		local own = along(rest.Rotation, share)
		part.CFrame = host.CFrame * moved(rest, share)
		part.Size *= own
		marks(part, CFrame.identity, CFrame.identity, own)
		grow[part] = own
		if weld:IsA("WeldConstraint") then
			-- (it holds the offset its two parts had when it was tied)
			local again = Instance.new("WeldConstraint")
			again.Name = weld.Name
			again.Part0, again.Part1 = weld.Part0, weld.Part1
			again.Parent = weld.Parent
			weld:Destroy()
		elseif weld:IsA("Weld") then
			local first = weld.Part0 == host
			weld.C0 = moved(weld.C0, if first then share else own)
			weld.C1 = moved(weld.C1, if first then own else share)
		end
	end
end

return Broad

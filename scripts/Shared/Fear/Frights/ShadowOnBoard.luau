--!strict
--[[
	Frights.ShadowOnBoard (2026-12-30)
	THE SHADOW ON THE BOARD. The first page of the wood, and the first meeting. Somebody reads the gamekeepers' rule with their back to
	the trees; the server has stood the Huntsman behind them (World/Trial/Huntsman.reads) and he does not stir until he is looked at.

	    (they put the page down)
	    0.30  the moon comes out behind them. The board turns pale, and on it lies their own shadow: a head, two shoulders. And antlers
	          grow out of the head
	    0.90  the wood is silent
	    1.20  the antlers lean to one side. The head they are on is not theirs: it comes out from behind their own
	    1.70  a branch breaks, close behind
	    2.00  the moon is gone, and the shadow with it. They turn round, and there he stands (his cry and the start of the picture are
	          Client/Controllers/HuntsmanController's)

	THE SECOND TIME the moon comes out, and there is only their own shadow; it goes; and when it comes back, he stands in it, and he is
	much larger.

	Told by the server, so no dice are thrown for it and it needs no spot (configs/Frights: `Told`). It waits for the page to be put
	down. Who turns round before that sees no shadow: he is there anyway.

	The shadow is no cast shadow (on a weak computer there are none): it is his own antlers and skull, and a few plain pieces, flat and
	black, a finger's breadth before the board. It is the same on every screen, whatever the quality.

	Location: ReplicatedStorage.Shared.Fear.Frights.ShadowOnBoard
]]

local Fear = script.Parent.Parent
local Fright = require(Fear.Fright)
local Reel = require(Fear.Reel)

local ShadowOnBoard = {}

local BOARD = "Places.GamekeepersBoard.Board"
local LONGEST = 90 -- seconds a page may be read
local HALF = 42 -- degrees: they still have the board before them
local MOON = Color3.fromRGB(150, 168, 206)
local RANGE, BRIGHT = 34, 2.6
local DARK = 0.12 -- how much of the board is seen through the shadow
local BEFORE = 0.07 -- studs before the board
local THIN = 0.03
local LEAN = 17 -- degrees his head is laid to one side

-- What the shadow is made of, in studs on the board: from its lower edge up, from the middle of the shadow to the right.
type Piece = { part: BasePart, x: number, y: number, his: boolean, turn: CFrame }

local function plain(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Color = Color3.new()
	p.Material = Enum.Material.Fabric
	p.Transparency = 1
	p.Name = "Shadow"
end

local function made(w: Fright.World, class: string, size: Vector3): BasePart
	local p = Instance.new(class) :: BasePart
	plain(p)
	p.Size = size
	p.Parent = w.shades.folder()
	return p
end

-- One of the things on his head, flat: `high` studs. Nil when he wears none.
local function flat(w: Fright.World, name: string, high: number): BasePart?
	local him = w.hunting()
	local gear = him and him:FindFirstChild("HeadGear")
	local thing = gear and gear:FindFirstChild(name)
	if not (thing and thing:IsA("BasePart")) then
		return nil
	end
	local copy = w.shades.copy(thing)
	if not (copy and copy:IsA("BasePart")) then
		return nil
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	plain(copy)
	copy.Size = Vector3.new(thing.Size.X * high / thing.Size.Y, high, THIN)
	return copy
end

function ShadowOnBoard.begin(w: Fright.World): Reel.Reel?
	local board = w.find(BOARD)
	if not (board and board:IsA("BasePart")) then
		return nil
	end
	-- the face of it that they stand before
	local side = if (w.eye().Position - board.Position):Dot(board.CFrame.LookVector) >= 0 then 1 else -1
	local front = CFrame.lookAt(board.Position, board.Position + board.CFrame.LookVector * side, board.CFrame.UpVector)
	local low = -board.Size.Y / 2
	local face = front * CFrame.new(0, low, -board.Size.Z / 2 - BEFORE)

	local r = Reel.new()
	local pieces: { Piece } = {}
	local moon: any = nil
	r:always(function()
		w.hush(false)
		if moon then
			moon.off(0.1)
		end
		for _, p in pieces do
			p.part:Destroy()
		end
	end)

	local function put(part: BasePart?, x: number, y: number, his: boolean, turn: CFrame?)
		if part then
			table.insert(pieces, { part = part, x = x, y = y, his = his, turn = turn or CFrame.identity })
		end
	end
	-- their own: a head, a neck, two shoulders that end where the board does
	local function own()
		local head = made(w, "Part", Vector3.new(0.86, 1.12, THIN))
		local round = Instance.new("SpecialMesh")
		round.MeshType = Enum.MeshType.Sphere
		round.Parent = head
		put(head, 0, 1.36, false)
		put(made(w, "Part", Vector3.new(0.44, 0.5, THIN)), 0, 0.74, false)
		put(made(w, "Part", Vector3.new(1.1, 0.56, THIN)), 0, 0.28, false)
		for _, s in { -1, 1 } do
			-- (a wedge is high at its back: its back is turned to the neck)
			put(made(w, "WedgePart", Vector3.new(THIN, 0.56, 0.8)), s * 0.95, 0.28, false, CFrame.Angles(0, math.rad(-90 * s), 0))
		end
	end
	-- and his: `large`: how much larger than theirs
	local function his(large: number)
		put(flat(w, "StagSkull", 1.5 * large), 0, 1.5 * large, true)
		put(flat(w, "Antlers", 1.55 * large), 0, 2.45 * large, true)
	end

	local grown, lean, seen = 1, 0, 0
	-- (his head turns about the root of his neck)
	local function draw()
		for _, p in pieces do
			local at = if p.his then CFrame.new(0, 0.7, -THIN) * CFrame.Angles(0, 0, math.rad(lean)) * CFrame.new(p.x * grown, (p.y - 0.7) * grown, 0) else CFrame.new(p.x, p.y, 0)
			p.part.CFrame = face * at * p.turn
			p.part.Transparency = 1 - seen * (1 - DARK)
		end
	end
	local function rises(at: number)
		r:at(at, function()
			local eye = w.eye()
			local back = Vector3.new(-eye.LookVector.X, 0, -eye.LookVector.Z)
			moon = w.shades.glow(eye.Position + (if back.Magnitude > 0.05 then back.Unit else Vector3.zAxis) * 8 + Vector3.new(0, 9, 0), MOON, RANGE, BRIGHT)
		end)
		r:during(at, at + 0.55, function(k)
			seen = Fright.ease(k)
			draw()
		end)
	end
	local function sets(at: number)
		r:at(at, function()
			if moon then
				moon.off(0.3)
				moon = nil
			end
		end)
		r:during(at, at + 0.3, function(k)
			seen = 1 - k
			draw()
		end)
	end
	local function branch(at: number)
		r:at(at, function()
			local behind = w.hunter()
			w.say("Branch", behind or "behind", 0.5)
		end)
	end

	r:when(0, LONGEST, function()
		return w.page() == nil
	end, function()
		r:cut()
		if not Fright.sees(w, board.Position, HALF) then
			return -- (they have turned round already)
		end
		-- who turns round in the middle of it needs no shadow any more
		r:when(0.3, 6, function()
			return not Fright.sees(w, board.Position, 70)
		end, function()
			r:cut()
			sets(0)
			r:ends(0.4)
		end)
		own()
		if w.seen == 0 then
			his(1)
			rises(0.3)
			r:at(0.9, function()
				w.hush(true)
			end)
			r:during(0.9, 2, function(k)
				grown = 1 + 0.1 * k
				lean = LEAN * Fright.ease(math.clamp((k - 0.25) / 0.6, 0, 1))
				draw()
			end)
			branch(1.7)
			sets(2)
			r:ends(2.7)
		else
			rises(0.3)
			sets(1.5)
			r:at(1.85, function()
				his(1.24)
				lean, grown = LEAN * 0.6, 1
				w.hush(true)
			end)
			rises(2.2)
			r:during(2.75, 3.6, function(k)
				grown = 1 + 0.16 * k
				draw()
			end)
			branch(3.3)
			sets(3.6)
			r:ends(4.3)
		end
	end)
	return r
end

return ShadowOnBoard

--!strict
--[[
	StoneShell (2026-12-31)
	What somebody sees who is turning to stone (docs/systems/GreatPit.md §Stone; Client/Controllers/StoneController): the rock grows in from
	the edge of the picture, piece by piece, until they look out of it as out of the eye holes of a statue. Each press of E knocks one
	piece out. When the last of it goes, all that is left flies.

	The pieces are real stone, a stud before the eyes: whatever lights the place lights them, so when his lamp comes over you, you see it
	on your own rim. The middle of the picture is always free: you see who is coming.

	    local shell = StoneShell.new(seed?)
	    shell.step(camera, over, gone, dt)   at every picture, after everybody who moves the camera. `over` 0..1: how far the stone has
	                                         come; `gone`: how many pieces are knocked out
	    shell.strike()                       a press: it trembles
	    shell.burst()                        flesh again: all of it flies
	    shell.clear()                        at once, nothing

	Location: ReplicatedStorage.Shared.World.StoneShell (called by the clients only).
]]

local Workspace = game:GetService("Workspace")

local StoneShell = {}

local PIECES = 26
StoneShell.PIECES = PIECES
local DEPTH = 1.3 -- studs before the eyes
local INNER = { 0.8, 1.02 } -- how far in their inner ends stand (shares of half the picture; the corners are nearer to the eye's rest)
local OUTSIDE = 0.75 -- where they come from: so much farther out
local GROWS = 0.34 -- of the whole: how long one piece takes to come
local FALLS = 11 -- studs a second, each second (they are small and near)
local FLIES = 0.75 -- seconds

local GREYS = { Color3.fromRGB(122, 120, 115), Color3.fromRGB(106, 105, 101), Color3.fromRGB(134, 131, 125), Color3.fromRGB(94, 93, 90) }

type Piece = {
	part: BasePart,
	angle: number, -- where on the rim
	inner: number, -- how far in its end stands
	after: number, -- from which share of `over` on it comes
	turn: CFrame,
	order: number, -- which of them is knocked out when
	size: Vector3,
	flies: number?, -- since when
	at: Vector3, -- where it is (the camera's own space)
	v: Vector3,
	spin: Vector3,
	loose: number, -- how far it has trembled out
}

export type Shell = {
	step: (camera: Camera, over: number, gone: number, dt: number) -> (),
	strike: () -> (),
	burst: () -> (),
	clear: () -> (),
	count: () -> number, -- how many stand on the rim (for a check)
}

function StoneShell.new(seed: number?): Shell
	local rng = Random.new(seed or 7)
	local pieces: { Piece } = {}
	local folder: Folder? = nil
	local tremble = 0
	local shown = false

	local function make()
		local f = Instance.new("Folder")
		f.Name = "TLK_StoneShell"
		f.Parent = Workspace
		folder = f
		table.clear(pieces)
		local order: { number } = {}
		for i = 1, PIECES do
			order[i] = i
		end
		for i = PIECES, 2, -1 do
			local j = rng:NextInteger(1, i)
			order[i], order[j] = order[j], order[i]
		end
		for i = 1, PIECES do
			-- (a wedge points inward with its thin end; every third is a block)
			local block = i % 3 == 0
			local p: BasePart = if block then Instance.new("Part") else Instance.new("WedgePart")
			p.Name = "Rim"
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			p.Material = Enum.Material.Slate
			p.Color = GREYS[i % #GREYS + 1]
			local size = Vector3.new(rng:NextNumber(0.42, 0.7), rng:NextNumber(0.2, 0.34), rng:NextNumber(0.55, 0.9))
			p.Size = size
			p.Parent = f
			pieces[i] = {
				part = p,
				angle = (i + rng:NextNumber(-0.3, 0.3)) / PIECES * 2 * math.pi,
				inner = rng:NextNumber(INNER[1], INNER[2]),
				after = rng:NextNumber(0, 1 - GROWS),
				turn = CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.35, 0.35), rng:NextNumber(-0.6, 0.6)),
				order = order[i],
				size = size,
				flies = nil,
				at = Vector3.zero,
				v = Vector3.zero,
				spin = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9)),
				loose = 0,
			}
		end
	end

	local function hide()
		if shown then
			shown = false
			local f = folder
			folder = nil
			table.clear(pieces)
			if f then
				f:Destroy()
			end
		end
	end

	local function throw(p: Piece, hard: number)
		p.flies = 0
		local out = Vector3.new(math.cos(p.angle), math.sin(p.angle), 0)
		p.v = out * hard * (0.6 + 0.8 * rng:NextNumber()) + Vector3.new(0, 0.4 * hard * rng:NextNumber(), -0.7 * hard * rng:NextNumber())
	end

	local shell = {} :: Shell

	function shell.step(camera: Camera, over: number, gone: number, dt: number)
		-- (all of them have flown, and it comes over them again: a new rim)
		local flown = #pieces > 0
		for _, p in pieces do
			if not p.flies or p.flies < FLIES then
				flown = false
				break
			end
		end
		if flown and gone < PIECES then
			hide()
		end
		local any = over > 0.03
		for _, p in pieces do
			if p.flies and p.flies < FLIES then
				any = true
				break
			end
		end
		if not any then
			hide()
			return
		end
		if not shown or not folder or not folder.Parent then
			hide()
			make()
			shown = true
		end
		tremble *= math.exp(-dt * 13)
		local view = camera.CFrame
		local size = camera.ViewportSize
		local high = math.tan(math.rad(camera.FieldOfView) / 2) * DEPTH
		local wide = high * size.X / math.max(1, size.Y)
		for _, p in pieces do
			local since = p.flies
			if since then
				-- knocked out: it falls away
				since += dt
				p.flies = since
				if since >= FLIES then
					p.part.CFrame = view * CFrame.new(0, 0, 30) -- (behind the eyes)
				else
					p.v += Vector3.new(0, -FALLS * dt, 0)
					p.at += p.v * dt
					p.turn *= CFrame.Angles(p.spin.X * dt, p.spin.Y * dt, p.spin.Z * dt)
					p.part.CFrame = view * CFrame.new(p.at) * p.turn
				end
				continue
			end
			if p.order <= gone then
				throw(p, 2.6)
				continue
			end
			local come = math.clamp((over - p.after) / GROWS, 0, 1)
			come = come * come * (3 - 2 * come)
			local c, s = math.cos(p.angle), math.sin(p.angle)
			-- (on the rim of a square with round corners: a circle would leave the corners bare)
			local r = 1 / math.max(1e-3, (math.abs(c) ^ 4 + math.abs(s) ^ 4) ^ 0.25)
			local far = r * (p.inner + OUTSIDE * (1 - come)) + p.loose
			local at = Vector3.new(c * wide * far, s * high * far, -DEPTH)
			-- its body lies outward from its inner end
			local out = Vector3.new(c * wide, s * high, 0).Unit
			at += out * p.size.Z * 0.42
			if tremble > 0.002 then
				at += Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), 0) * 0.03 * tremble
			end
			p.at = at
			-- (a wedge is thin at its -Z: that end looks inward)
			local lies = CFrame.lookAlong(Vector3.zero, -out, Vector3.zAxis) * p.turn
			p.part.CFrame = view * CFrame.new(at) * lies
		end
	end

	function shell.strike()
		tremble = 1
		for _, p in pieces do
			p.loose += 0.004 * rng:NextNumber()
		end
	end

	function shell.burst()
		for _, p in pieces do
			if not p.flies then
				-- (it turns in the camera's space from here on)
				p.turn = CFrame.lookAlong(Vector3.zero, -Vector3.new(math.cos(p.angle), math.sin(p.angle), 0), Vector3.zAxis) * p.turn
				throw(p, 5.5)
			end
		end
	end

	function shell.clear()
		hide()
	end

	function shell.count(): number
		local n = 0
		for _, p in pieces do
			if not p.flies then
				n += 1
			end
		end
		return n
	end

	return shell
end

return StoneShell

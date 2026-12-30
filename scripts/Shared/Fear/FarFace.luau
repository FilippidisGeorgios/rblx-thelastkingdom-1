--!strict
--[[
	Fear.FarFace (2026-12-30)
	The face at the end of a long passage: two white eyes and a crooked grin, in a dark where nothing else is to be seen. Sight ends
	at twenty studs below the ground (configs/LightZones), so what is meant to be seen farther off is drawn on this player's own
	screen, as far flames are (Client/Controllers/GlintController): it stands at its place on the wall, as large as it would be
	there, and whoever shows it must ask by a ray of his own whether something stands between.

	The same pieces as the face that lies IN a wall near by (Fear/WallFace.pieces), without the hollows: they are black on black.

	Location: ReplicatedStorage.Shared.Fear.FarFace (client only)
]]

local WallFace = require(script.Parent.WallFace)

local FarFace = {}

export type Far = {
	part: Part,
	gui: BillboardGui,
	frames: { Frame },
	kinds: { string },
	shown: boolean,
}

-- the sheet it is drawn on, in studs, and where the middle between the eyes lies on it
local WIDE, HIGH = 6, 8
local DOWN = 1.4

local COLOR: { [string]: Color3 } = {
	eye = Color3.fromRGB(255, 255, 255),
	pupil = Color3.fromRGB(0, 0, 0),
	tooth = Color3.fromRGB(206, 200, 180),
}
local ALL: WallFace.Look = { eyes = 1, grin = 1, gape = 1, gaze = Vector2.zero, pupil = 1 }

function FarFace.new(parent: Instance, screen: Instance): Far
	local part = Instance.new("Part")
	part.Name = "FarFace"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Parent = parent
	local gui = Instance.new("BillboardGui")
	gui.Name = "FarFace"
	gui.Adornee = part
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Size = UDim2.fromScale(WIDE, HIGH)
	gui.Enabled = false
	local frames: { Frame } = {}
	local kinds: { string } = {}
	for i, piece in WallFace.pieces(ALL) do
		local f = Instance.new("Frame")
		f.Name = piece.kind
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = COLOR[piece.kind] or Color3.new()
		f.BackgroundTransparency = 1
		f.Visible = false
		f.ZIndex = if piece.kind == "pupil" then 2 else 1
		if piece.kind ~= "tooth" then
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = f
		end
		f.Parent = gui
		frames[i], kinds[i] = f, piece.kind
	end
	gui.Parent = screen
	return { part = part, gui = gui, frames = frames, kinds = kinds, shown = false }
end

-- At this place of a wall (between the eyes).
function FarFace.at(far: Far, at: Vector3)
	far.part.Position = at
end

--[[
	`tilt`: degrees the whole face is laid to one side; `much`: how much of it is there (0..1), for something that goes past.
]]
function FarFace.set(far: Far, look: WallFace.Look, tilt: number?, much: number?)
	local all = much or 1
	local a = math.rad(tilt or 0)
	local c, s = math.cos(a), math.sin(a)
	local any = false
	for i, piece in WallFace.pieces(look) do
		local f = far.frames[i]
		local drawn = COLOR[piece.kind] ~= nil and piece.show * all > 0.02
		f.Visible = drawn
		if drawn then
			any = true
			local spot = WallFace.SPOTS[piece.spot]
			-- (seen from the front: what is right for the face is right on the sheet too, WallFace says why)
			local x, y = spot.X + piece.off.X, spot.Y + piece.off.Y
			x, y = x * c - y * s, x * s + y * c
			f.Position = UDim2.fromScale(0.5 + x / WIDE, (DOWN - y) / HIGH)
			f.Size = UDim2.fromScale(piece.size.X / WIDE, piece.size.Y / HIGH)
			f.Rotation = -piece.turn - (tilt or 0)
			f.BackgroundTransparency = 1 - piece.show * all
		end
	end
	far.shown = any
	far.gui.Enabled = any
	-- (the middle of the sheet lies under the middle between the eyes)
	far.gui.StudsOffsetWorldSpace = Vector3.new(0, DOWN - HIGH / 2, 0)
end

function FarFace.hide(far: Far)
	far.shown = false
	far.gui.Enabled = false
end

return FarFace

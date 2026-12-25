--!strict
--[[
	Trial task: `read`
	A parchment on a table that glows a little, so the eye finds it. Take it up
	and it opens as a page on the player's screen; the task is done the first
	time anyone does. It can be read again whenever (the prompt stays).

	The sheet is modelled (tools/DressVault: `ServerStorage.Assets.Props.Letter`): parchment half unrolled, lines of ink, a
	broken seal. Without it a plain roll is built of parts.

	Papyrus and parchment are the game's one language for "this is something
	somebody wrote" (docs/systems/AreaPlan.md): recipes, letters, burial rolls.
	This verb is where the Story's text reaches the player without a cutscene.

	Params (configs/Trials):
	  at      dotted path of the scenery the scroll lies on (it sits on its top)
	  title   the page's heading
	  sign    who wrote it
	  recipe  true: the lines are the chamber's rolled recipe (Trial.Recipe)
	  lines   otherwise: the page's lines, as written

	Place: Forgotten Lands ONLY (Server/World/Trial).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Recipe = require(script.Parent.Recipe)
local Util = require(script.Parent.Util)
local PropModels = require(script.Parent.Parent.Parent.Domain.PropModels)

local Read = {}

local PAPER = Color3.fromRGB(226, 198, 132) -- papyrus yellow (2026-11-02)
local WAX = Color3.fromRGB(122, 36, 38)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A scroll lying on a surface: a rolled sheet, a ribbon of wax, a curl at one end.
local function buildScroll(parent: Instance, at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Papyrus"
	model.Parent = parent

	local roll = part(model, "Roll", Vector3.new(2.4, 0.5, 0.5), at * CFrame.new(0, 0.3, 0), PAPER, Enum.Material.Fabric)
	roll.Shape = Enum.PartType.Cylinder
	-- A cylinder's axis is its local X: the roll lies along X as built.
	local sheet = part(model, "Sheet", Vector3.new(1.1, 0.04, 0.9), at * CFrame.new(1.7, 0.08, 0.1) * CFrame.Angles(0, math.rad(8), 0), PAPER, Enum.Material.Fabric)
	sheet.Color = PAPER:Lerp(Color3.new(1, 1, 1), 0.1)
	part(model, "Seal", Vector3.new(0.34, 0.12, 0.34), at * CFrame.new(-0.2, 0.58, 0), WAX, Enum.Material.SmoothPlastic).Shape = Enum.PartType.Cylinder
	model.PrimaryPart = roll
	return model
end

-- The modelled sheet, read from its -Z side; nil when the place has none.
local function layLetter(parent: Instance, at: CFrame, scale: number): Model?
	local assets = ServerStorage:FindFirstChild("Assets")
	local store = assets and assets:FindFirstChild("Props")
	local kept = store and store:FindFirstChild("Letter")
	if not (kept and kept:IsA("Model")) then
		return nil
	end
	local model = kept:Clone()
	model.Name = "Papyrus"
	model:ScaleTo(scale)
	model:PivotTo(at)
	model.Parent = parent
	return model
end

-- WHERE ON A TABLE. The sheet needs a hand and a half of bare board. The middle is tried first, then further out; a thing
-- that stands on the table (a candle, a counter, a roll) turns a place down, and something thin that the sheet would lie on
-- (a map, a cloth) lifts it. When no place is bare, the least crowded one is taken.
local SHEET = Vector3.new(1.55, 0, 1.8)
local THIN = 0.13

local function bareSpot(scenery: Instance, cf: CFrame, size: Vector3, yaw: number, scale: number): CFrame
	local above = cf.Position.Y + size.Y / 2
	local flat = CFrame.new(cf.Position.X, above, cf.Position.Z) * cf.Rotation
	if math.abs(cf.UpVector.Y) < 0.99 then
		flat = CFrame.new(cf.Position.X, above, cf.Position.Z)
	end
	local turn = CFrame.Angles(0, math.rad(yaw), 0)
	local wide = SHEET * scale
	local roomX, roomZ = math.max(size.X / 2 - wide.Magnitude / 2, 0), math.max(size.Z / 2 - wide.Magnitude / 2, 0)
	local best, bestScore = flat * turn, math.huge
	for _, x in { 0, 0.5, -0.5, 1, -1 } do
		for _, z in { 0, 0.6, -0.6, 1, -1 } do
			local at = flat * CFrame.new(x * roomX, 0, z * roomZ) * turn
			local lift, score = 0, math.abs(x) + math.abs(z)
			for _, p in workspace:GetPartBoundsInBox(at * CFrame.new(0, 0.32, 0), Vector3.new(wide.X, 0.6, wide.Z)) do
				-- how tall it stands however it is turned
				local tall = math.abs(p.CFrame.UpVector.Y) * p.Size.Y + math.abs(p.CFrame.RightVector.Y) * p.Size.X + math.abs(p.CFrame.LookVector.Y) * p.Size.Z
				local head = p.Position.Y + tall / 2 - above
				if head <= 0.03 or p.Transparency >= 1 then
					continue -- the table itself, the floor
				elseif head <= THIN + 0.06 and tall <= THIN and p.Size.X * p.Size.Z > wide.X * wide.Z then
					lift = math.max(lift, head)
				elseif not (p:IsDescendantOf(scenery) and tall > 1.5) and tall < 6 then
					score += 4
				end
			end
			if score < bestScore then
				best, bestScore = at + Vector3.new(0, lift, 0), score
			end
		end
	end
	return best
end

local glow = PropModels.glow

--[[
	Lays a parchment on the scenery at `path` and makes it readable: it sits on the
	top of whatever it lies on (a table's own `Top`, not the candle that stands on it), glows softly, and opens as a page on the screen of
	whoever takes it up. `onRead(player)` runs each time. Returns the prompt, or nil
	(after warning) when there is nothing at `path`. Shared by `read` (one page) and
	`letters` (several). `spot` may name where on the top it lies and how it is turned (`top`, `yaw` in degrees), for a
	table that also carries something else to take: two prompts on E a hand apart flicker between each other. `cut` is for
	words that are cut into the thing itself (a board, a bench): nothing is laid on it, only the prompt.
]]
function Read.place(ctx: any, path: string, title: string?, sign: string?, lines: () -> { string }, onRead: (Player) -> (), spot: { top: Vector3?, yaw: number?, cut: boolean? }?): ProximityPrompt?
	local documentEvent = Net.getEvent("DocumentEvent")
	local scenery = Util.find(path)
	if not scenery then
		ctx.warn("read: nothing at " .. tostring(path))
		return nil
	end
	local cf, size
	local board = scenery:FindFirstChild("Top")
	if scenery:IsA("Model") and not (board and board:IsA("BasePart")) then
		cf, size = scenery:GetBoundingBox()
	else
		local p = (if scenery:IsA("Model") then board else scenery) :: BasePart
		cf, size = p.CFrame, p.Size
	end
	local scale = if size.Z < 2 then 0.68 else 0.8
	local yaw = (spot and spot.yaw) or 22
	local top = (spot and spot.top) or Vector3.new(cf.Position.X, cf.Position.Y + size.Y / 2, cf.Position.Z)
	local lie = CFrame.new(top) * CFrame.Angles(0, math.rad(yaw), 0)
	local vault = board and scenery:GetAttribute("Dressed") -- a table of the vaults (tools/DressVault)
	if not spot and not vault and size.X > 2.4 and size.Z > 2 then
		lie = bareSpot(scenery, cf, size, yaw, scale)
		top = lie.Position
	end
	if vault and not spot then
		-- a small table of the vaults: a candle in one back corner, the sheet beside it, square to whoever sits there
		lie = cf * CFrame.new(math.min(0.26, size.X * 0.1), size.Y / 2, -0.04) * CFrame.Angles(0, math.rad(5), 0)
		top = lie.Position
	end
	if not (spot and spot.cut) then
		glow(layLetter(ctx.folder, lie, scale) or buildScroll(ctx.folder, lie))
	end

	local prompt = Util.prompt(ctx.folder, top + Vector3.new(0, 1.4, 0), "ReadPrompt", "Read", title or "Parchment", 0.4, 11)
	prompt.Triggered:Connect(function(player: Player)
		documentEvent:FireClient(player, {
			kind = "open",
			title = title,
			sign = sign,
			lines = lines(),
			style = if ctx.trial then ctx.trial.pageStyle else nil, -- "dark": the catacombs' stained pages
		})
		onRead(player)
	end)
	return prompt
end

function Read.create(ctx: any, def: any)
	local done = false

	local function linesFor(): { string }
		if def.recipe then
			return Recipe.lines(ctx.shared, ctx.trial.recipe)
		end
		return def.lines or {}
	end

	return {
		start = function()
			Read.place(ctx, def.at, def.title, def.sign, linesFor, function()
				if not done then
					done = true
					ctx.done()
				end
			end)
		end,

		-- The scroll stays on its table and stays readable after the task is done.
		stop = function() end,

		progress = function(): (number, number)
			return if done then 1 else 0, 1
		end,
	}
end

return Read

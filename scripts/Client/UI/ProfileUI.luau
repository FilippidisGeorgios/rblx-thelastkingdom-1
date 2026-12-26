--!strict
--[[
	ProfileUI
	The player's own page: a window of dark steel with four pages, their names in one straight row at the top
	(docs/systems/ProfilePass.md, the developer's words of 2026-12-26):

	  Profile info   who they are, their level and its prizes, Renown, Might, the charm, the title (ProfilePages/InfoPage)
	  Battle pass    the season and its road (ProfilePages/PassPage)
	  Equipment      the weapons and their looks (ProfilePages/EquipmentPage)
	  Statistics     what they have done (ProfilePages/StatsPage)

	Presentation only. The server builds the whole page (Server/Domain/PlayerCard) and sends it when it is asked for and
	again after every change; a press here is a request (ProfileController sends it), and the page is drawn anew from the
	answer. What is open, pressed and scrolled is kept between two drawings.

	SIZE: the window is laid out at one size (at most 1040 x 650) and drawn larger or smaller as a whole, so its letters and
	squares keep their proportions; on a phone it is given less room, not smaller letters, and its pages scroll.

	Location: StarterPlayer.StarterPlayerScripts.Client.UI.ProfileUI
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)
local Components = require(script.Parent.Components)
local Pages = script.Parent.ProfilePages
local Kit = require(Pages.Kit)

local ProfileUI = {}

export type Actions = {
	wearSkin: (skinId: string) -> (),
	wearTitle: (title: string) -> (),
	claimPrize: (level: number) -> (),
	claimPass: (step: number) -> (),
}

type Tab = { id: string, name: string, draw: (parent: Frame, ctx: Kit.Context) -> () }

local TABS: { Tab } = {
	{ id = "info", name = "Profile info", draw = require(Pages.InfoPage).draw },
	{ id = "pass", name = "Battle pass", draw = require(Pages.PassPage).draw },
	{ id = "equipment", name = "Equipment", draw = require(Pages.EquipmentPage).draw },
	{ id = "stats", name = "Statistics", draw = require(Pages.StatsPage).draw },
}

local FULL = Vector2.new(1040, 650)
local PAD = 18
local SCALE_LEAST, SCALE_MOST = 0.7, 1.35
local TOUCH = 42 -- pixels on the screen: what a thumb needs

local screen: ScreenGui? = nil
local window: Frame? = nil
local scale: UIScale? = nil
local bar: Frame? = nil
local body: Frame? = nil
local actions: Actions? = nil

local current = "info"
local card: any = nil
local inHub = false
local face: string? = nil
local notice: string? = nil
local state: { [string]: any } = {}
local keep: { [string]: Vector2 } = {}
local room = 0 -- how high a page may be, at the window's own scale

local drawBody: () -> ()

--============================================================================
-- The row of names
--============================================================================

-- How many things wait behind a name: a prize of the levels, a step of the pass.
local function waitingOn(id: string): number
	if not card then
		return 0
	end
	if id == "pass" then
		return card.pass.waiting
	elseif id == "info" then
		local n = 0
		for _, stop in card.road do
			if stop.reached and not stop.claimed then
				n += 1
			end
		end
		return n
	end
	return 0
end

local function drawBar()
	local parent = bar
	if not parent then
		return
	end
	Kit.clear(parent)
	local height = parent.Size.Y.Offset
	-- (the way out stands at the end of the row)
	local names = Kit.holder(parent, UDim2.new(1, -(height + 10), 1, 0), { Name = "Names" })
	Kit.row(names, 8)
	for i, tab in TABS do
		local chosen = tab.id == current
		local b = Kit.square(names, height, i, false, function()
			if current ~= tab.id then
				current = tab.id
				drawBar()
				drawBody()
			end
		end)
		b.Name = tab.id
		b.Size = UDim2.new(1 / #TABS, -math.ceil(8 * (#TABS - 1) / #TABS), 1, 0)
		local steel = b:FindFirstChild("Steel")
		if steel and steel:IsA("ImageLabel") and not chosen then
			steel.ImageColor3 = Color3.fromRGB(120, 120, 124)
		end
		Kit.words(b, tab.name, Kit.Text.Strong, {
			Role = Theme.Role.Heading,
			Align = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Colour = if chosen then Kit.Colour.Words else Kit.Colour.Quiet,
		})
		if chosen then
			local line = Instance.new("Frame")
			line.Name = "Chosen"
			line.BorderSizePixel = 0
			line.BackgroundColor3 = Kit.Colour.Gold
			line.AnchorPoint = Vector2.new(0.5, 1)
			line.Position = UDim2.new(0.5, 0, 1, -3)
			line.Size = UDim2.new(1, -24, 0, 3)
			line.Parent = b
		end
		local waits = waitingOn(tab.id)
		if waits > 0 then
			local dot = Instance.new("Frame")
			dot.Name = "Waiting"
			dot.BorderSizePixel = 0
			dot.BackgroundColor3 = Kit.Colour.Gold
			dot.AnchorPoint = Vector2.new(1, 0.5)
			dot.Position = UDim2.new(1, -10, 0.5, 0)
			dot.Size = UDim2.fromOffset(24, 24)
			dot.Parent = b
			Theme.corner(dot, UDim.new(1, 0))
			Kit.words(dot, tostring(waits), Kit.Text.Small, {
				Role = Theme.Role.Heading,
				Align = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				Colour = Color3.fromRGB(26, 20, 10),
			})
		end
	end
	local out = Components.closeButton(parent, function()
		ProfileUI.close()
	end)
	out.AnchorPoint = Vector2.new(1, 0)
	out.Position = UDim2.fromScale(1, 0)
	out.Size = UDim2.fromOffset(height, height)
end

--============================================================================
-- The page under it
--============================================================================
function drawBody()
	local parent = body
	if not parent then
		return
	end
	Kit.clear(parent)
	if not card then
		Kit.words(parent, notice or "Turning the page...", Kit.Text.Body, {
			Colour = Kit.Colour.Quiet,
			Align = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
		})
		return
	end
	local act = actions
	if not act then
		return
	end
	for _, tab in TABS do
		if tab.id == current then
			tab.draw(parent, {
				card = card,
				hub = inHub,
				face = face,
				height = room,
				state = state,
				keep = keep,
				redraw = drawBody,
				act = act,
			})
		end
	end
end

--============================================================================
-- The window
--============================================================================

-- Fits the window to the screen: larger or smaller as a whole, and with less room in it when the screen is small.
local function fit()
	local gui, frame, s, top, under = screen, window, scale, bar, body
	if not (gui and frame and s and top and under) then
		return
	end
	local whole = gui.AbsoluteSize
	if whole.X < 10 or whole.Y < 10 then
		return
	end
	local k = math.clamp(whole.Y * 0.94 / FULL.Y, SCALE_LEAST, SCALE_MOST)
	k = math.min(k, whole.X * 0.96 / 860) -- never narrower than its pages can stand
	local size = Vector2.new(math.min(FULL.X, whole.X * 0.96 / k), math.min(FULL.Y, whole.Y * 0.96 / k))
	local height = math.max(48, math.ceil(TOUCH / k))
	room = math.floor(size.Y) - PAD * 2 - height - 14
	s.Scale = k
	frame.Size = UDim2.fromOffset(math.floor(size.X), math.floor(size.Y))
	top.Size = UDim2.new(1, 0, 0, height)
	under.Position = UDim2.fromOffset(0, height + 14)
	under.Size = UDim2.new(1, 0, 1, -(height + 14))
	if frame.Visible then
		drawBar()
	end
end

local function build(parent: ScreenGui)
	local frame = Instance.new("Frame")
	frame.Name = "ProfilePanel"
	frame.BackgroundTransparency = 1
	frame.Active = true -- a press on the page is not a press on the world behind it
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Visible = false
	frame.Parent = parent
	Theme.steelPage(frame)

	local inside = Kit.holder(frame, UDim2.new(1, -PAD * 2, 1, -PAD * 2), { Position = UDim2.fromOffset(PAD, PAD), Name = "Inside" })
	bar = Kit.holder(inside, UDim2.new(1, 0, 0, 48), { Name = "Bar" })
	body = Kit.holder(inside, UDim2.new(1, 0, 1, -62), { Position = UDim2.fromOffset(0, 62), Name = "Body" })

	local s = Instance.new("UIScale")
	s.Parent = frame
	scale = s
	window = frame
	fit()
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
end

--============================================================================
-- API
--============================================================================

-- Builds the window, unseen. `act` is what a press asks for (Controllers/ProfileController).
function ProfileUI.mount(act: Actions)
	actions = act
	local gui = Instance.new("ScreenGui")
	gui.Name = "ProfileUI"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- clear of Roblox's own row at the top, and of a phone's notch
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = gui
	build(gui)
	task.spawn(function()
		local ok, image = pcall(function()
			return Players:GetUserThumbnailAsync(Players.LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		if ok then
			face = image
		end
	end)
end

-- What the server answered: a card to draw, or "not yet".
function ProfileUI.setPayload(payload: any)
	if payload.kind == "card" and typeof(payload.card) == "table" then
		card = payload.card
		inHub = payload.hub == true
		notice = nil
	elseif not card then
		notice = "Your page is not ready yet. Try again in a moment."
	end
	if ProfileUI.isOpen() then
		drawBar()
		drawBody()
	end
end

-- Opens the window, on `page` when it is named ("info", "pass", "equipment", "stats").
function ProfileUI.open(page: string?)
	local frame, s = window, scale
	if not (frame and s) then
		return
	end
	if page then
		current = page
	end
	frame.Visible = true
	fit()
	drawBody()
	local k = s.Scale
	s.Scale = k * 0.95
	TweenService:Create(s, Theme.Motion.Enter, { Scale = k }):Play()
end

function ProfileUI.close()
	local frame = window
	if not frame then
		return
	end
	frame.Visible = false
	-- nothing is left turning or drawn behind the closed window
	if bar and body then
		Kit.clear(bar)
		Kit.clear(body)
	end
end

function ProfileUI.isOpen(): boolean
	return window ~= nil and window.Visible
end

return ProfileUI

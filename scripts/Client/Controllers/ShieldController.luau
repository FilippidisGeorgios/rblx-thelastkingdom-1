--!strict
--[[
	ShieldController
	The client half of the shield (configs/Shield, World/ShieldService): it turns the keys into asks and answers a blow on it.

	  THE GUARD   held: the right mouse button, a gamepad's left trigger, or on a phone the shield's own button (a picture and
	              no word, beside the one that strikes). Your own cut lowers it for a moment and it comes up again by itself,
	              for as long as the button is held.
	  F           puts the shield on the back, or takes it on the arm again. The same stands as a line at the bottom while the
	              mouse is free (ViewController.chip).
	  A BLOW      on anybody's shield is heard where it lands (iron, and the wood under it); on your own the eyes are jolted.

	It only asks: whether the shield is up, and what it takes of a blow, is the server's.

	Place: client (boots in both places; active only in the Forgotten Lands).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Client = script.Parent.Parent
local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(ReplicatedStorage.Shared.Constants)
local IconButton = require(Client.UI.IconButton)
local Rumble = require(Client.UI.Rumble)
local AudioController = require(script.Parent.AudioController)
local CombatController = require(script.Parent.CombatController)
local ViewController = require(script.Parent.ViewController)

local ShieldController = {}

ShieldController.Name = "ShieldController"

local ASK_AGAIN = 0.3 -- seconds between two asks while the button is held and the shield is still down

local player = Players.LocalPlayer

function ShieldController.Init() end

function ShieldController.Start()
	-- stand down anywhere that is definitely not the Forgotten Lands (an unpublished local place reports PlaceId 0)
	if game.PlaceId ~= 0 and game.PlaceId ~= Constants.PlaceIds.ForgottenLands then
		return
	end
	local cfg = Config.get("Shield")
	local request = Net.getEvent("RequestShield")

	local held = false -- the button is down
	local asked = false -- what the server was last asked for
	local askedAt = -math.huge

	local function mine(name: string): any
		local character = player.Character
		return character and character:GetAttribute(name)
	end

	local function wanted(): boolean
		if not held or ViewController.isFree() or mine("Shield") ~= "arm" then
			return false
		end
		return os.clock() - CombatController.swungAt() > cfg.SwingLowers
	end

	RunService.Heartbeat:Connect(function()
		local want = wanted()
		local now = os.clock()
		if want ~= asked then
			asked = want
			askedAt = now
			request:FireServer({ action = "guard", on = want })
		elseif want and mine("Guarding") ~= true and now - askedAt > ASK_AGAIN then
			-- it was refused, or something lowered it (a roll, a broken guard): still held, so ask again
			askedAt = now
			request:FireServer({ action = "guard", on = true })
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
			-- (a right click on a panel is not a guard)
			held = not processed
		elseif not processed and input.KeyCode == Enum.KeyCode[cfg.Keys.Stow] then
			request:FireServer({ action = "take" })
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
			held = false
		end
	end)
	-- a window that loses the mouse never hears the button come up
	UserInputService.WindowFocusReleased:Connect(function()
		held = false
	end)

	ViewController.chip("shield", function(): string?
		local where = mine("Shield")
		if where == "arm" then
			return "Put the shield on your back"
		elseif where == "back" then
			return "Take the shield on your arm"
		end
		return nil
	end, function()
		request:FireServer({ action = "take" })
	end)

	-- a blow on a shield, anybody's
	local function watch(character: Model)
		local last = character:GetAttribute("ShieldHit")
		character:GetAttributeChangedSignal("ShieldHit"):Connect(function()
			local hits = character:GetAttribute("ShieldHit")
			if hits == last then
				return
			end
			last = hits
			local at = character:FindFirstChild("LeftLowerArm") or character:FindFirstChild("HumanoidRootPart")
			if at and at:IsA("BasePart") then
				AudioController.at("ShieldIron", at)
				AudioController.at("ShieldWood", at)
			end
		end)
	end
	local function onPlayer(who: Player)
		who.CharacterAdded:Connect(watch)
		if who.Character then
			watch(who.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, who in Players:GetPlayers() do
		onPlayer(who)
	end

	-- your own: the eyes feel it
	Net.getEvent("ShieldEvent").OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local hard = if payload.kind == "broken" then 2.2 else 1
		-- (degrees: until 2026-12-30 they were turned into radians first, and a blow on your own shield moved nothing)
		ViewController.jolt(1.3 * hard, (if math.random() < 0.5 then 1 else -1) * hard)
		Rumble.play("shield", math.min(1, 0.7 * hard))
		ViewController.kick(Vector3.new(0.03, -0.02, 0.09) * hard, 0.09)
	end)

	-- a phone: hold it to raise the shield
	if UserInputService.TouchEnabled then
		local gui = Instance.new("ScreenGui")
		gui.Name = "ShieldButton"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 6
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.Parent = player:WaitForChild("PlayerGui")
		local handle = IconButton.create({
			Name = "Shield",
			Parent = gui,
			Icon = "shield",
			IconSize = 36,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -214 - 74, 1, -214),
			Size = UDim2.fromOffset(62, 62),
		})
		handle.button.MouseButton1Down:Connect(function()
			if mine("Shield") == "back" then
				request:FireServer({ action = "take" })
			end
			held = true
		end)
		local function let()
			held = false
		end
		handle.button.MouseButton1Up:Connect(let)
		handle.button.MouseLeave:Connect(let)
		task.spawn(function()
			while true do
				gui.Enabled = mine("Shield") ~= nil
				handle.setActive(mine("Guarding") == true)
				task.wait(0.2)
			end
		end)
	end
end

return ShieldController

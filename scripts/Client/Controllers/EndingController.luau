--!strict
--[[
	EndingController
	Closes the screen on the end of the run when the server sends it (`EndingEvent`, from Trial/Exit when
	the whole party has gone up and stands in the light, or from RunSettlement when the party is lost). The Hub never
	sends one, so there it does nothing. `release` in the payload: the party could not be moved, the dark lifts.

	Place: client (boots in both places; active only where the server sends).
	Phase: Trials.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local EndingUi = require(script.Parent.Parent.UI.EndingUi)

local EndingController = {}

EndingController.Name = "EndingController"

local playing: EndingUi.Handle? = nil

function EndingController.Init() end

function EndingController.Start()
	Net.getEvent("EndingEvent").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		if payload.release == true then
			local shown = playing
			playing = nil
			if shown then
				shown.release()
			end
			return
		end
		if playing then
			return
		end
		playing = EndingUi.play({
			choose = if typeof(payload.choose) == "number" then payload.choose else nil,
			onChoose = function(ride: boolean)
				Net.getEvent("RequestPlayAgain"):FireServer(ride)
			end,
			title = if typeof(payload.title) == "string" then payload.title else nil,
			subtitle = if typeof(payload.subtitle) == "string" then payload.subtitle else nil,
			lines = if typeof(payload.lines) == "table" then payload.lines else nil,
			ledgerTitle = if typeof(payload.ledgerTitle) == "string" then payload.ledgerTitle else nil,
			ledger = if typeof(payload.ledger) == "table" then payload.ledger else nil,
			mvp = if typeof(payload.mvp) == "table" then payload.mvp else nil, -- the roll of honour of a won run
			footer = if typeof(payload.footer) == "string" then payload.footer else nil,
		})
	end)
end

return EndingController

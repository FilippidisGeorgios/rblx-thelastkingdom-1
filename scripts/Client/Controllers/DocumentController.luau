--!strict
--[[
	DocumentController
	Opens a page on this player's screen when the server sends one (`DocumentEvent`): a letter, a roll, a picture found, or
	the map of the Catacombs on its pier (`kind = "picture"`: a whole sheet, no words of ours).

	The UI is built on the first page, so a place that never sends one builds nothing.

	Place: client (boots in both places; active only where the server sends).
	Phase: Trials.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DocumentUi = require(script.Parent.Parent.UI.DocumentUi)

local DocumentController = {}

DocumentController.Name = "DocumentController"

local ui: DocumentUi.Handle? = nil
local readTitle: string? = nil -- what the page that is open, or was last, is called (a picture without words: "")

local function handle(): DocumentUi.Handle
	local have = ui
	if not have then
		have = DocumentUi.create()
		ui = have
	end
	return have :: DocumentUi.Handle
end

local function str(v: any): string?
	return if typeof(v) == "string" then v else nil
end

function DocumentController.Init() end

-- Opens a page from this client's own code (the album's pictures).
function DocumentController.open(page: DocumentUi.Page)
	readTitle = page.title
	handle().open(page)
end

-- What is being read just now, by its title; nil: nothing is open.
function DocumentController.reading(): string?
	local have = ui
	return if have and have.isOpen() then readTitle or "" else nil
end

-- The sheet that is open just now; nil: none.
function DocumentController.sheet(): GuiObject?
	local have = ui
	return if have and have.isOpen() then have.sheet else nil
end

function DocumentController.Start()
	-- the sheet is there before the first page is taken up
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ DocumentUi.PAPYRUS })
		end)
	end)
	Net.getEvent("DocumentEvent").OnClientEvent:Connect(function(payload)
		if typeof(payload) ~= "table" then
			return
		end
		if payload.kind == "open" then
			readTitle = str(payload.title)
			handle().open({
				title = str(payload.title),
				sign = str(payload.sign),
				lines = if typeof(payload.lines) == "table" then payload.lines else {},
				picture = str(payload.picture),
				pictureAspect = if typeof(payload.pictureAspect) == "number" then payload.pictureAspect else nil,
			})
		elseif payload.kind == "picture" and typeof(payload.image) == "string" then
			readTitle = ""
			handle().show(payload.image, if typeof(payload.aspect) == "number" then payload.aspect else 4 / 3)
		end
	end)
end

return DocumentController

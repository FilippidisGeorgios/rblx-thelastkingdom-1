--!strict
--[[
	Held (2026-12-31)
	Is a body held by something, so that its hands and feet are not its own just now? A stone in the Great Pit, whoever hangs on a
	hook or in somebody's hands, whoever sits in the miners' cart. Such a body neither strikes nor draws a bow nor dashes: the
	server refuses it, and the player's own screen does not begin it.

	    Held.is(character)

	Location: ReplicatedStorage.Shared.Util.Held (asked by both sides).
]]

local Held = {}

local WORDS = { "Stone", "Caught", "Rides" }

function Held.is(character: Instance?): boolean
	if character then
		for _, word in WORDS do
			if character:GetAttribute(word) ~= nil then
				return true
			end
		end
	end
	return false
end

return Held

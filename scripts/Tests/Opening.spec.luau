--!strict
--[[
	Opening.spec
	The film of the first join: who sees it, how often it may be begun, and that its pictures follow one another without a
	hole. (Its look is judged by eye; what can be counted is counted here.)

	Location: TestService.Tests.Opening.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Opening = require(ServerScriptService.Server.Domain.Opening)
local ProfileSchema = require(ServerScriptService.Server.Domain.ProfileSchema)
local Film: any = require(ReplicatedStorage.Config.Opening)

return function(t: any)
	t.test("a new player sees it once: not again after its end", function()
		local record = Opening.new()
		assert(Opening.shouldPlay(record, 3), "new: it plays")
		Opening.begin(record)
		assert(Opening.shouldPlay(record, 3), "broken off: it plays again next time")
		Opening.finish(record, 1000)
		assert(not Opening.shouldPlay(record, 3), "seen: never again")
	end)

	t.test("it is not begun more often than allowed, and nobody without a record sees it", function()
		local record = Opening.new()
		for _ = 1, 3 do
			assert(Opening.shouldPlay(record, 3), "still allowed")
			Opening.begin(record)
		end
		assert(not Opening.shouldPlay(record, 3), "three tries are enough")
		assert(not Opening.shouldPlay(nil, 3), "no record (the profile did not load): straight into the game")
	end)

	t.test("whoever played before the film was made is not a new player", function()
		local old: any = ProfileSchema.default()
		old.version = 6
		old.opening = nil
		old.level = 1
		assert(not Opening.shouldPlay(ProfileSchema.migrate(old).opening, 3), "a v6 profile")
		assert(Opening.shouldPlay(ProfileSchema.migrate(ProfileSchema.default()).opening, 3), "a new profile, loaded again")
	end)

	t.test("the pictures follow one another without a hole, and the whole is 20 to 40 seconds", function()
		local at = 0
		for _, shot in Film.Shots do
			assert(math.abs(shot.at - at) < 1e-6, shot.name .. " begins where the one before ends")
			assert(shot.to > shot.at and Film.Light[shot.light], shot.name .. " has a length and a light")
			at = shot.to
		end
		assert(Film.Home.at >= at and Film.Home.to == Film.Seconds, "the lobby is the last picture")
		assert(Film.Seconds >= 20 and Film.Seconds <= 40, "20 to 40 seconds")
		assert(Film.AfterLoading == 2, "two seconds after loading")
	end)

	t.test("nobody speaks over themselves, and every line ends before the film does", function()
		local free = 0
		for _, line in Film.Voice.Lines do
			assert(line.at >= free, "\"" .. line.text .. "\" begins after the line before")
			free = line.at + line.seconds
		end
		assert(free <= Film.Seconds, "the last line fits")
	end)
end

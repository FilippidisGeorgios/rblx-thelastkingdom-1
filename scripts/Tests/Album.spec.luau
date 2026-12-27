--!strict
--[[
	Album.spec
	The old pictures: found in the order of the story, for good, two in a run; a chapter's scene opens when it is whole.

	Location: TestService.Tests.Album.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Album = require(ServerScriptService.Server.Domain.Album)
local cfg: any = require(ReplicatedStorage.Config.Album)
local film: any = require(ReplicatedStorage.Config.AlbumFilm)

return function(t: any)
	t.test("twelve pictures in four chapters, and each has a scene of its own", function()
		local order = Album.order(cfg)
		assert(#order == 12 and #cfg.Chapters == 4)
		for _, id in order do
			local p = cfg.Pictures[id]
			assert(p and #p.line > 0 and #p.line <= 40, id .. ": one short line")
			assert(string.find(p.image, "^rbxassetid://%d+$"), id .. ": no print")
			assert(film.Pictures[id], id .. ": no scene")
		end
	end)

	t.test("two places in a run, one of the first areas and one of the later", function()
		local places = Album.deal({}, cfg, function()
			return 1
		end)
		assert(#places == 2 and cfg.PerRun == 2)
		assert(places[1].area < places[2].area)
	end)

	t.test("they are found in the order of the story, and stay found", function()
		local profile: { [string]: any } = {}
		local first = Album.take(profile, cfg, 10)
		local second = Album.take(profile, cfg, 11)
		local order = Album.order(cfg)
		assert(first and second)
		assert(first.id == order[1] and second.id == order[2])
		assert(second.number == 2 and second.total == 12 and second.chapter == nil)
		assert(Album.count(profile, cfg) == 2 and Album.next(profile, cfg) == order[3])
	end)

	t.test("the third one makes the first chapter whole, and only its scene opens", function()
		local profile: { [string]: any } = {}
		local last: any
		for i = 1, 3 do
			assert(not Album.mayWatch(profile, cfg, cfg.Chapters[1].id))
			last = Album.take(profile, cfg, i)
		end
		assert(last.chapter == cfg.Chapters[1].name)
		assert(Album.mayWatch(profile, cfg, cfg.Chapters[1].id))
		assert(not Album.mayWatch(profile, cfg, cfg.Chapters[2].id) and not Album.mayWatch(profile, cfg, Album.ALL))
	end)

	t.test("a full album opens the whole story, and lays no more pictures in the castle", function()
		local profile: { [string]: any } = {}
		for i = 1, 11 do
			Album.take(profile, cfg, i)
		end
		assert(#Album.deal(profile, cfg, function()
			return 1
		end) == 1, "one is left: one place")
		local last = Album.take(profile, cfg, 12)
		assert(last and last.whole and Album.mayWatch(profile, cfg, Album.ALL))
		assert(Album.take(profile, cfg, 13) == nil)
		assert(#Album.deal(profile, cfg, function()
			return 1
		end) == 0)
	end)

	t.test("a picture not found gives nothing away", function()
		local profile: { [string]: any } = {}
		Album.take(profile, cfg, 1)
		local view = Album.view(profile, cfg)
		assert(view.found == 1 and view.total == 12 and not view.whole)
		assert(view.chapters[1].pictures[1].found and #view.chapters[1].pictures[1].line > 0)
		local other = view.chapters[1].pictures[2]
		assert(not other.found and other.line == "" and other.image == "" and other.name == "")
	end)

	t.test("what was watched is remembered with its first day", function()
		local profile: { [string]: any } = {}
		for i = 1, 3 do
			Album.take(profile, cfg, i)
		end
		Album.watched(profile, cfg.Chapters[1].id, 50)
		Album.watched(profile, cfg.Chapters[1].id, 60)
		assert(profile.album.seen[cfg.Chapters[1].id] == 50)
		assert(Album.view(profile, cfg).chapters[1].seen)
	end)
end

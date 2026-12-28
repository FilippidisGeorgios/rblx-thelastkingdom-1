--!strict
--[[
	Film.spec
	The films of the album (configs/AlbumFilm, Shared/Album/Scene, Shared/Film): every picture is a whole little film. What it is made of
	is there, nothing is told after its end, and each has its music.

	Location: TestService.Tests.Film.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local film: any = require(ReplicatedStorage.Config.AlbumFilm)
local Lens = require(ReplicatedStorage.Shared.Film.Lens)
local Scene = require(ReplicatedStorage.Shared.Album.Scene)

return function(t: any)
	t.test("every picture has shots that follow one another, to its own end", function()
		for id, pic in film.Pictures do
			local last = 0
			assert(#pic.shots >= 3, id .. ": a film has more than two shots")
			for i, shot in pic.shots do
				assert(shot.to > last + 1.9, ("%s %d: too short, or out of order"):format(id, i))
				if i > 1 then
					assert(shot.keys and #shot.keys >= 2, ("%s %d: no way for the lens"):format(id, i))
				end
				assert(shot.light == nil or film.Light[shot.light], ("%s %d: no such light"):format(id, i))
				assert(shot.season == nil or film.Seasons[shot.season], ("%s %d: no such season"):format(id, i))
				if shot.black then
					local b = shot.black
					assert(i > 1 and #b == 3 and last + b[2] + b[3] < shot.to - 2, ("%s %d: black for too long"):format(id, i))
				end
				last = shot.to
			end
			assert(math.abs(last - pic.seconds) < 1e-6, id .. ": its length is not its last shot's end")
			assert(film.Sets[pic.set] and film.Light[pic.light] and pic.cam, id)
			assert(film.Cut[id] and math.abs(film.Cut[id][1] - 0.5) < 0.1, id .. ": nobody knows where its print was cut")
		end
	end)

	t.test("a moment belongs to one shot, and the last one goes on", function()
		local pic = { seconds = 9, shots = { { to = 3 }, { to = 6 }, { to = 9 } } }
		local a = { Scene.shotAt(pic, 0) }
		local b = { Scene.shotAt(pic, 3) }
		local c = { Scene.shotAt(pic, 20) }
		assert(a[1] == 1 and a[2] == 0 and a[3] == 3)
		assert(b[1] == 2 and b[2] == 3 and b[3] == 6)
		assert(c[1] == 3 and c[2] == 6)
	end)

	t.test("what moves in a picture is on its stage", function()
		for id, pic in film.Pictures do
			local things, folk = {}, {}
			for _, def in pic.things or {} do
				if def.id then
					things[def.id] = true
				end
			end
			for _, def in pic.folk or {} do
				folk[def.id or def.who] = true
			end
			for i, shot in pic.shots do
				for name in shot.things or {} do
					assert(things[name], ("%s %d: no thing called %s"):format(id, i, name))
				end
				for name in shot.folk or {} do
					assert(folk[name], ("%s %d: nobody called %s"):format(id, i, name))
				end
			end
		end
	end)

	t.test("each has its music, and nothing is heard after its end", function()
		for id, pic in film.Pictures do
			local name = film.Music.of[id]
			assert(name and film.Music.tracks[name], id .. ": no music")
			for _, h in film.Heard[id] or {} do
				assert(string.find(h.id, "^rbxassetid://%d+$") and h.volume > 0, id)
				for _, at in { h.at or 0, h.from or 0, h.to or 0 } do
					assert(at < pic.seconds, id .. ": a sound after the end")
				end
				assert(h.every == nil or h.every > 0.2, id)
			end
		end
		-- her voice: over the bed, and at the very end
		assert(film.Music.of.song == "hum" and film.Music.of.light == "hum")
	end)

	t.test("the whole story is not longer than five minutes", function()
		local all = 0
		for _, pic in film.Pictures do
			all += pic.seconds
		end
		assert(all < 240, tostring(all))
	end)

	t.test("on a narrow screen the lens opens by as much as the sides would be cut", function()
		assert(Lens.broad(Vector2.new(1920, 1080)) == 1 and Lens.broad(Vector2.new(2400, 1080)) == 1)
		local k = Lens.broad(Vector2.new(1180, 820))
		assert(k > 1.2 and k < 1.25)
		assert(Lens.open(40, 1) == 40)
		assert(math.abs(math.tan(math.rad(Lens.open(40, k)) / 2) - math.tan(math.rad(20)) * k) < 1e-6)
	end)

	t.test("the lens goes through all its keys, and is steady when nobody holds it", function()
		local keys = {
			{ share = 0, eye = Vector3.zero, aim = Vector3.zAxis, fov = 40 },
			{ share = 0.4, eye = Vector3.xAxis, aim = Vector3.zAxis, fov = 36 },
			{ share = 1, eye = Vector3.new(3, 0, 0), aim = Vector3.zAxis, fov = 30 },
		}
		local eye, _, fov = Lens.path(keys, 0.4)
		assert((eye - Vector3.xAxis).Magnitude < 1e-3 and math.abs(fov - 36) < 1e-3)
		assert(Lens.hand(3, 0) == CFrame.identity)
	end)
end

--!strict
--[[
	Fetch
	Every file a stage uses (meshes, pictures, clothes, sounds), each once, brought over the network before a film begins:
	nothing may pop in while it runs. Waits until all is there, or until nothing has come for twenty seconds.

	Location: StarterPlayerScripts.Client.UI.Fetch (a library, used by OpeningController and AlbumFilm).
]]

local ContentProvider = game:GetService("ContentProvider")

local Fetch = {}

local PATIENCE = 20

function Fetch.all(roots: { Instance }, more: { Instance }?)
	local seen: { [string]: boolean } = {}
	local want: { Instance } = {}
	local function take(thing: Instance, key: string)
		if key ~= "" and not seen[key] then
			seen[key] = true
			table.insert(want, thing)
		end
	end
	local function look(d: Instance)
		if d:IsA("MeshPart") then
			take(d, d.MeshId .. "|" .. d.TextureID)
		elseif d:IsA("SurfaceAppearance") then
			-- (a game script may not read which pictures these are: once for each mesh and name)
			local on = d.Parent
			take(d, "look " .. (if on and on:IsA("MeshPart") then on.MeshId .. "|" .. on.Name else d.Name))
		elseif d:IsA("SpecialMesh") then
			take(d, d.MeshId .. "|" .. d.TextureId)
		elseif d:IsA("Decal") or d:IsA("Beam") or d:IsA("ParticleEmitter") then
			take(d, (d :: any).Texture)
		elseif d:IsA("ImageLabel") then
			take(d, d.Image)
		elseif d:IsA("Shirt") then
			take(d, d.ShirtTemplate)
		elseif d:IsA("Pants") then
			take(d, d.PantsTemplate)
		elseif d:IsA("Sound") then
			take(d, d.SoundId)
		elseif d:IsA("Sky") then
			take(d, d.SkyboxFt .. d.SkyboxUp)
		end
	end
	for _, root in roots do
		for i, d in root:GetDescendants() do
			look(d)
			if i % 3000 == 0 then
				task.wait()
			end
		end
	end
	for _, thing in more or {} do
		look(thing)
	end
	local nextOne, running, last = 1, 0, os.clock()
	for _ = 1, 6 do
		running += 1
		task.spawn(function()
			while nextOne <= #want do
				local first = nextOne
				nextOne += 16
				pcall(function()
					ContentProvider:PreloadAsync(table.move(want, first, math.min(first + 15, #want), 1, {}))
				end)
				last = os.clock()
			end
			running -= 1
		end)
	end
	while running > 0 and os.clock() - last < PATIENCE do
		task.wait(0.05)
	end
end

return Fetch

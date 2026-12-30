--!strict
--[[
	LightZone.spec
	Inside and outside a box (also a turned one), and which of two overlapping zones rules.

	Location: TestService.Tests.LightZone.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LightZone = require(ReplicatedStorage.Shared.LightZone)
local Config: any = require(ReplicatedStorage.Config.LightZones)

local function zone(id: string, at: Vector3, size: Vector3, priority: number?, yaw: number?): LightZone.Zone
	return { id = id, cframe = CFrame.new(at) * CFrame.Angles(0, math.rad(yaw or 0), 0), size = size, priority = priority or 0 }
end

return function(t: any)
	t.test("a point is inside a box, on its edge, and outside it", function()
		local z = zone("a", Vector3.new(100, 0, 0), Vector3.new(20, 10, 20))
		assert(LightZone.contains(z, Vector3.new(100, 0, 0)), "the middle")
		assert(LightZone.contains(z, Vector3.new(110, 5, 10)), "the corner counts")
		assert(not LightZone.contains(z, Vector3.new(110.5, 0, 0)), "just outside in x")
		assert(not LightZone.contains(z, Vector3.new(100, 5.5, 0)), "just outside in y")
	end)

	t.test("a box turned 45 degrees is measured in its own space", function()
		local z = zone("turned", Vector3.zero, Vector3.new(40, 10, 4), 0, 45)
		-- along the box's long axis, which now runs corner to corner
		assert(LightZone.contains(z, Vector3.new(10, 0, -10)), "on the turned long axis")
		assert(not LightZone.contains(z, Vector3.new(10, 0, 10)), "across it, outside")
	end)

	t.test("the higher priority rules, and between equals the smaller room", function()
		local cave = zone("cave", Vector3.zero, Vector3.new(100, 20, 100), 0)
		local passage = zone("passage", Vector3.zero, Vector3.new(10, 5, 10), 0)
		local vault = zone("vault", Vector3.zero, Vector3.new(200, 40, 200), 5)
		local picked = LightZone.pick({ cave, passage }, Vector3.zero)
		assert(picked and picked.id == "passage", "the passage inside the cave")
		picked = LightZone.pick({ cave, passage, vault }, Vector3.zero)
		assert(picked and picked.id == "vault", "priority beats size")
		assert(LightZone.pick({ cave }, Vector3.new(500, 0, 0)) == nil, "outside everything: nothing")
	end)

	t.test("every zone profile in the config sets only what changes how dark a room is", function()
		local allowed = {
			Ambient = true, OutdoorAmbient = true, Brightness = true, ExposureCompensation = true,
			EnvironmentDiffuseScale = true, EnvironmentSpecularScale = true, AtmosphereDensity = true, Fog = true,
			FadeIn = true, FadeOut = true,
		}
		for name, profile in Config.Profiles do
			for key in profile do
				assert(allowed[key], ("profile %s sets '%s', which a light zone may not touch"):format(name, key))
			end
			assert(profile.FadeIn > 0 and profile.FadeOut > 0, name .. ": fades must take time")
			if profile.Fog then
				assert(profile.Fog.Start >= 0 and profile.Fog.End > profile.Fog.Start + 1 and typeof(profile.Fog.Color) == "Color3", name .. ": its dark begins and ends")
			end
		end
	end)

	t.test("a flame far off is a point: the flame itself near by, the point where the dark has it, nothing beyond its reach", function()
		local G = Config.Glints
		local share = LightZone.glint
		assert(share(G.From - 1, 90, G.From, G.Full) == 0, "near by it is the flame that is seen")
		assert(share(G.Full, 90, G.From, G.Full) == 1, "whole where the flame is lost")
		assert(share(90, 90, G.From, G.Full) == 0, "gone at its end")
		local before = 0
		for d = G.From, G.Full, 0.5 do
			local now = share(d, 90, G.From, G.Full)
			assert(now >= before, "it only comes")
			before = now
		end
		assert(G.Full <= Config.Profiles.Catacombs.Fog.End, "there would be a gap in which a candle is not seen at all")
		for name, kind in G.Kinds do
			assert(kind.Far > G.Full and kind.Size > 0 and kind.Flicker >= 0 and kind.Flicker < 1, name)
		end
	end)

	t.test("who sees the Huntsman's eyes has him", function()
		local Forest: any = require(ReplicatedStorage.Config.Forest)
		assert(Forest.Huntsman.Glow.Eyes == Forest.Huntsman.See.Reach, "his eyes shine as far as a look holds him")
	end)
end

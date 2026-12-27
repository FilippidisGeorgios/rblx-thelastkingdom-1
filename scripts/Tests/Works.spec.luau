--!strict
--[[
	Works.spec
	How the works of the areas move: the cauldron comes back upright, the bell falls quiet, the ram keeps to its way, the
	thrown stone lands where it was sent.

	Location: TestService.Tests.Works.spec
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Motion = require(ReplicatedStorage.Shared.Anim.WorksMotion)
local cfg: any = require(ReplicatedStorage.Config.Works)

return function(t: any)
	t.test("a cauldron goes over, and is upright before it is hot again", function()
		assert(Motion.tip(0) == 0)
		assert(Motion.tip(0.75) > math.rad(100), "over by the time the fat is on the ground")
		assert(math.abs(Motion.tip(cfg.Supper.Ready)) < math.rad(1))
		for i = 1, 200 do
			assert(math.abs(Motion.tip(i / 20) - Motion.tip((i - 1) / 20)) < math.rad(75), "it does not jump")
		end
	end)

	t.test("the bell swings and falls quiet", function()
		local most = 0
		for i = 0, 110 do
			most = math.max(most, math.abs(Motion.ring(i / 20)))
		end
		assert(most > math.rad(15) and most < math.rad(40))
		assert(Motion.ring(Motion.RINGS + 0.1) == 0)
	end)

	t.test("the ram keeps to its way and arrives at its end", function()
		local way = Motion.way({ Vector3.new(0, 0, 0), Vector3.new(0, 0, -60), Vector3.new(50, 0, -60) })
		assert(math.abs(way.length - 110) < 1e-3)
		assert((Motion.along(way, 0).Position - Vector3.new(0, 0, 0)).Magnitude < 0.5)
		assert((Motion.along(way, way.length).Position - Vector3.new(50, 0, -60)).Magnitude < 0.5)
		assert(Motion.along(way, 10).LookVector.Z < -0.99, "along the first stretch")
		assert(Motion.along(way, 100).LookVector.X > 0.99, "along the second")
		local last = Motion.along(way, 0)
		for s = 1, 110 do
			local now = Motion.along(way, s)
			assert((now.Position - last.Position).Magnitude < 2.2, "it does not jump")
			assert(now.LookVector:Dot(last.LookVector) > 0.95, "it turns as a cart does")
			last = now
		end
	end)

	t.test("the beam is drawn back, strikes at its moment, and hangs still again", function()
		assert(Motion.swing(0.72) > 3 and Motion.swing(Motion.HIT) < -2.5)
		assert(Motion.swing(Motion.SWING) == 0)
	end)

	t.test("a thrown stone comes down where it was sent", function()
		local from, to = Vector3.new(0, 10, 0), Vector3.new(30, 2, -8)
		local at, lies = Motion.thrown(from, to, 12, 0)
		assert((at - from).Magnitude < 1e-3 and not lies)
		local there, down = Motion.thrown(from, to, 12, 20)
		assert(there == to and down)
		local high = 0
		for i = 1, 60 do
			high = math.max(high, (Motion.thrown(from, to, 12, i / 30)).Y)
		end
		assert(math.abs(high - 22) < 0.6)
	end)

	t.test("four cauldrons, each turned away from the bell", function()
		assert(#cfg.Supper.Cauldrons == 4)
		for _, c in cfg.Supper.Cauldrons do
			local out = c.at - cfg.Supper.Bell
			assert(out.Unit:Dot(c.face) > 0.9)
		end
	end)
end

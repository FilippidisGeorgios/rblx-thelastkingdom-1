--[[
	UndeadFilm (2026-12-24) — run in EDIT MODE of the Forgotten Lands. The dead in motion, in ONE picture, with numbers.

	Filmstrip does this for the player's clips. The dead have no walking clip any more (Shared/Anim/ZombieMotion works the
	walk out live), so this RUNS them: a body from ServerStorage.Assets.Undead is walked, struck or killed in simulated
	time, sixty steps a second, by the same modules in the same order as ZombieAnimController, and a copy of it is left
	standing at each moment asked for, side by side.

	    local film = loadstring(b.__Tools.UndeadFilm.Source)()
	    return film({ body = "undead_shambler", variant = 1, move = 7 })

	WHAT THE TABLE MAY SAY (all optional)
	    body     a model of Assets.Undead                    ("undead_shambler")
	    kind     the unit it is                              (the body's name)
	    variant  1..6                                        (1)
	    move     studs a second it walks forward             (0: it stands)
	    start    true: it stands, and sets off as the first picture is taken (as fast as the server lets it: Domain/Pace)
	    warm     seconds run before the first picture        (1.5)
	    every    seconds between pictures                    (0.09)
	    count    pictures                                    (9)
	    attack   an attack kind, started at the first one
	    aggro    1..3, the same
	    fall     1..7, the same
	    hit      { x, z, power } a blow at the first picture, pushing toward x (its right), z (its back)
	    turn     degrees a second it turns
	    view     "side", "front" or "three"                  ("side")
	    gap      studs between two bodies                    (5)
	    fps      how many pictures a second the computer draws (60): a slow one must look the same
	    crawl    true: made a crawler first (Server/Domain/CrawlerBody); with `move` it crawls, one pull in 0.62 seconds
	    empty    true: nothing in its hands, the arms hang (a prisoner)
	    you      { x, y, far } where the one it strikes at is: to its right, over the ground, ahead of it
	    clear    true: take it away, give the camera back
	    rows     { {...}, {...} }: several films, one above the other (each table as above; count and gap are shared)
	Returns how far a planted foot slid (studs a second) and how far any sole was in or off the ground.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local AT = Vector3.new(0, 3400, 0)

local ROW = 8.5 -- studs between two rows

local film

local function run(args: any): string
	args = args or {}
	for _, old in Workspace:GetChildren() do
		if old.Name == "TLK_UndeadFilm" then
			old:Destroy()
		end
	end
	if args.rows then
		local folder = Instance.new("Folder")
		folder.Name = "TLK_UndeadFilm"
		folder.Parent = Workspace
		local lines = {}
		for i, row in args.rows do
			row.count, row.gap = args.count or 9, args.gap or 5
			table.insert(lines, film(row, folder, i - 1, #args.rows))
			task.wait()
		end
		return table.concat(lines, "\n")
	end
	return film(args, nil, 0, 1)
end

function film(args: any, parent: Instance?, rowIndex: number, rowCount: number): string
	local AT = AT - Vector3.new(0, ROW * rowIndex, 0)
	local camera = Workspace.CurrentCamera
	if args.clear then
		camera.CameraType = Enum.CameraType.Fixed
		camera.FieldOfView = 70
		return "gone"
	end
	-- a copy of the folder: `require` keeps what it has already read, and this must be today's
	local shared = ReplicatedStorage.Shared.Anim:Clone()
	local ClipPlayer = require(shared.ClipPlayer)
	local ZombieAnims = require(shared.ZombieAnims)
	local ZombieMotion = require(shared.ZombieMotion)
	local BowMotion = require(shared.BowMotion)
	local Enemies = require(ReplicatedStorage.Config.Enemies)

	local name = args.body or "undead_shambler"
	local kind = args.kind or name
	local master = ServerStorage.Assets.Undead:FindFirstChild(name)
	assert(master, "no body called " .. name)
	if args.crawl then
		master = master:Clone()
		require(game:GetService("ServerScriptService").Server.Domain.CrawlerBody:Clone()).make(master)
	end
	local set = ZombieAnims.build(ClipPlayer, ZombieAnims.timings(Enemies))
	local attack = args.attack and ZombieAnims.of(set, args.attack, kind)

	local folder = Instance.new("Folder")
	folder.Name = "TLK_UndeadFilm"
	folder.Parent = parent or Workspace
	local count, gap = args.count or 9, args.gap or 5
	local width = gap * count + 14
	local function slab(size: Vector3, cf: CFrame, color: Color3)
		local p = Instance.new("Part")
		p.Anchored, p.Size, p.CFrame, p.Color, p.Material = true, size, cf, color, Enum.Material.SmoothPlastic
		p.Parent = folder
		return p
	end
	local middle = AT + Vector3.new(gap * (count - 1) / 2, 0, 0)
	slab(Vector3.new(width, 0.4, 18), CFrame.new(middle - Vector3.new(0, 0.2, 0)), Color3.fromRGB(92, 88, 82))
	slab(Vector3.new(width, ROW, 1), CFrame.new(middle + Vector3.new(0, ROW / 2 - 0.5, -9)), Color3.fromRGB(70, 72, 78))
	for i = 0, math.floor(width / 10) do
		local lamp = slab(Vector3.one, CFrame.new(AT + Vector3.new(i * 10 - 4, 7, 11)), Color3.new(1, 1, 1))
		lamp.Transparency = 1
		local light = Instance.new("PointLight")
		light.Range, light.Brightness = 24, 0.7
		light.Parent = lamp
	end

	-- the body that is run (nothing is moved while it runs: only the pose table)
	local rig = ClipPlayer.rig(master)
	assert(rig, "no joints")
	local model = master:Clone()
	local root = model.PrimaryPart
	local motion = ZombieMotion.new(rig, root, kind, args.variant or 1, args.seed or 3)
	local style = ZombieAnims.STYLE[kind]
	local held = style ~= nil
	local hold = style and (set.hold[style.hold] or set.hold.tool)
	local bow = BowMotion.new(model, rig)
	local bends: { [string]: number } = {}
	-- what it holds (as ZombieAnimController.findRig reads it)
	local inHand = {}
	for _, side in { "Right", "Left" } do
		local hand = model:FindFirstChild(side .. "Hand")
		local fist = hand and hand:FindFirstChild("Fist")
		if fist then
			local cf, far = fist.WorldCFrame, 0
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") and not ClipPlayer.JOINTS[d.Name] and d ~= root then
					local p = cf:PointToObjectSpace(d.Position)
					if math.abs(p.Y) < 0.5 and math.abs(p.Z) < 0.5 then
						far = math.max(far, p.X + d.Size.Magnitude / 2.2)
					end
				end
			end
			if far > 1 then
				table.insert(inHand, { side = side, at = fist.Position, along = fist.CFrame.XVector, reach = far })
			end
		end
	end
	local at = CFrame.new(0, motion.ground, 0)
	local dt = 1 / (args.fps or 60)
	local warm = args.warm or 1.5
	local every = args.every or 0.09
	local clip, steps, actionT = nil, nil, 0
	local face = if args.view == "front" then math.pi elseif args.view == "three" then math.rad(-135) else math.rad(-90)
	local slide, planted, sink, float = 0, 0, 0, 0
	local before: { [string]: Vector3 } = {}
	local low, air = 0, 0 -- how far the hips had to come down for the legs to reach; the share of the time off the ground
	local ran = 0
	local shots = 0
	local t = 0
	while shots < count do
		local pose = {}
		if args.fall and t >= warm then
			clip = clip or (if args.crawl then set.crawlDeath2 else set.death[args.fall])
		elseif t >= warm and (args.attack or args.aggro) and not clip then
			clip = if args.attack then set.attack[attack] else (if held then set.aggroArmed else set.aggro)[args.aggro]
			steps = attack and set.steps[attack]
		end
		local moving = if args.move and not (args.attack and t >= warm) and not (args.fall and t >= warm) then args.move else 0
		if args.stop and t > warm then
			moving = 0
		end
		if args.start then
			moving *= if t < warm then 0 else math.min(1, 0.2 + (t - warm) / 0.5) -- Domain/Pace: FROM, SECONDS
		end
		at = at * CFrame.Angles(0, math.rad((args.turn or 0) * dt), 0) * CFrame.new(0, 0, -moving * dt)
		if args.hit and t >= warm and t - dt < warm then
			ZombieMotion.hit(motion, at, at:VectorToWorldSpace(Vector3.new(args.hit[1], 0, args.hit[2])), args.hit[3] or 1)
		end
		if args.crawl then
			ClipPlayer.sample(if args.move then set.crawl2 else set.crawl2Idle, t, pose, 1)
		else
			ZombieMotion.body(motion, pose, dt, at, held, nil)
		end
		if args.crawl then
			local _ = nil
		elseif args.empty or motion.hangs then
			ZombieMotion.hang(motion, rig, pose)
		end
		local dying = args.fall and t >= warm
		if dying and not args.crawl then
			ZombieMotion.legs(motion, rig, pose, dt, at)
		end
		if hold then
			ClipPlayer.sample(hold, t, pose, 1)
		end
		local w = 0
		if clip then
			actionT += dt
			w = math.clamp(actionT / 0.08, 0, 1)
			if not dying and actionT > clip.length then
				w = math.clamp(1 - (actionT - clip.length) / 0.18, 0, 1)
			end
			ClipPlayer.sample(clip, actionT, pose, w)
			local room = 1
			if args.you and attack and set.hands[attack] and motion.hangs and not args.crawl then
				room = ZombieMotion.room(motion, pose, at, at * Vector3.new(args.you[1], args.you[2] - motion.ground, -args.you[3]))
			end
			for _, st in steps or {} do
				if actionT >= st.at then
					motion.lunge = if st.forward > 0 then { side = st.foot, forward = st.forward * motion.scale * room, dur = st.dur } else nil
				end
			end
		end
		ZombieMotion.react(motion, pose, dt, held)
		ZombieMotion.look(motion, rig, pose, dt, at, nil, 0)
		if args.crawl then
			motion.drop = 0
		elseif dying then
			ZombieMotion.lie(motion, rig, pose, w, dt, inHand)
		else
			ZombieMotion.legs(motion, rig, pose, dt, at)
		end
		local open = nil
		if args.crawl and args.move and not dying then
			open = ZombieMotion.hands(motion, rig, pose, at, ZombieAnims.CRAWL_HAND, t % ZombieAnims.CRAWL2_SECONDS, 1, nil)
			-- the hand that is down: how far it slips, and how far off its path the arm had to leave it
			local p = (t % ZombieAnims.CRAWL2_SECONDS) / ZombieAnims.CRAWL2_SECONDS
			local palm = (at * ClipPlayer.chest(rig, pose) * ClipPlayer.link(rig, pose, "LeftUpperArm") * ClipPlayer.link(rig, pose, "LeftLowerArm") * ClipPlayer.link(rig, pose, "LeftHand")).Position
			if p > 0.48 and p < 0.82 and t > warm then
				if before.palm then
					slide += (palm - before.palm).Magnitude
					planted += dt
				end
				before.palm = palm
				float = math.max(float, palm.Y - 0.13)
			else
				before.palm = nil
			end
		end
		if clip and not dying and motion.hangs and attack and set.hands[attack] then
			local you = args.you and at * Vector3.new(args.you[1], args.you[2] - motion.ground, -args.you[3])
			open = ZombieMotion.hands(motion, rig, pose, at, set.hands[attack], actionT, w, you)
		end
		if bow and not dying then
			if clip and not bow.t and actionT < 0.1 then
				BowMotion.draw(bow, set.windup[attack])
			end
			open = BowMotion.compose(bow, motion, rig, pose, dt, at, if args.you then at * Vector3.new(args.you[1], args.you[2] - motion.ground, -args.you[3]) else nil)
			for _, side in { "Right", "Left" } do
				local _, angle = (pose[side .. "Hand"] or CFrame.new()):ToAxisAngle()
				bends[side] = math.max(bends[side] or 0, math.deg(angle))
			end
		end
		local wants = open or {}

		-- the numbers: where the soles really are
		if t > warm * 0.6 and not dying and not args.crawl then
			low = math.max(low, motion.drop / motion.leg)
			ran += 1
			if #motion.feet == 2 and motion.feet[1].swing and motion.feet[2].swing then
				air += 1
			end
			for i, f in motion.feet do
				local hips = ClipPlayer.link(rig, pose, "LowerTorso")
				local foot = at * hips * ClipPlayer.link(rig, pose, f.side .. "UpperLeg") * ClipPlayer.link(rig, pose, f.side .. "LowerLeg") * ClipPlayer.link(rig, pose, f.side .. "Foot")
				local h = f.half
				local low = foot.Position.Y - math.abs(foot.XVector.Y) * h.X - math.abs(foot.YVector.Y) * h.Y - math.abs(foot.ZVector.Y) * h.Z
				if f.swing or f.shift then
					before[f.side] = nil
				else
					local toe = (foot * CFrame.new(0, -h.Y, -h.Z * 0.86)).Position
					if before[f.side] and f.pitch < 0.02 then
						slide += (Vector3.new(toe.X, 0, toe.Z) - before[f.side]).Magnitude
						planted += dt
					end
					before[f.side] = Vector3.new(toe.X, 0, toe.Z)
					float = math.max(float, low)
				end
				sink = math.max(sink, -low)
			end
		end

		if t >= warm + shots * every - 1e-6 then
			local copy = master:Clone()
			local r = copy.PrimaryPart
			for _, d in copy:GetDescendants() do
				if d:IsA("BasePart") then
					d.CanCollide = false
				end
			end
			r.Anchored = true
			-- it stands on its own spot of the floor, turned to the camera, as it leant over its own root
			local spot = AT + Vector3.new(gap * shots, 0, 0)
			copy.Parent = folder
			r.CFrame = CFrame.new(spot) * CFrame.Angles(0, face, 0) * (CFrame.new(at.X, 0, at.Z) * at.Rotation):Inverse() * at
			local copyRig = ClipPlayer.rig(copy)
			if bow and not dying then
				local other = BowMotion.new(copy, copyRig)
				other.t, other.windup = bow.t, bow.windup
				BowMotion.thread(other, copyRig, pose)
				other.joint.C0 = other.joint.C0 * other.joint.Transform
				for _, p in other.arrow do
					p.Transparency = if other.shown then p.Transparency else 1
				end
			end
			for bone, joint in copyRig.joints do
				joint.C0 = joint.C0 * (pose[bone] or CFrame.new())
			end
			-- its fingers, all the way to where they were going
			local still = ZombieMotion.new(copyRig, r, kind, args.variant or 1, args.seed or 3)
			for _ = 1, 8 do
				ZombieMotion.fingers(still, copyRig, 0.2, wants)
			end
			shots += 1
		end
		t += dt
	end
	model:Destroy()
	shared:Destroy()

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 16
	local aspect = camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y)
	local dist = math.max((gap * count / 2 + 2) / aspect, ROW * rowCount / 2 + 0.6) / math.tan(math.rad(8))
	local eye = Vector3.new(middle.X, AT.Y + ROW * rowIndex - ROW * (rowCount - 1) / 2 + 3.6, 0)
	camera.CFrame = CFrame.lookAt(eye + Vector3.new(0, 2, dist), eye)
	return ("%s/%s: a planted foot slides %.2f studs/s; soles %.2f into the ground at most, %.2f off it; hips down %.0f%% of a leg; %.0f%% in the air%s"):format(name, tostring(args.attack or args.variant or 1), slide / math.max(planted, dt), sink, float, low * 100, 100 * air / math.max(1, ran), if bow then ("; wrists bent %.0f and %.0f"):format(bends.Right or 0, bends.Left or 0) else "")
end

return run

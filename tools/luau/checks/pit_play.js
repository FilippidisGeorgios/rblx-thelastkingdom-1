'use strict';
/*
	checks/pit_play.js - the Great Pit PLAYED on the server, in the real pit, without Studio.

		node tools/luau/checks/pit_play.js [--say] [showing|stone|friend|taken|stations|ride|alone|blind|two|again ...]
		exit code 1 when something is wrong

	The game's own Trial/Pit, Trial/Overseer and Trial/Stone run in the pit that tools/BuildPit.luau makes, and somebody pushes the
	cart, hides, turns to stone, breaks out, works the stations, lights the powder and rides out. The one who plays (`Bot` below) walks as
	fast as a player, sees the light as a player does (a second ahead), and hides behind whatever is nearest.
	  showing   one of the dead comes up the road and the light goes over him; nobody living is stone before the rule has been told
	  stone     how long one stands in the light, how long the hands take to break out, when he is there
	  friend    a friend's hands
	  taken     one who does nothing: he comes and takes them; their body lies where they stood
	  stations  the winch with one pair of hands and with three, the lever, the rope, the fuse; the cart stops before each
	  ride      the way out: in, the rope, the four beats, off at the gate
	  alone     the whole of it by one who hides; how long it takes
	  blind     the whole of it by one who never hides
	  two       the whole of it by two
	  again     a second run in the same server finds everything as it was built
*/
const X = require('../roblox.js');
const { build } = require('./pit_place.js');

const say = process.argv.includes('--say'), only = process.argv.slice(2).filter((a) => !a.startsWith('--')), wrong = [];
const bad = (text) => { wrong.push(text); console.log(`WRONG  ${text}`); };
const began = Date.now();
const built = build({ side: 'server', seed: 5, body: true, bad, parts: 'shelf earth road timber stations things ride body', print: (kind, text, trace) => { if (kind === 'error') bad(`${text}\n${trace || ''}`); else if (kind === 'warn') bad(`warned: ${text}`); else if (say) console.log('  | ' + text); } });
const { place, num, standing, track } = built, attribute = built.attribute;
built.kit.solid(standing());
place.luau(`
	require(game.ReplicatedStorage.Shared.Net) -- (makes the remotes)
	local World = game.ServerScriptService.Server.World
	local Players = game:GetService("Players")
	_G.hurt = {}
	local Death = require(World.DeathService)
	Death.isAlive = function(player) return player:GetAttribute("Gone") ~= true end
	Death.setRespawnPoint = function(cf) _G.wakes = cf end
	-- nobody fights here: whoever lives has a body that can be hurt and slain, and that is written down
	local Combat = require(World.CombatService)
	local by, damage = Combat.getEntityByInstance, Combat.applyDamage
	Combat.getEntityByInstance = function(inst)
		local p = Players:GetPlayerFromCharacter(inst)
		if not p then return by(inst) end
		return { id = "player_" .. p.Name, health = { current = 100 }, isAlive = function() return p:GetAttribute("Gone") ~= true end, isInvulnerable = function() return false end,
			grantInvulnerability = function() end }
	end
	Combat.applyDamage = function(d)
		local name = tostring(d.targetId):match("^player_(.+)")
		if not name then return damage(d) end
		table.insert(_G.hurt, { who = name, amount = d.amount, slain = d.flags and d.flags.slay == true })
		local p = Players:FindFirstChild(name)
		if p and d.flags and d.flags.slay then p:SetAttribute("Gone", true) end
	end
	local Weapons = require(World.WeaponVisualService)
	Weapons.setDrawn = function() return false end
	require(World.LootService).grant = function() end
`);

/*
	The one who plays. `how`: { hides = boolean, press = presses a second, hold = boolean (helps at the winch) }
*/
place.luau(`
	local R = game:GetService("ReplicatedStorage")
	local P = require(R.Config.Pit)
	local Track, Lamp, PitMoves = require(R.Shared.World.Track), require(R.Shared.World.Lamp), require(R.Shared.World.PitMoves)
	local road, shape = Track.spiral(P), Track.shape(P)
	local ride = Track.ride(P, road)
	local ask = require(R.Shared.Net).getEvent("RequestPit")
	local AT = {
		bridge = road:sAt(P.Bridge.From) - P.Bridge.Stop, crane = road:sAt(P.Crane.Points) - P.Crane.Stop,
		rock = road:sAt(P.Rock.At) - P.Rock.Stop, bottom = road:sAt(road:lastDegrees()) - P.Fuse.Stop,
	}
	_G.AT = AT
	local FEET, WALK, SNEAK = 3, 16, 8
	local pit = workspace.Gameplay.Battleground.Decorations.Area5.Pit
	local marks = pit.Marks

	_G.Bot = function(trial, folder, player, how)
		local b = { at = Vector3.new(0, 5, 0), yaw = Vector3.new(0, 0, -1), crouched = false, stones = 0, was = false, presses = 0, holding = nil, held = 0, hid = 0, why = "", walked = 0, log = {}, t0 = workspace:GetServerTimeNow() }
		local function body()
			local c = player.Character
			return c and c:FindFirstChild("HumanoidRootPart"), c
		end
		local function boss()
			return workspace:FindFirstChild("Overseer")
		end
		local function on(s, side)
			return (road:at(s) * CFrame.new(side, FEET, 0)).Position
		end
		b.on = on
		local function crouch(yes)
			if yes ~= b.crouched then
				b.crouched = yes
				player:SetAttribute("Crouching", if yes then true else nil)
			end
		end
		b.crouch = crouch
		local ray = RaycastParams.new()
		ray.FilterType = Enum.RaycastFilterType.Exclude
		local function boxes(t)
			local f = PitMoves.read(pit)
			local list = {}
			if not f.blast then
				table.insert(list, { cf = PitMoves.cartFrame(road, PitMoves.cart(P, f, t), 3.8), size = P.Cart.Size })
			end
			for _, m in workspace:GetChildren() do
				if m.Name == "SpawnedUnit" and m:GetAttribute("Stone") then
					table.insert(list, { cf = m:GetPivot(), size = P.Dead.Box })
				end
			end
			return list
		end
		local function lit(at, crouched, pose, list)
			local root = if crouched then at - Vector3.new(0, 0.6, 0) else at
			local n = 0
			for _, m in Lamp.marks(root, pose.lamp, crouched) do
				if Lamp.lights(P, pose, m) and Lamp.clear(list, pose.lamp, m) and not workspace:Raycast(pose.lamp, m - pose.lamp, ray) then
					n += 1
				end
			end
			return n
		end
		-- how soon the light is on somebody who stays there (nil: not within the next \`ahead\` seconds)
		local function soon(at, crouched, t, ahead)
			local him = boss()
			local state = him and Lamp.read(him)
			if not state then return nil end
			local cartY = road:at(PitMoves.cart(P, PitMoves.read(pit), t)).Position.Y
			local list = boxes(t)
			for k = 0, ahead, 0.12 do
				if lit(at, crouched, Lamp.pose(P, road, state, t + k, cartY), list) >= P.Stone.Marks then
					return k
				end
			end
			return nil
		end
		local function step(goal, dt, pace)
			local d = goal - b.at
			local go = (pace or WALK) * dt
			if d.Magnitude <= go + 0.05 then
				b.at = goal
				return true
			end
			b.at += d.Unit * go
			b.yaw = Vector3.new(d.X, 0, d.Z)
			b.walked += go
			return false
		end
		-- the nearest place where the light does not come
		local function shelter(t)
			local s, side = road:near(b.at)
			local best, bestFar
			for ds = -14, 14, 2 do
				for k = -7, 4, 1.5 do
					local at = on(math.clamp(s + ds, 1, road.length - 1), k)
					local far = (at - b.at).Magnitude
					if (not bestFar or far < bestFar) and far < 18 then
						local f = PitMoves.read(pit)
						local c = if f.blast then nil else PitMoves.cartFrame(road, PitMoves.cart(P, f, t), 0)
						local inside = c and c:PointToObjectSpace(at)
						if not (inside and math.abs(inside.X) < 3.4 and math.abs(inside.Z) < 5.6) and not workspace:Raycast(b.at, at - b.at, ray) and not soon(at, true, t + far / WALK, 0.9) then
							best, bestFar = at, far
						end
					end
				end
			end
			return best
		end
		local function promptOf(name)
			local a = folder:FindFirstChild(name, true)
			return a and (if a:IsA("ProximityPrompt") then a else a:FindFirstChildWhichIsA("ProximityPrompt", true))
		end
		b.prompt = promptOf
		local function letGo()
			if b.holding then
				_G.fire(b.holding.PromptButtonHoldEnded, player)
				b.holding, b.held = nil, 0
			end
		end
		-- walks there and holds E
		local function work(name, dt, near)
			local p = promptOf(name)
			if not p or not p.Enabled then letGo() return end
			local spot = p.Parent.Position
			local to = near or Vector3.new(spot.X, spot.Y - 1, spot.Z)
			if (b.at - to).Magnitude > 2.5 then
				step(to, dt)
				letGo()
				return
			end
			if not b.holding then
				b.holding, b.held = p, 0
				_G.fire(p.PromptButtonHoldBegan, player)
			end
			b.held += dt
			if b.held >= p.HoldDuration then
				_G.fire(p.Triggered, player)
				letGo()
			end
		end
		b.work = work

		function b.step(t, dt)
			local root, c = body()
			if not root then return end
			ray.FilterDescendantsInstances = { c, workspace:FindFirstChild("Overseer") or c, pit.Stations.Cart, pit.Ride.Wagon, folder }
			if c:GetAttribute("Rides") then
				-- in the cart: down before each beat, if they know
				local f = PitMoves.read(pit)
				local down = false
				if f.ride and how.hides then
					for _, beat in P.Ride.Beats do
						local at = f.ride + PitMoves.passes(P, road, ride, beat.deg)
						down = down or math.abs(t - at) < 0.45
					end
				end
				crouch(down)
				b.at = root.Position
				-- all are in: cut the rope
				local p = promptOf("PitGo")
				if p and p.Enabled and p:GetAttribute("Ready") and how.cuts then
					b.held += dt
					if b.held >= p.HoldDuration then _G.fire(p.Triggered, player) b.held = 0 end
				end
				return
			end
			if c:GetAttribute("Caught") then return end
			if c:GetAttribute("Stone") then
				if not b.was then
					b.was = true b.stones += 1 letGo()
					local him = boss()
					local s, side = road:near(root.Position)
					table.insert(b.log, ("%.1f s: stone at %.0f, %.1f to the side, he=%s, %s%s"):format(t - b.t0, s, side, tostring(him and him:GetAttribute("Mode")), b.why, if b.hiding then " (hiding)" else ""))
				end
				b.at = root.Position
				b.presses += (how.press or 0) * dt
				while b.presses >= 1 do
					b.presses -= 1
					_G.fire(ask.OnServerEvent, player, { kind = "press" })
				end
				return
			end
			b.was = false
			if how.still then
				-- (stands where it was put)
				root.CFrame = CFrame.lookAlong(b.at, b.yaw)
				return
			end
			local f = PitMoves.read(pit)
			local cs = PitMoves.cart(P, f, t)
			local back = cs - P.Cart.Size.Z / 2
			-- the light first
			if how.hides and not f.ride then
				local first = soon(b.at, b.crouched, t, 1)
				if b.hiding then
					if not soon(b.hiding, true, t, 1.1) and not soon(b.at, false, t, 1.1) and t > b.until_ then
						b.hiding = nil
						crouch(false)
					else
						if soon(b.hiding, true, t, 0.6) and (b.at - b.hiding).Magnitude < 0.5 then
							b.hiding = shelter(t) or b.hiding
						end
						if step(b.hiding, dt) then crouch(true) end
						letGo()
						_G.fire(ask.OnServerEvent, player, { kind = "push", on = false })
						root.CFrame = CFrame.lookAlong(b.at, b.yaw)
						b.hid += dt
						return
					end
				elseif first then
					b.hiding = shelter(t)
					b.until_ = t + 0.5
				end
			end
			-- then the work
			local todo
			if f.blast then
				todo = "out"
			elseif f.lit then
				todo = "away"
			elseif not f.bridge then
				todo = if cs < AT.bridge - 0.03 then "push" else "PitWinch"
			elseif not f.lever then
				todo = if cs < AT.crane - 0.03 then "push" else "PitLever"
			elseif not f.rope then
				todo = if cs < AT.rock - 0.03 then "push" else "PitRope"
			else
				todo = if cs < AT.bottom - 0.03 then "push" else "PitFuse"
			end
			b.why = todo
			local s, side = road:near(b.at)
			if todo == "push" then
				letGo()
				-- round the cart, never through it
				local to = on(back - 1.9, how.side or 0)
				if s > back - 0.5 then
					local wall = -5
					if math.abs(side - wall) > 1 then to = on(s, wall) elseif s > back - 0.4 then to = on(back - 2.4, wall) end
				end
				-- (far away: along the road)
				if math.abs(s - back) > 14 then to = on(s + math.sign(back - 2 - s) * 8, -2) end
				step(to, dt)
				local there = (b.at - on(back - 1.9, how.side or 0)).Magnitude < 2.4
				if there then b.yaw = road:at(cs).LookVector end
				_G.fire(ask.OnServerEvent, player, { kind = "push", on = there })
			elseif todo == "away" then
				step(on(math.max(back - 46, 1), -5), dt)
			elseif todo == "out" then
				local mouth = on(road:sAt(road:lastDegrees()), 0)
				local wagon = marks.Wagon.Position
				if b.at.Z < mouth.Z - 2 and s < road:sAt(road:lastDegrees()) - 9 then
					step(on(s + 8, 0), dt)
				elseif b.at.Z < mouth.Z + 14 then
					step(Vector3.new(mouth.X, b.at.Y, mouth.Z + 15), dt)
				else
					work("PitBoard", dt, Vector3.new(wagon.X, b.at.Y, wagon.Z))
				end
			else
				local p = promptOf(todo)
				local spot = p and p.Parent.Position
				if spot then
					-- into the side tunnel it lies in, by the way of the road
					local target = road:near(spot)
					if math.abs(target - s) > 10 then
						step(on(s + math.sign(target - s) * 8, -2.5), dt)
						letGo()
					else
						work(todo, dt)
					end
				end
			end
			root.CFrame = CFrame.lookAlong(b.at, if b.yaw.Magnitude > 0.1 then b.yaw else Vector3.zAxis)
		end
		return b
	end
`);
// (fires an event of the engine as if it had happened)
place.luau('_G.fire = ...', (signal, ...a) => { place.fire(signal, ...a); return []; });

const wire = (kind) => place.sent.filter((m) => /PitEvent$/.test(m.remote)).map((m) => ({ ...(place.toJS(m.args[0]) || {}), to: m.to })).filter((m) => m.kind === kind);
let count = 0;
function pit(hows = [{ hides: true, press: 7, cuts: true }]) {
	place.sent.length = 0;
	const [api] = place.luau(`
		local n = ...
		local notes = {}
		_G.hurt = {} _G.wakes = nil
		for _, m in workspace:GetChildren() do if m.Name == "Trial" .. (n - 1) then m:Destroy() end end
		local Pit = require(game.ServerScriptService.Server.World.Trial.Pit)
		local folder = Instance.new("Folder") folder.Name = "Trial" .. n folder.Parent = workspace
		local box = {}
		local ctx = { area = 5, folder = folder, progress = function() end, warn = function(text) warn(text) end,
			hint = function(text) table.insert(notes, "> " .. tostring(text)) end,
			done = function() table.insert(notes, "DONE") if box.trial then box.trial.stop() end end,
			note = function(text) table.insert(notes, text) end }
		box.trial = Pit.create(ctx, {})
		return { trial = box.trial, notes = notes, folder = folder, bots = {} }
	`, ++count);
	for (const p of place.toJS(place.luau('return #game.Players:GetPlayers()')[0]) ? place.luau('return game.Players:GetPlayers()')[0].arr : []) place.luau('(...):Destroy()', p);
	const names = ['Edda', 'Rolf', 'Maud', 'Tibb', 'Wynn', 'Osric', 'Hale', 'Bryn'];
	const lua = (code, ...a) => place.luau(`local api, a, b, c = ... ${code}`, api, ...a);
	const who = hows.map((how, i) => {
		const p = place.addPlayer({ name: names[i] });
		place.luau('local p = ... if not p.Character then p:LoadCharacter() end', p);
		const [bot] = place.luau('local api, p, how = ... local b = _G.Bot(api.trial, api.folder, p, how) table.insert(api.bots, b) return b', api, p, place.toLua(how));
		return { p, bot, how, dead: 0, deaths: 0 };
	});
	const put = (i, at) => place.luau('local b, p, x, y, z = ... b.at = Vector3.new(x, y, z) p.Character.HumanoidRootPart.CFrame = CFrame.new(x, y, z)', who[i].bot, who[i].p, ...at);
	/* On the road: so many studs along it, so far to the side. */
	const on = (s, side = 0) => track.by(s, side, 3);
	who.forEach((_, i) => put(i, on(4 + i * 0.5, -3 + i * 1.5)));
	const now = () => place.luau('return workspace:GetServerTimeNow()')[0];
	function run(seconds, each) {
		let t = 0;
		for (; t < seconds - 1e-9; t += 0.05) {
			if (each && each(t) === false) return t;
			for (const w of who) {
				if (attribute(w.p, 'Gone')) {
					// the fallen one wakes where the last work was done
					w.dead += 0.05;
					if (w.dead > 6) { w.dead = 0; w.deaths++; place.luau('local p, b, x, y, z = ... p:LoadCharacter() p:SetAttribute("Gone", nil) local at = if _G.wakes then _G.wakes.Position else Vector3.new(x, y, z) b.at = at b.hiding = nil p.Character.HumanoidRootPart.CFrame = CFrame.new(at)', w.p, w.bot, ...on(4, -3)); }
					continue;
				}
				place.luau('local b = ... b.step(workspace:GetServerTimeNow(), 0.05)', w.bot);
			}
			place.run(0.05);
		}
		return t;
	}
	const state = () => lua('return api.trial.dev.state()')[0];
	/* Has that been done ("bridge", "points", "rock", "blast"); the line at the top may speak of it too. */
	const done = (word) => state().replace(/line="[^"]*"/, '').includes(' ' + word);
	const notes = () => place.toJS(lua('return api.notes')[0]) || [];
	const hurt = () => place.toJS(place.luau('return _G.hurt')[0]) || [];
	const char = (i) => X.prop(who[i].p, 'Character');
	const stone = (i) => attribute(char(i), 'Stone');
	const at = (i) => { const c = X.cframeOf(char(i).$children.find((q) => q.$name === 'HumanoidRootPart')); return [c.X, c.Y, c.Z]; };
	const dev = (name, ...a) => lua(`return api.trial.dev.${name}(a, b)`, ...a);
	const cart = () => Number(/cart=([\d.-]+)/.exec(state())[1]);
	const bot = (i, key) => place.get(who[i].bot, key);
	const start = () => lua('api.trial.start()');
	const stop = () => { for (let i = 0; i < who.length; i++) put(i, [150, 8, -930]); lua('api.trial.stop()'); for (const w of who) place.luau('local b = ... b.step = function() end', w.bot); run(6); };
	return { api, who, lua, put, on, now, run, state, done, notes, hurt, stone, at, dev, cart, bot, start, stop, char };
}
const f1 = (n) => n === null || n === undefined ? '-' : Number(n).toFixed(1);
const said = (g, word) => g.notes().some((n) => n.includes(word));

const scenes = {
	/* He comes up the road, the light goes over him; and only then is it in earnest. */
	showing() {
		const g = pit([{ still: true }]);
		g.start();
		const him = () => place.luau('for _, m in workspace:GetChildren() do if m.Name == "SpawnedUnit" and m:GetAttribute("EnemyId") == "undead_shambler" then return m end end')[0];
		g.run(1);
		if (!him()) { bad('nobody comes up the road'); return ''; }
		// somebody at the cart, who looks down the road
		g.put(0, g.on(30, 1));
		place.luau('local b, x, z = ... b.yaw = Vector3.new(x, 0, z)', g.who[0].bot, track.at(60).way[0], track.at(60).way[2]);
		let walks = null, stone = null, rule = null, mine = null, first = null;
		g.run(26, (t) => {
			const m = him();
			if (walks === null && m && attribute(m, 'State') === 'Walk') walks = t;
			if (stone === null && m && attribute(m, 'Stone')) stone = t;
			if (rule === null && said(g, num('Words', 'Rule'))) rule = t;
			if (mine === null && g.stone(0)) mine = t;
			if (first === null && rule !== null && t > rule + 7.5) first = t;
		});
		if (walks === null || stone === null || rule === null) bad(`the first showing does not come to its end: walks ${walks}, stone ${stone}, rule ${rule}: ${g.state()}`);
		if (stone !== null && (stone - walks < 2.4 || stone - walks > 5)) bad(`the light needs ${f1(stone - walks)} s to him`);
		if (mine !== null && mine < rule + 6) bad(`somebody living is stone ${f1(mine - rule)} s after the rule was told`);
		if (mine === null) bad('one who stands in the open for two rounds is not stone');
		const p = him() ? X.cframeOf(X.prop(him(), 'PrimaryPart') || him().$children.find((q) => q.$name === 'HumanoidRootPart')) : null;
		g.stop();
		return `he walks after ${f1(walks)} s, is stone ${f1(stone - walks)} s later (${p ? track.near([p.X, p.Y, p.Z])[0].toFixed(0) : '?'} along the road); the rule at ${f1(rule)}; one in the open is stone ${f1(mine - rule)} s after it`;
	},
	/* In the light, and out again by one's own hands. */
	stone() {
		const out = [];
		for (const press of [5, 7, 9]) {
			const g = pit([{ still: true, press }]);
			g.start(); g.run(0.3); g.dev('wake');
			g.put(0, g.on(300, 0));
			let turned = null, free = null, came = null;
			g.run(30, (t) => {
				if (turned === null && g.stone(0)) turned = t;
				if (turned !== null && came === null && /he=Fetch/.test(g.state())) came = t;
				if (turned !== null && free === null && !g.stone(0)) { free = t; return false; }
			});
			if (turned === null) { bad('three rounds of the light and no stone'); continue; }
			if (free === null || g.hurt().length) bad(`${press} presses a second are not enough: ${JSON.stringify(g.hurt())}`);
			out.push(`${press} a second: free after ${f1(free - turned)}${came === null ? '' : ` (he set out after ${f1(came - turned)})`}`);
			g.stop();
		}
		return out.join('; ');
	},
	/* A friend's hands. */
	friend() {
		const g = pit([{ still: true }, { still: true }]);
		g.start(); g.run(0.3); g.dev('wake');
		g.put(0, g.on(300, 0)); g.put(1, g.on(300, -40));
		g.run(20, () => !g.stone(0));
		if (!g.stone(0)) { bad('nobody turned to stone'); return ''; }
		if (!said(g, 'Edda')) bad('nobody is told who is stone');
		g.put(1, g.on(303, -1));
		const p = g.lua('for _, d in api.folder:GetDescendants() do if d:IsA("ProximityPrompt") and d:FindFirstAncestor("Stone_" .. a) or (d:IsA("ProximityPrompt") and d.Name == "Stone_" .. a) then return d end end', X.prop(g.who[0].p, 'UserId'))[0];
		if (!p) { bad('nothing to hold for a friend'); return ''; }
		const hold = X.prop(p, 'HoldDuration');
		place.fire(place.luau('return (...).Triggered', p)[0], g.who[0].p);
		if (!g.stone(0)) bad('one frees oneself by the friend\'s way');
		place.fire(place.luau('return (...).Triggered', p)[0], g.who[1].p);
		if (g.stone(0)) bad('a friend cannot free them');
		// and the light does nothing for a moment
		const safe = attribute(g.char(0), 'StoneSafe') - g.now();
		if (safe < 1) bad(`safe for ${f1(safe)} s only`);
		g.stop();
		return `a friend holds E for ${f1(hold)} s; then ${f1(safe)} s of peace`;
	},
	/* One who does nothing. */
	taken() {
		const out = [];
		for (const s of [325, 520, 700]) {
			const g = pit([{ still: true }]);
			g.start(); g.run(0.3); g.dev('wake'); g.dev('open', 'bridge'); g.run(3); g.dev('open', 'crane'); g.run(3); g.dev('open', 'rock'); g.run(5); g.dev('cart', s + 9);
			g.put(0, g.on(s, 0));
			let turned = null, hook = null, end = null;
			g.run(40, (t) => {
				if (turned === null && g.stone(0)) turned = t;
				if (hook === null && attribute(g.char(0), 'Caught')) hook = t;
				if (g.hurt().some((h) => h.slain)) { end = t; return false; }
			});
			if (hook === null) { bad(`at ${s} he does not take one who stands there as stone: ${g.state()}`); g.stop(); continue; }
			const caught = place.sent.filter((m) => /CaughtEvent$/.test(m.remote)).length;
			if (caught !== 1) bad(`${caught} messages of being caught`);
			if (hook - turned < num('Lamp', 'Quickest') - 0.2) bad(`at ${s} he is there after ${f1(hook - turned)} s`);
			if (Math.abs(end - hook - num('Lamp', 'Take')) > 0.3) bad(`the end comes ${f1(end - hook)} s after the hook`);
			const lies = track.near(g.at(0));
			if (Math.abs(lies[0] - s) > 3) bad(`the body lies at ${f1(lies[0])}, not where they stood`);
			out.push(`at ${s}: the hook after ${f1(hook - turned)} s`);
			g.stop();
		}
		return out.join('; ');
	},
	/* The stations, one after the other, by hands that know them. */
	stations() {
		const out = [];
		const g = pit([{ hides: true, press: 7 }]);
		g.start(); g.run(0.2); g.dev('wake');
		const AT = place.toJS(place.luau('return _G.AT')[0]);
		g.dev('cart', AT.bridge); g.run(1);
		if (Math.abs(g.cart() - AT.bridge) > 0.2) bad(`before the bridge the cart stands at ${g.cart()}, not ${f1(AT.bridge)}`);
		g.put(0, g.on(AT.bridge - 12, -4));
		const winch = g.run(60, () => !g.done('bridge'));
		if (winch >= 60) bad(`the winch is not turned after a minute: ${g.state()}`);
		out.push(`the winch ${f1(winch)} s`);
		g.run(3);
		const lies = X.cframeOf(X.prop(place.find(`${built.AREA}.Stations.Bridge`), 'PrimaryPart')), want = X.cframeOf ? attribute(place.find(`${built.AREA}.Stations.Bridge`), 'Lies') : null;
		if (want && Math.hypot(lies.X - want.X, lies.Y - want.Y, lies.Z - want.Z) > 0.1) bad('the bridge does not lie');
		// (with hands on it from the start: three)
		g.stop();
		const h = pit([{ still: true }, { still: true }, { still: true }]);
		h.start(); h.run(0.2); h.dev('wake'); h.dev('cart', AT.bridge); h.run(1);
		const w = V3(place.find(`${built.AREA}.Marks.Winch`));
		h.who.forEach((_, i) => h.put(i, [w[0] + (i - 1) * 2, w[1] - 1, w[2]]));
		const p = h.lua('for _, d in api.folder:GetDescendants() do if d:IsA("ProximityPrompt") and (d.Name == "PitWinch" or d.Parent.Name == "PitWinch") then return d end end')[0];
		h.who.forEach((q) => place.fire(place.luau('return (...).PromptButtonHoldBegan', p)[0], q.p));
		const three = h.run(30, () => !h.done('bridge'));
		const wanted = num('Bridge', 'Seconds') / (1 + 2 * num('Bridge', 'More'));
		if (Math.abs(three - wanted) > 0.4) bad(`three pairs of hands need ${f1(three)} s at the winch, not ${f1(wanted)}`);
		out.push(`three at it ${f1(three)} s`);
		h.stop();
		return out.join(', ');
	},
	/* The way out. */
	ride() {
		const g = pit([{ hides: true, press: 7, cuts: true }, { hides: false, press: 7 }]);
		g.start(); g.run(0.2); g.dev('wake');
		for (const name of ['bridge', 'crane', 'rock']) { g.dev('open', name); g.run(4); }
		const AT = place.toJS(place.luau('return _G.AT')[0]);
		g.dev('cart', AT.bottom); g.run(1);
		g.put(0, g.on(AT.bottom - 46, -5)); g.put(1, g.on(AT.bottom - 50, -5));
		g.dev('open', 'blast'); g.run(0.2);
		if (wire('blast').length !== 1) bad('nobody is told of the blast');
		if (!/he=(Round|Point|Still)/.test(g.state())) bad(`after the blast he is in ${g.state()}`);
		const t0 = g.run(60, () => attribute(place.find(built.AREA), 'RideAt') === undefined || attribute(place.find(built.AREA), 'RideAt') === null);
		if (t0 >= 60) { bad(`nobody rides after a minute: ${g.state()} ${bots(g)}`); return ''; }
		const high = [];
		const t1 = g.run(26, () => { high.push(g.at(0)[1]); return !g.notes().includes('DONE'); });
		if (!g.notes().includes('DONE')) bad(`the ride does not end: ${g.state()}`);
		const blows = wire('blow'), to = (n) => blows.filter((b) => b.to && (b.to.$name || b.to) === n).length;
		const hurt = g.hurt().reduce((m, h) => { m[h.who] = (m[h.who] || 0) + 1; return m; }, {});
		if (hurt.Edda) bad(`one who ducks is struck ${hurt.Edda} times`);
		if ((hurt.Rolf || 0) !== 4) bad(`one who sits upright is struck ${hurt.Rolf || 0} times, not 4`);
		void to;
		const end = g.at(0), rest = V3(place.find(`${built.AREA}.Marks.Rest`));
		if (Math.hypot(end[0] - rest[0], end[2] - rest[2]) > 30) bad(`they get off at ${end.map(f1)}`);
		if (X.prop(g.char(0).$children.find((q) => q.$name === 'HumanoidRootPart'), 'Anchored')) bad('they are still held after the ride');
		if (attribute(g.char(0), 'ScenePose')) bad('they still sit after the ride');
		g.stop();
		return `aboard and off ${f1(t0)} s after the blast, the ride ${f1(t1)} s, from ${f1(Math.min(...high))} up to ${f1(Math.max(...high))}; struck: ${JSON.stringify(hurt)}`;
	},
	alone() { return whole('one who hides', [{ hides: true, press: 7, cuts: true }], { most: 420, stones: 6, deaths: 1 }); },
	blind() { return whole('one who never hides', [{ hides: false, press: 7, cuts: true }], { most: 900, stones: 99, deaths: 99, told: true }); },
	two() { return whole('two who hide', [{ hides: true, press: 7, cuts: true, side: -1.3 }, { hides: true, press: 7, side: 1.3 }], { most: 380, stones: 9, deaths: 1 }); },
	/* A second run in the same server. */
	again() {
		const shot = () => ['Stations.Bridge', 'Stations.Boulder', 'Stations.Cart', 'Stations.Fallen', 'Ride.Wagon', 'Ride.FallenBeam', 'Stations.Tongue1', 'Stations.HoldRope'].map((n) => X.partsOf(place.find(`${built.AREA}.${n}`)).map((p) => [...V3(p), X.prop(p, 'Transparency'), X.prop(p, 'CanCollide')].map((v) => typeof v === 'number' ? v.toFixed(2) : v).join()).join('|'));
		const a = pit([{ still: true }]); a.start(); a.run(0.5);
		const first = shot(); a.dev('wake');
		for (const name of ['bridge', 'crane', 'rock']) { a.dev('open', name); a.run(4); }
		a.dev('open', 'blast'); a.run(2);
		const changed = shot().filter((v, i) => v !== first[i]).length;
		if (changed < 4) bad(`only ${changed} things of the pit are changed by a run`);
		a.stop();
		if (place.luau('return workspace:FindFirstChild("Overseer") ~= nil')[0]) bad('he is still there when the run is over');
		const b = pit([{ still: true }]); b.start(); b.run(0.5);
		shot().forEach((v, i) => { if (v !== first[i]) bad(`thing ${i} is not as it was built in the second run`); });
		if (['bridge', 'points', 'rock', 'blast'].some((w) => b.done(w))) bad(`the second run begins with ${b.state()}`);
		b.stop();
		return `${changed} things changed, and all as built again`;
	},
};
const V3 = (p) => { const c = X.cframeOf(p); return [c.X, c.Y, c.Z]; };
const bots = (g) => g.who.map((w, i) => `${w.p.$name}: ${g.at(i).map(f1).join(',')} (${f1(track.near(g.at(i))[0])} along) ${place.get(w.bot, 'why')} hid ${f1(place.get(w.bot, 'hid'))} stones ${place.get(w.bot, 'stones')} deaths ${w.deaths}`).join(' | ');

/* From the gate to the gate. */
function whole(name, hows, limit) {
	const g = pit(hows);
	g.start();
	const marks = [], seen = {};
	const t = g.run(limit.most, (now) => {
		const s = g.state();
		for (const k of ['bridge', 'points', 'rock', 'blast']) if (!seen[k] && g.done(k)) { seen[k] = now; marks.push(`${k} ${now.toFixed(0)}`); }
		if (!seen.ride && attribute(place.find(built.AREA), 'RideAt')) { seen.ride = now; marks.push(`ride ${now.toFixed(0)}`); }
		if (say && Math.abs(now % 15) < 0.03) console.log(`  ${now.toFixed(0)} s  ${s}  ${bots(g)}`);
		return !g.notes().includes('DONE');
	});
	const stones = g.who.reduce((n, w) => n + place.get(w.bot, 'stones'), 0), deaths = g.who.reduce((n, w) => n + w.deaths, 0);
	if (!g.notes().includes('DONE') && !limit.told) bad(`${name}: not out after ${limit.most} s: ${g.state()} ${bots(g)}`);
	if (say || stones > limit.stones) for (const w of g.who) console.log(`  ${w.p.$name}: ${(place.toJS(place.get(w.bot, 'log')) || []).join('; ')}`);
	if (stones > limit.stones) bad(`${name}: stone ${stones} times`);
	if (deaths > limit.deaths) bad(`${name}: taken ${deaths} times`);
	g.stop();
	return `${name}: ${g.notes().includes('DONE') ? `out after ${t.toFixed(0)} s` : `NOT out after ${limit.most} s`} (${marks.join(', ')}), stone ${stones} times, taken ${deaths}, hid ${g.who.map((w) => f1(place.get(w.bot, 'hid'))).join(' and ')} s`;
}

for (const name of Object.keys(scenes)) {
	if (only.length && !only.includes(name)) continue;
	const t = Date.now();
	let text;
	try { text = scenes[name](); } catch (e) { bad(`${name}: ${e.stack || e}`); text = ''; }
	console.log(`${name.padEnd(9)} ${text}   [${((Date.now() - t) / 1000).toFixed(1)} s]`);
}
console.log(`${wrong.length ? `${wrong.length} WRONG` : 'pit_play: all well'}   (${((Date.now() - began) / 1000).toFixed(0)} s)`);
process.exit(wrong.length ? 1 : 0);

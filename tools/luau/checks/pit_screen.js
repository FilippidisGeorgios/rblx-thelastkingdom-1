'use strict';
/*
	checks/pit_screen.js - the Great Pit as ONE PLAYER'S SCREEN shows it, without Studio: the whole real client is started in the pit
	that tools/BuildPit.luau makes, and what the server would say is said to it.

		node tools/luau/checks/pit_screen.js [scene ...]          exit code 1 when something is wrong
		scenes: him moves push stone others taken ride blast      (none named: all)

	Controllers: OverseerController (he, his mast, his light, the statues at his feet), PitController (what moves, whoever pushes),
	StoneController (turning to stone), RideController (the way out), CaughtController (the hook).
*/
const X = require('../roblox.js');
const { build, V } = require('./pit_place.js');
const { remotes, bodiesFollow } = require('../theatre.js');

const wrong = [], bad = (text) => { wrong.push(text); console.log(`WRONG  ${text}`); };
const errors = new Set();
const built = build({ side: 'client', seed: 4, body: true, bad, parts: 'shelf earth road timber stations things ride body', print: (kind, text, trace) => { if (kind === 'error' && !errors.has(text)) { errors.add(text); bad(`${text}${trace ? `\n${trace}` : ''}`); } } });
const { place, num, track, AREA, attribute } = built;
const solids = built.standing().filter((p) => X.prop(p, 'CanCollide'));
built.kit.solid(built.standing());
place.luau('for _, s in game:GetService("Players").LocalPlayer.PlayerScripts:GetChildren() do if s.Name:find("^Build") or s.Name:find("^Pose") then s:Destroy() end end');
remotes(place);
bodiesFollow(place);
place.boot();
const [me, root, humanoid, camera] = place.luau(`
	local p = game:GetService("Players").LocalPlayer
	p:LoadCharacter()
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	return p, p.Character.PrimaryPart, p.Character:FindFirstChildOfClass("Humanoid"), workspace.CurrentCamera
`);
const character = X.prop(me, 'Character');
const [pushes] = place.luau('return function(h, way) h:Move(way, false) end');
const [Overseer, Pit, Stone, Ride] = place.luau(`
	local C = game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers
	return require(C.OverseerController), require(C.PitController), require(C.StoneController), require(C.RideController)
`);
const state = (controller, ...keys) => place.get(place.call(place.get(controller, 'state'))[0], ...keys);
const now = () => place.luau('return workspace:GetServerTimeNow()')[0];
const say = (thing, name, value) => place.luau('local t, n, v = ... t:SetAttribute(n, v)', thing, name, value);
const event = (name, told) => place.fire(place.luau('return game:GetService("ReplicatedStorage").Remotes[(...)].OnClientEvent', name)[0], place.toLua(told));
const area = place.find(AREA), find = (p) => place.find(`${AREA}.${p}`), body = (p) => X.prop(find(p), 'PrimaryPart');
const at = (p) => V(X.cframeOf(p).Position), finite = (c) => [c.X, c.Y, c.Z, c.$00, c.$01, c.$02, c.$10, c.$11, c.$12, c.$20, c.$21, c.$22].every(Number.isFinite);
const upright = (p) => new X.CFrame(...p, 1, 0, 0, 0, 1, 0, 0, 0, 1);
const far = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);
const asked = () => place.sent.filter((s) => /RequestPit$/.test(s.remote)).map((s) => place.toJS(s.args[0]));
// what the server and the arithmetic know
const [api] = place.luau(`
	local R = game:GetService("ReplicatedStorage")
	local P, Track, Lamp, PitMoves = require(R.Config.Pit), require(R.Shared.World.Track), require(R.Shared.World.Lamp), require(R.Shared.World.PitMoves)
	local road, shape = Track.spiral(P), Track.shape(P)
	local ride = Track.ride(P, road)
	local model, state, seq = nil, nil, 0
	local cartS = P.Cart.Start
	local function pose(t) return Lamp.pose(P, road, state, t, road:at(cartS).Position.Y) end
	return {
		-- he comes; what he begins to do from where he is
		come = function()
			model = game:GetService("ServerStorage").Assets.Undead.the_overseer:Clone()
			model.Name = "Overseer"
			local home, yaw = Lamp.home(P), math.rad(-52)
			state = { mode = "Still", t = workspace:GetServerTimeNow(), yaw = yaw, from = home, lamp = Vector3.new(home.X, 3, home.Z) + Lamp.way(yaw) * P.Lamp.Before }
			Lamp.write(model, state)
			model.Parent = workspace
			return model
		end,
		does = function(mode, a, more)
			local t = workspace:GetServerTimeNow()
			local p = pose(t)
			local was = state.s
			state = { mode = mode, t = t, yaw = Lamp.wrap(p.yaw), from = p.feet, lamp = p.lamp, seq = state.seq, red = more and more.red or nil }
			if mode == "Round" then state.spin = -2 * math.pi / (a or 7)
			elseif mode == "Point" then state.to = math.rad(a or 90)
			elseif mode == "Fetch" then state.s = a state.stand = Lamp.stand(P, shape, road:at(a).Position)
			elseif mode == "Take" or mode == "Search" then state.s = a or was end
			Lamp.write(model, state)
			return if mode == "Fetch" then Lamp.comes(P, state) elseif mode == "Back" then Lamp.returns(P, state) else 0
		end,
		pose = function() local p = pose(workspace:GetServerTimeNow()) return p.feet, p.lamp, p.beam, p.near, p.fan end,
		aim = function(point) -- his light on a place, for good
			local t = workspace:GetServerTimeNow()
			local yaw = Lamp.azimuth(P, point)
			local home = Lamp.home(P)
			state = { mode = "Still", t = t - 5, yaw = yaw, from = home, lamp = home, seq = state.seq }
			state.lamp = pose(t).lamp
			Lamp.write(model, state)
		end,
		cart = function(s, v, to) local t = workspace:GetServerTimeNow() cartS = s PitMoves.writeCart(workspace.Gameplay.Battleground.Decorations.Area5.Pit, { s = s, u = 0, v = v, t = t, to = to or s }) end,
		passes = function(deg) return PitMoves.passes(P, road, ride, deg) end,
		wagon = function(t) local c = PitMoves.wagon(P, ride, t, workspace:GetServerTimeNow()) return c end,
		seat = function(c, i) return c * PitMoves.seat(P, i, P.Ride.Sits) end,
	}
`);
const call = (name, ...a) => place.call(place.get(api, name), ...a);
const you = { at: [-150, 5, -1030], yaw: 0, held: true, move: null, camera: true };
/* They stand where they are put (`held`), or are where the client has carried them. */
function step(dt = 1 / 60) {
	const a = you.yaw * Math.PI / 180, cs = Math.cos(a), sn = Math.sin(a);
	if (you.held) place.set(root, 'CFrame', new X.CFrame(...you.at, cs, 0, sn, 0, 1, 0, -sn, 0, cs)); else you.at = at(root);
	place.call(pushes, humanoid, you.move ? new X.Vector3(...you.move) : new X.Vector3(0, 0, 0));
	if (you.camera) place.set(camera, 'CFrame', new X.CFrame(you.at[0], you.at[1] + 1.6, you.at[2], cs, 0, sn, 0, 1, 0, -sn, 0, cs));
	place.run(dt);
}
function run(seconds, each) { for (let t = 0; t < seconds - 1e-9; t += 1 / 60) { step(); if (each && each(t) === false) return t; } return seconds; }
const onRoad = (s, side, up = 3) => track.by(s, side, up), aimAt = (p) => { you.yaw = Math.atan2(-(p[0] - you.at[0]), -(p[2] - you.at[2])) * 180 / Math.PI; };
const parts = (name) => { const list = []; (function walk(i) { for (const c of i.$children) { if (c.$name === name) list.push(c); walk(c); } })(place.service('Workspace')); return list; };
let him = null;
// (nothing carries a body's limbs with it here but this)
function comes() { if (!him) { call('cart', num('Cart', 'Start'), 0); [him] = call('come'); place.world.steppers.push(() => place.solveJoints(X.prop(him, 'PrimaryPart'))); run(0.6); } return him; }

const scenes = {
	/* He is where the arithmetic says, with his mast and his lamp; the light stands in it; it goes out while he bends over somebody. */
	him() {
		comes();
		if (!state(Overseer, 'model')) { bad('the screen has not found him'); return ''; }
		const lamp = X.prop(place.luau('return (...).Lamp', him)[0], 'PrimaryPart') || place.luau('return (...).Lamp.Body', him)[0], mast = place.luau('return (...).Mast.Body', him)[0], hips = place.luau('return (...).HumanoidRootPart', him)[0];
		const light = place.luau('return workspace:FindFirstChild("TLK_LampLight")')[0];
		if (!light) { bad('he has no light'); return ''; }
		const cones = () => { let n = 0, on = 0; (function walk(i) { for (const c of i.$children) { if (X.isA(c, 'SpotLight')) { n++; if (X.prop(c, 'Enabled')) on++; } walk(c); } })(light); return [n, on]; };
		const round = () => X.prop(light.$children.find((c) => X.isA(c, 'PointLight')), 'Brightness');
		let off = 0, tip = 0, jump = 0, last = null, odd = 0;
		const watch = (secs) => run(secs, () => {
			const [feet, l] = call('pose').map((v) => (v && v.X !== undefined ? V(v) : v)), c = X.cframeOf(hips);
			if (!finite(c) || !finite(X.cframeOf(mast)) || !finite(X.cframeOf(lamp))) { odd++; return; }
			off = Math.max(off, far(at(lamp), l)); tip = Math.max(tip, Math.abs(far(at(mast), at(lamp)) - num('Overseer', 'Chain')));
			if (Math.hypot(at(hips)[0] - feet[0], at(hips)[2] - feet[2]) > 9) bad(`his body is ${Math.hypot(at(hips)[0] - feet[0], at(hips)[2] - feet[2]).toFixed(1)} studs beside his feet`);
			if (last) jump = Math.max(jump, far(at(lamp), last)); last = at(lamp);
		});
		watch(1);
		const [cones0, lit0] = cones(); if (cones0 !== 4 || lit0 !== 4) bad(`of ${cones0} cones ${lit0} are lit`);
		call('does', 'Round', 7); watch(7);
		const steps = state(Overseer, 'steps');
		const [whole] = call('does', 'Fetch', 325); watch(whole);
		if (state(Overseer, 'steps') - steps < 1 && whole > 3) bad('he comes without a step');
		watch(0.6);
		if (cones()[1] !== 0) bad('the fan burns on while the lamp hangs over somebody'); if (!(round() > 3)) bad(`the light round the lamp is ${round()}`);
		// his friend hangs on the hook, and stands at his feet afterwards
		const [statue] = place.luau('return require(game:GetService("ReplicatedStorage").Shared.World.StoneSkin).copy(...)', character);
		if (statue.$children.length < 10) bad(`a statue has only ${statue.$children.length} pieces`);
		call('does', 'Take', 325); place.call(place.get(Overseer, 'hang'), statue); watch(2.4);
		const pivot = V(place.luau('return (...):GetPivot().Position', statue)[0]), hook = at(lamp); hook[1] -= num('Overseer', 'Hook');
		if (Math.hypot(pivot[0] - hook[0], pivot[2] - hook[2]) > 1.6 || pivot[1] > hook[1] - 1.5 || pivot[1] < hook[1] - 3.2) bad(`who is taken hangs at ${pivot.map((v) => v.toFixed(1))}, the hook at ${hook.map((v) => v.toFixed(1))}`);
		const [back] = call('does', 'Back'); watch(back);
		if (cones()[1] !== 4) bad('the fan does not come back');
		call('does', 'Round', 7); watch(1.5);
		const stands = V(place.luau('return (...):GetPivot().Position', statue)[0]), r = Math.hypot(stands[0], stands[2] + 1105);
		if (state(Overseer, 'stood') !== 1 || Math.abs(r - num('Statues', 'Round')) > 0.2) bad(`the statue stands ${r.toFixed(1)} from the middle, ${state(Overseer, 'stood')} stand`);
		for (let i = 0; i < num('Statues', 'Most') + 1; i++) { const [c] = place.luau('return require(game:GetService("ReplicatedStorage").Shared.World.StoneSkin).copy(...)', character); place.call(place.get(Overseer, 'hang'), c); run(0.05); }
		run(1.2); if (state(Overseer, 'stood') !== num('Statues', 'Most')) bad(`${state(Overseer, 'stood')} statues stand`);
		if (odd) bad(`he was nowhere in ${odd} pictures`); if (off > 1.2) bad(`the lamp hangs up to ${off.toFixed(1)} studs beside its place`); if (tip > 0.6) bad(`the tip of the mast is up to ${tip.toFixed(1)} off the chain`); if (jump > 1.4) bad(`the lamp jumps ${jump.toFixed(1)} studs in one picture`);
		return `the lamp ${off.toFixed(2)} beside its place at most, ${jump.toFixed(2)} in one picture; ${state(Overseer, 'steps')} steps`;
	},
	/* Every thing that moves goes where it should, evenly, and the wheels turn. */
	moves() {
		you.at = onRoad(150, -4); run(1.2);
		if (state(Pit, 'movers') < 11) bad(`the screen moves only ${state(Pit, 'movers')} things`);
		if (state(Pit, 'wheels') !== 16) bad(`${state(Pit, 'wheels')} pieces of wheels turn, not 16`);
		const gap = (p, c) => far(at(body(p)), V(c.Position)), out = [];
		const turned = (a, b) => place.luau('local a, b = ... local _, w = (a:Inverse() * b):ToAxisAngle() return math.deg(w)', a, b)[0];
		// the winch, the bridge
		const drum0 = X.cframeOf(body('Stations.Winch.Drum')); let deg = 0, last = drum0;
		say(area, 'Winch', 0); say(area, 'WinchAt', now()); say(area, 'WinchRate', 1 / num('Bridge', 'Seconds'));
		run(num('Bridge', 'Seconds') * 0.9, () => { const c = X.cframeOf(body('Stations.Winch.Drum')); deg += turned(last, c); last = c; });
		if (Math.abs(deg - 0.9 * 4 * 360) > 60) bad(`the drum has turned ${deg.toFixed(0)} degrees`);
		const upright = V(X.cframeOf(body('Stations.Bridge')).LookVector);
		say(area, 'BridgeAt', now()); run(num('Bridge', 'Falls') + 1.2);
		const lies = attribute(find('Stations.Bridge'), 'Lies'); if (gap('Stations.Bridge', lies) > 0.1) bad(`the bridge lies ${gap('Stations.Bridge', lies).toFixed(2)} beside its place`);
		if (Math.abs(upright[1]) < 0.7) bad('the bridge did not stand before it fell');
		// the lever and the points
		say(area, 'LeverAt', now()); run(num('Crane', 'Turns') + 1);
		for (const i of [1, 2]) { const t = `Stations.Tongue${i}`, w = turned(X.cframeOf(body(t)), attribute(find(t), 'Main')); if (w > 0.5) bad(`tongue ${i} lies ${w.toFixed(1)} degrees off`); }
		// the rope: bucket and rock
		const rock0 = at(body('Stations.Boulder')); let quick = 0, was = rock0;
		say(area, 'RopeAt', now()); run(6.5, () => { const p = at(body('Stations.Boulder')); quick = Math.max(quick, far(p, was)); was = p; });
		if (was[1] > num('Floor') + 5 || Math.hypot(was[0] - rock0[0], was[2] - rock0[2]) < 12) bad(`the rock rests at ${was.map((v) => v.toFixed(1))}`);
		if (quick > 1.6) bad(`the rock jumps ${quick.toFixed(1)} studs in one picture`);
		out.push(`the rock falls ${(rock0[1] - was[1]).toFixed(0)} studs`);
		// the cart: it goes as the server says, and its wheels with it
		const wheel = () => find('Stations.Cart').$children.find((c) => /^RamWheel/.test(c.$name));
		call('cart', 20, 11, 120); run(0.05); const from = at(body('Stations.Cart')); let w0 = X.cframeOf(wheel()), spun = 0, c0 = from, most = 0;
		run(3, () => { const c = X.cframeOf(wheel()), p = at(body('Stations.Cart')); spun += turned(w0, c); w0 = c; most = Math.max(most, far(p, c0)); c0 = p; });
		const gone = far(c0, from); if (gone < 22 || gone > 36) bad(`the cart has gone ${gone.toFixed(1)} studs in 3 s`); if (most > 0.4) bad(`the cart jumps ${most.toFixed(2)} studs`);
		const want = gone / 0.95 * 180 / Math.PI; if (Math.abs(spun - want) > want * 0.12) bad(`its wheels have turned ${spun.toFixed(0)} degrees of ${want.toFixed(0)}`);
		const ends = at(wheel()), cart = at(body('Stations.Cart')); if (far(ends, cart) > 6) bad(`a wheel is ${far(ends, cart).toFixed(1)} studs from the cart`);
		out.push(`the cart ${gone.toFixed(1)} studs, its wheels ${spun.toFixed(0)} degrees`);
		for (const n of ['BridgeAt', 'LeverAt', 'RopeAt']) say(area, n, undefined); say(area, 'Winch', 0); say(area, 'WinchRate', 0); call('cart', num('Cart', 'Start'), 0); run(0.4);
		if (gap('Stations.Bridge', lies) < 3) bad('in a new run the bridge lies there already');
		return out.join('; ');
	},
	/* Whoever walks against its back pushes it: the server hears of it, he goes as fast as it does; before it one is shoved aside. */
	push() {
		const s = 60; call('cart', s, 11, 300); const L = num('Cart', 'Size').Z / 2;
		you.held = false; place.set(root, 'CFrame', upright(onRoad(s - L - 1.5, 1.2))); you.camera = true;
		place.sent.length = 0; const moved = []; let furthest = 0;
		run(2.4, (t) => {
			const f = track.at(track.near(at(root))[0]); you.move = f.way.map((v, k) => (k === 1 ? 0 : v)); aimAt(you.at.map((v, k) => v + f.way[k] * 5));
			const w = V(X.prop(humanoid, 'MoveDirection')), speed = Math.hypot(w[0], w[2]) * X.prop(humanoid, 'WalkSpeed');
			// (the offline place has no physics: he is carried as his feet would carry him)
			place.set(root, 'CFrame', upright([at(root)[0] + w[0] * X.prop(humanoid, 'WalkSpeed') / 60, track.by(track.near(at(root))[0], 0, 3)[1], at(root)[2] + w[2] * X.prop(humanoid, 'WalkSpeed') / 60]));
			if (t > 1.2) moved.push(speed);
			furthest = Math.max(furthest, Math.abs(track.near(at(body('Stations.Cart')))[0] - L - track.near(at(root))[0]));
		});
		const told = asked().filter((a) => a.kind === 'push'), mean = moved.reduce((a, b) => a + b, 0) / Math.max(1, moved.length);
		if (told.length < 10 || told.length > 26 || !told.every((a) => a.on === true)) bad(`in 2.4 s it says ${told.length} times that he pushes`);
		if (mean < 8 || mean > 14) bad(`he walks ${mean.toFixed(1)} studs a second behind a cart that goes 11`);
		if (furthest > 4) bad(`he is up to ${furthest.toFixed(1)} studs behind it`);
		const [, side] = track.near(at(root)); if (Math.abs(side) > 2) bad(`he walks ${side.toFixed(1)} beside its middle`);
		place.sent.length = 0; you.move = null; run(0.3);
		const off = asked().filter((a) => a.kind === 'push'); if (off.length !== 1 || off[0].on !== false) bad(`when he stops, it says so ${off.length} times`);
		if (Math.abs(X.prop(humanoid, 'MaxSlopeAngle') - num('Slope')) > 0.01) bad(`in the pit he climbs ${X.prop(humanoid, 'MaxSlopeAngle')} degrees`);
		// before it
		call('cart', 100, 11, 300); place.set(root, 'CFrame', upright(onRoad(100 + L - 0.5, 0.6))); let inside = 0;
		run(1.2, () => { const c = X.cframeOf(body('Stations.Cart')), p = place.luau('local c, p = ... return c:PointToObjectSpace(p)', c, X.cframeOf(root).Position)[0]; if (Math.abs(p.X) < 2.5 && p.Z > -L + 0.3 && p.Z < 0) inside++; });
		if (inside > 6) bad(`the cart goes through him for ${inside} pictures`);
		const aside = track.near(at(root))[1]; if (aside > -2.4) bad(`he is shoved to ${aside.toFixed(1)}`);
		you.held = true; call('cart', num('Cart', 'Start'), 0); you.at = [-150, 30, -900]; run(0.4); if (X.prop(humanoid, 'MaxSlopeAngle') < 80) bad('outside of the pit he still climbs no more');
		return `${told.length} words in 2.4 s, ${mean.toFixed(1)} studs a second behind it, shoved to ${aside.toFixed(1)}`;
	},
	/* His light on me: grey, heavy, then stone by the server's word; E, again and again; flesh. */
	stone() {
		comes(); say(area, 'ShownAt', now() - 60); call('cart', num('Cart', 'Start'), 0);
		you.held = true; you.at = onRoad(120, 3.2); call('aim', new X.Vector3(...you.at)); you.at = [-150, 5, -1010]; run(1);
		if (state(Stone, 'over') > 0) bad('it comes over him where the light is not');
		// out in the light
		const lit = onRoad(120, 3.2); you.at = lit; you.move = [1, 0, 0]; let whole = null, slow = 9;
		run(0.6, (t) => { const o = state(Stone, 'over'); slow = Math.min(slow, Math.hypot(...V(X.prop(humanoid, 'MoveDirection')))); if (o > 0.96 && whole === null) whole = t; });
		if (whole === null || Math.abs(whole - num('Stone', 'After')) > 0.12) bad(`it is over him after ${whole} s`);
		if (Math.abs(slow - num('Stone', 'Slow')) > 0.08) bad(`with it on him he walks ${slow.toFixed(2)} of his speed`);
		if (!(state(Stone, 'rim') > 15)) bad(`only ${state(Stone, 'rim')} pieces of rock are on the rim`);
		const tone = () => place.luau('local t = game:GetService("Lighting"):FindFirstChild("TLK_Stone") return t and t.Enabled and t.Saturation or 0')[0];
		if (tone() > -0.8) bad(`the colours have gone only to ${tone().toFixed(2)}`);
		// back into the dark: it goes again
		you.at = [-150, 5, -1010]; run(0.7); if (state(Stone, 'over') > 0.02 || tone() < -0.3) bad('out of the light it stays');
		run(0.8); if (state(Stone, 'rim') > 0) bad('out of the light the rock stays');
		// stone
		you.at = lit; run(0.45); say(character, 'Cracks', 0); say(character, 'Stone', now()); you.move = null; run(0.4);
		if (!state(Stone, 'asking')) bad('nothing asks for E');
		const ring = () => { const g = place.luau('local g = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("StonePress") return g and g:FindFirstChild("Prompt", true)')[0]; return g ? X.prop(g, 'Visible') : false; };
		if (!ring()) bad('the ring round the E is not seen');
		place.sent.length = 0; let last = 0; const rims = [state(Stone, 'rim')];
		const beganAt = now();
		for (let i = 0; i < num('Stone', 'Presses') + 6; i++) { place.call(place.get(Stone, 'press')); run(0.12); const n = asked().filter((a) => a.kind === 'press').length; if (n > last) { last = n; say(character, 'Cracks', n); } rims.push(state(Stone, 'rim')); if (n >= num('Stone', 'Presses')) break; }
		const took = now() - beganAt; if (last < num('Stone', 'Presses')) bad(`only ${last} presses were said`);
		if (rims.some((r, i) => i && r > rims[i - 1])) bad('pieces come back to the rim while he breaks out'); if (rims[rims.length - 1] > 2) bad(`with the last press ${rims[rims.length - 1]} pieces are still there`);
		say(character, 'StoneSafe', now() + 1.6); say(character, 'Cracks', undefined); say(character, 'Stone', undefined); run(0.3);
		const chips = parts('Chip').length; if (chips < 10) bad(`${chips} pieces of stone fly`);
		if (state(Stone, 'over') > 0.2) bad('he is safe for a moment, but it comes over him'); run(1.1); if (ring()) bad('the ring stays'); if (tone() < -0.05) bad('the colours do not come back');
		you.at = [-150, 5, -1010]; run(3.2); if (parts('Chip').length) bad('the pieces lie there for ever');
		return `over him after ${whole && whole.toFixed(2)} s, ${slow.toFixed(2)} of his speed; ${last} presses in ${took.toFixed(1)} s, the rim ${rims[0]} -> ${rims[rims.length - 1]}`;
	},
	/* A friend, and one of the dead, are stone; and as they were again. */
	others() {
		comes();
		const [friend] = place.luau(`
			local m = Instance.new("Model") m.Name = "Friend"
			for i, n in { "HumanoidRootPart", "UpperTorso", "Head", "LeftHand" } do local p = Instance.new("MeshPart") p.Name = n p.Anchored = true p.Size = Vector3.one p.Color = Color3.fromRGB(200, 120, 90) p.Material = Enum.Material.Plastic p.TextureID = "rbxassetid://1" p.Transparency = n == "HumanoidRootPart" and 1 or 0 p.CFrame = CFrame.new(-140, 4 + i, -1012) if n == "Head" then Instance.new("Decal").Parent = p end p.Parent = m end
			m.PrimaryPart = m.HumanoidRootPart Instance.new("Humanoid").Parent = m Instance.new("Shirt").Parent = m
			m.Name = "SpawnedUnit" m.Parent = workspace
			return m
		`);
		const read = () => place.luau('local m = ... local t = m.Head return t.Material.Name, t.TextureID, math.round(t.Color.R * 255), t:FindFirstChildOfClass("Decal") ~= nil, m:FindFirstChildOfClass("Shirt") ~= nil, m.HumanoidRootPart.Material.Name', friend);
		run(0.4); const before = read().join();
		say(friend, 'Stone', now()); run(0.8); const as = read(); if (as[0] !== 'Slate' || as[1] !== '' || as[3] || as[4] || as[5] === 'Slate') bad(`as a stone he is ${as.join()}`);
		say(friend, 'Stone', undefined); run(0.4); if (read().join() !== before) bad(`afterwards he is ${read().join()}, before ${before}`);
		say(friend, 'Stone', now()); run(0.3); event('PitEvent', { kind: 'shatter', at: new X.Vector3(-140, 6, -1012), size: 1 }); place.luau('(...):Destroy()', friend); run(0.3);
		if (state(Stone, 'bodies') !== 0) bad('one who is gone is still remembered'); if (parts('Chip').length < 10) bad('nothing flies when he goes to pieces'); run(3.4);
		return as.slice(0, 2).join(' ');
	},
	/* The hook has me: my eyes go up to his. */
	taken() {
		comes(); you.held = true; you.camera = true; you.at = onRoad(325, 1); aimAt([0, 0, -1105]); run(0.3);
		const [whole] = call('does', 'Fetch', 325); say(character, 'Cracks', 0); say(character, 'Stone', now()); run(whole); you.camera = false;
		call('does', 'Take', 325); say(character, 'Caught', 'overseer'); event('CaughtEvent', { kind: 'overseer', by: him, seconds: num('Lamp', 'Take') });
		const head = place.luau('return (...).Head', him)[0]; const eyes = []; let last = null, jump = 0;
		run(num('Lamp', 'Take') + 0.1, () => { const c = X.cframeOf(camera); if (!finite(c)) { bad('the eyes are nowhere'); return false; } eyes.push(far(at(camera), at(head))); if (last) jump = Math.max(jump, far(at(camera), last)); last = at(camera); });
		const nearest = Math.min(...eyes), end = eyes[eyes.length - 8]; if (eyes[0] < 20 || end > 12 || nearest < 2.5) bad(`the eyes come from ${eyes[0].toFixed(1)} to ${end.toFixed(1)} studs before his head (nearest ${nearest.toFixed(1)})`);
		if (jump > 4) bad(`the eyes jump ${jump.toFixed(1)} studs in one picture`);
		if (!place.luau('return workspace:FindFirstChild("TLK_Statue") ~= nil')[0]) bad('no statue hangs on the hook');
		say(character, 'Caught', undefined); say(character, 'Cracks', undefined); say(character, 'Stone', undefined);
		const [back] = call('does', 'Back'); run(back + 0.1); call('does', 'Round', 7); run(1.3);
		if (state(Stone, 'rim') > 0) bad('the rock stays round the eyes'); if (state(Stone, 'asking')) bad('E is asked for still');
		const seen = place.luau('local s = workspace:FindFirstChild("TLK_Statue") local p = s and s:FindFirstChildWhichIsA("BasePart") return p and p.LocalTransparencyModifier')[0]; if (seen !== 0) bad(`his own statue is not seen at his feet (${seen})`);
		you.camera = true; return `from ${eyes[0].toFixed(0)} to ${end.toFixed(1)} studs before his face, ${jump.toFixed(2)} in one picture`;
	},
	/* The ride: carried, turned, ducking, warned. */
	ride() {
		comes(); you.held = false; you.camera = false; place.set(camera, 'CameraType', place.luau('return Enum.CameraType.Custom')[0]);
		place.set(root, 'Anchored', true); say(character, 'ScenePose', 'ride'); say(character, 'Rides', 1); run(0.6);
		const [w0] = call('wagon', undefined), [s0] = call('seat', w0, 1); if (far(at(root), V(s0.Position)) > 0.05) bad(`he sits ${far(at(root), V(s0.Position)).toFixed(2)} beside his place`);
		const began = now(); say(area, 'BlastAt', began - 9); say(area, 'RideAt', began); call('does', 'Ride', undefined, place.toLua({ red: true }));
		let off = 0, turnedBy = 0, yaw = null, way = null, bodyBy = 0, sparks = 0; const beats = [717, 621, 462, 402].map((d) => call('passes', d)[0]);
		const words = []; const word = () => place.luau('local g = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("BigWord") local w = g and g:FindFirstChild("Word") return w and w.TextTransparency < 0.5 and w.Text or ""')[0];
		let was = '';
		const yawOf = (c) => Math.atan2(-V(c.LookVector)[0], -V(c.LookVector)[2]), part = (a) => ((a + Math.PI) % (2 * Math.PI) + 2 * Math.PI) % (2 * Math.PI) - Math.PI;
		run(num('Ride', 'Seconds'), (t) => {
			const [c] = call('wagon', began), [s] = call('seat', c, 1); off = Math.max(off, far(at(root), V(s.Position)));
			const y = yawOf(X.cframeOf(camera)), b = yawOf(c); if (yaw !== null) { turnedBy += part(y - yaw); bodyBy += part(b - way); } yaw = y; way = b;
			const h = word(); if (h && h !== was) words.push([h, t]); was = h;
			const near = beats.some((q) => Math.abs(t - q) < 0.7); if ((attribute(me, 'Crouching') === true) !== near) say(me, 'Crouching', near ? true : undefined);
			const line = V(X.cframeOf(body('Ride.Wagon')).Position); if (far(line, V(c.Position)) > 3.2) bad(`the cart is ${far(line, V(c.Position)).toFixed(1)} studs beside its line at ${t.toFixed(1)} s`);
			sparks = Math.max(sparks, parts('Sparks').filter((e) => X.prop(e, 'Enabled')).length);
			return wrong.length < 12;
		});
		if (off > 0.05) bad(`he sits up to ${off.toFixed(2)} studs beside his place`);
		if (Math.abs(turnedBy - bodyBy) > 0.06) bad(`the eyes have turned ${(turnedBy * 57.3).toFixed(0)} degrees, the cart ${(bodyBy * 57.3).toFixed(0)}`);
		const ducks = words.filter((w) => w[0] === place.get(place.get(built.cfg, 'Words'), 'Duck')); if (ducks.length !== 4) bad(`he is warned ${ducks.length} times: ${JSON.stringify(words)}`);
		ducks.forEach((w, i) => { const before = beats[i] - w[1]; if (before < 0.9 || before > 1.3) bad(`warned ${before.toFixed(2)} s before beat ${i + 1}`); });
		if (!sparks) bad('no sparks in the bends'); if (!state(Ride, 'wind') && num('Ride', 'Seconds') < 1) bad('no wind'); if (state(Ride, 'passed') !== 4) bad(`${state(Ride, 'passed')} things go by over his head`);
		event('PitEvent', { kind: 'blow', beat: 'arm' }); run(0.2);
		say(character, 'Rides', undefined); say(character, 'ScenePose', undefined); say(me, 'Crouching', undefined); place.set(root, 'Anchored', false); run(0.3);
		if (state(Ride, 'rides') || state(Ride, 'wind') || state(Ride, 'sparks')) bad('off the cart, the ride goes on for him');
		for (const n of ['BlastAt', 'RideAt']) say(area, n, undefined); you.held = true; you.camera = true; you.at = [-150, 5, -1010]; run(0.3);
		return `${off.toFixed(3)} beside his place at most; the eyes turned ${(turnedBy * 57.3).toFixed(0)} degrees with it; warned ${ducks.map((w, i) => (beats[i] - w[1]).toFixed(2)).join(' ')} s before`;
	},
	/* The fuse, and the powder. */
	blast() {
		comes(); const s = track.sAt(720) - num('Fuse', 'Stop'); call('cart', s, 0); you.at = onRoad(s - 11, 0); run(0.4);
		say(area, 'LitAt', now()); run(1); if (!state(Pit, 'fuse')) bad('no spark runs along the fuse');
		const spark = () => { const a = body('Stations.Cart').$children.find((c) => c.$name === 'TLK_Fuse' && X.isA(c, 'Attachment')); return a ? V(X.prop(a, 'CFrame').Position) : null; }, low = spark(); run(num('Fuse', 'Seconds') - 1.2); const high = spark();
		if (!low || !high || high[1] - low[1] < 1) bad(`the spark goes from ${low} to ${high}`);
		you.held = false; say(area, 'BlastAt', now()); event('PitEvent', { kind: 'blast', at: new X.Vector3(...onRoad(s, 0, 4)) }); run(0.1);
		const v = V(X.prop(root, 'AssemblyLinearVelocity')); if (Math.hypot(v[0], v[2]) < 20 || v[1] < 5) bad(`whoever stands beside it is thrown at ${v.map((q) => q.toFixed(0))}`);
		if (parts('Chip').length < 30) bad('the stones do not fly'); if (state(Pit, 'fuse')) bad('the fuse burns on');
		you.held = true; run(8.5); if (parts('Burst').length) bad('the fire of the blast stays'); if (parts('Chip').length) bad('its stones stay');
		for (const n of ['BlastAt', 'LitAt']) say(area, n, undefined); call('cart', num('Cart', 'Start'), 0); you.at = [-150, 5, -1010]; run(0.3);
		return `thrown at ${Math.hypot(v[0], v[2]).toFixed(0)} studs a second`;
	},
};

const only = process.argv.slice(2).filter((a) => !a.startsWith('--')), began = Date.now();
run(2);
for (const [name, play] of Object.entries(scenes)) {
	if (only.length && !only.includes(name)) continue;
	const t = Date.now();
	try { const said = play(); console.log(`${name.padEnd(8)} ${said}   (${((Date.now() - t) / 1000).toFixed(1)} s)`); } catch (e) { bad(`${name}: ${e.stack || e}`); }
}
void solids;
console.log(`${wrong.length ? `${wrong.length} things are wrong` : 'all well'} (${((Date.now() - began) / 1000).toFixed(0)} s)`);
process.exit(wrong.length ? 1 : 0);

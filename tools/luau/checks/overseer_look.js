'use strict';
/*
	checks/overseer_look.js - strips of how the Overseer of the Great Pit moves (Shared/Anim/OverseerMotion), without Studio: his
	skeleton is moved by the game's own module from the game's own Shared/World/Lamp, his skin is drawn by the offline camera.

		node tools/luau/checks/overseer_look.js <out.png> <script> [view=side|front|back|top|far|gate|mouth|kneel|rider] [every=0.4] [cols=5] [wide=360] [high=360] [pit=1] [cart=325]

	<script>: what he does, one after the other: "Round 4; Halt 0.8; Point 2 @120; Fetch 6 @325; Take 2.4; Search 4; Back 3; Kneel 4; Ride 20; Gone 6"
	(what, seconds, @ = degrees to point to, or how far along the road). The numbers of each picture are printed: how far each hand is from
	the mast, how far a foot slid while it stood. pit=1: in the pit itself (slower). rider: from a seat of the miners' cart, during "Ride"
	(duck=1: crouched). gone=1: without what the blast and the bucket have taken away.
*/
const path = require('node:path');
const { build } = require('./pit_place.js');
const { bodies } = require('../bodies.js');
const { look, png } = require('../look.js');
const X = require('../roblox.js');

const [file, script, ...rest] = process.argv.slice(2);
const o = { view: 'side', every: 0.4, cols: 5, wide: 360, high: 360, cart: 325, from: 0, red: '', ...Object.fromEntries(rest.map((a) => a.split('='))) };
for (const k of ['every', 'cols', 'wide', 'high', 'cart', 'from']) o[k] = Number(o[k]);
const built = build({ side: 'server', seed: 3, body: true, parts: o.pit ? 'shelf earth road timber stations things ride body' : 'body', bad: (t) => console.log('WRONG', String(t).slice(0, 500)) });
const { place, kit } = built;
const [api] = place.luau(`
	local cartS = ...
	local R = game:GetService("ReplicatedStorage")
	local P = require(R.Config.Pit)
	local Track, Lamp = require(R.Shared.World.Track), require(R.Shared.World.Lamp)
	local Clip, Motion = require(R.Shared.Anim.ClipPlayer), require(R.Shared.Anim.OverseerMotion)
	local road, shape = Track.spiral(P), Track.shape(P)
	local m = game.ServerStorage.Assets.Undead.the_overseer:Clone()
	m.Name = "dead_gravedigger" -- (whose skin this computer has)
	m.Parent = workspace
	local rig = Clip.rig(m)
	local s = Motion.new(rig, P)
	local home = Lamp.home(P)
	local cartY = road:at(cartS).Position.Y
	local yaw = math.rad(-52)
	local state = { mode = "Still", t = 0, yaw = yaw, from = home, lamp = Vector3.new(home.X, math.clamp(cartY + P.Lamp.Over, P.Lamp.Low, P.Lamp.High), home.Z) + Lamp.way(yaw) * P.Lamp.Before }
	local before
	local grip = {}
	local PitMoves = require(R.Shared.World.PitMoves)
	local ride = Track.ride(P, road)
	return {
		-- where the eyes of somebody in the miners' cart are, and a place before them
		rider = function(t, low)
			local c = PitMoves.wagon(P, ride, 0, t)
			local eye = c * PitMoves.seat(P, 3, P.Ride.Sits) * CFrame.new(0, 2.05 - (low or 0), 0)
			local at = eye * CFrame.new(0, 0.6, -10)
			return eye.X, eye.Y, eye.Z, at.X, at.Y, at.Z
		end,
		begin = function(mode, now, a)
			local p = Lamp.pose(P, road, state, now, cartY)
			local was = state.s
			state = { mode = mode, t = now, yaw = Lamp.wrap(p.yaw), from = p.feet, lamp = p.lamp }
			if mode == "Round" then state.spin = -2 * math.pi / 7
			elseif mode == "Halt" then state.spin = -2 * math.pi / 7
			elseif mode == "Point" then state.to = math.rad(a or 90)
			elseif mode == "Fetch" then state.s = a or cartS state.stand = Lamp.stand(P, shape, road:at(state.s).Position)
			elseif mode == "Take" or mode == "Search" then state.s = a or was or cartS end
		end,
		step = function(now, dt)
			local p = Lamp.pose(P, road, state, now, cartY)
			local way = before and (p.feet - before) or Vector3.zero
			before = p.feet
			local look = p.lamp + (if p.holds then Vector3.new(0, -4, 0) elseif p.near then Vector3.new(0, -9, 0) else Lamp.way(p.beam) * 40 + Vector3.new(0, -14, 0))
			local root, pose, mast, lamp = Motion.step(s, dt, { pose = p, way = if way.Magnitude > 0.001 then way else nil, look = look, now = now })
			Clip.write(rig, pose)
			m.HumanoidRootPart.CFrame = root
			m.Mast.Body.CFrame, m.Lamp.Body.CFrame = mast, lamp
			-- how far each hand is from the wood
			local chest = root * Clip.chest(rig, pose)
			local out = {}
			for _, side in { "Right", "Left" } do
				local wrist = (chest * Clip.link(rig, pose, side .. "UpperArm") * Clip.link(rig, pose, side .. "LowerArm") * rig.a0[side .. "Hand"]).Position
				local at = mast:PointToObjectSpace(wrist)
				out[side] = Vector3.new(at.X, at.Y, math.max(0, at.Z - P.Overseer.Mast) + math.min(0, at.Z)).Magnitude
			end
			local butt = (mast * CFrame.new(0, 0, P.Overseer.Mast)).Position
			local hips = root * Clip.link(rig, pose, "LowerTorso")
			local legs = {}
			for _, side in { "Right", "Left" } do
				local ankle = (hips * Clip.link(rig, pose, side .. "UpperLeg") * Clip.link(rig, pose, side .. "LowerLeg") * rig.a0[side .. "Foot"]).Position
				legs[side] = ankle.Y - s.feet[side].at.Y
			end
			return p.feet, out.Right, out.Left, butt.Y - Lamp.ground(P, butt.X, butt.Z), s.steps, legs.Right, legs.Left, p.yaw, (m.Head.CFrame).Position
		end,
		model = m,
	}
`, o.cart);
const model = place.get(api, 'model');
const own = []; (function walk(i) { for (const c of i.$children) { if (X.isA(c, 'BasePart') && !/^(HumanoidRootPart|LowerTorso|UpperTorso|Head|(Left|Right)(Upper|Lower)(Arm|Leg)|(Left|Right)(Hand|Foot))$/.test(c.$name) && X.prop(c, 'Transparency') < 0.9) own.push(c); walk(c); } })(model);
const skins = bodies(process.env.TLK_BODIES || path.join(process.env.TEMP || '/tmp', 'film'), { cell: 0.03 });
const hidden = (o.gone ? ['Stations.Fallen', 'Stations.Boulder', 'Stations.HoldRope', 'Stations.Cart', 'Ride.GoRope'] : []).flatMap((n) => X.partsOf(place.find(`${built.AREA}.${n}`)));
const around = o.pit ? X.partsOf(place.find(built.AREA)).filter((p) => X.prop(p, 'Transparency') < 0.9 && !hidden.includes(p)) : [];
/* the ground under him: his heap, as rings */
function heap() {
	const pos = [], nrm = [], idx = [];
	const P = (r, a) => { const h = place.luau('local r, a = ... local P = require(game.ReplicatedStorage.Config.Pit) return require(game.ReplicatedStorage.Shared.World.Lamp).ground(P, P.Centre.X + r, P.Centre.Z)', r, a)[0]; return [Math.cos(a) * r, h, -1105 + Math.sin(a) * r]; };
	const R = [0, 4, 8, 11, 15, 30, 48];
	const rows = R.map((r) => Array.from({ length: 24 }, (_, i) => P(r, i / 24 * 2 * Math.PI)));
	rows.forEach((row) => row.forEach((p) => { pos.push(...p); nrm.push(0, 1, 0); }));
	for (let i = 0; i + 1 < R.length; i++) for (let j = 0; j < 24; j++) { const a = i * 24 + j, b = i * 24 + (j + 1) % 24, c = a + 24, d = b + 24; idx.push(a, c, b, b, c, d); }
	return { pos: Float32Array.from(pos), nrm: Float32Array.from(nrm), idx: Uint32Array.from(idx), tone: [96, 90, 82] };
}
const ground = o.pit ? null : heap();
const acts = script.split(';').map((a) => { const w = a.trim().split(/\s+/); return { does: w[0], seconds: Number(w[1] || 1), at: w.find((q) => q[0] === '@') ? Number(w.find((q) => q[0] === '@').slice(1)) : undefined }; });
const dt = 1 / 30, pictures = [];
let t = 0, next = o.from, worst = { Right: 0, Left: 0 }, sunk = 0, legs = 0;
for (const act of acts) {
	place.call(place.get(api, 'begin'), act.does, t, act.at);
	for (let since = 0; since < act.seconds - 1e-9; since += dt) {
		t += dt;
		const [feet, r, l, butt, steps, lr, ll, yaw, head] = place.call(place.get(api, 'step'), t, dt);
		if (act.does !== 'Kneel' && act.does !== 'Ride') { worst.Left = Math.max(worst.Left, l); }
		worst.Right = Math.max(worst.Right, r); sunk = Math.min(sunk, butt); legs = Math.max(legs, Math.abs(lr), Math.abs(ll));
		if (t < next) continue;
		next += o.every;
		place.solveJoints(X.prop(model, 'PrimaryPart'));
		for (const n of ['Mast', 'Lamp']) place.solveJoints(X.prop(model.$children.find((c) => c.$name === n), 'PrimaryPart') || model.$children.find((c) => c.$name === n).$children.find((c) => c.$name === 'Body'));
		const F = [feet.X, feet.Y, feet.Z], w = [Math.cos(yaw), 0, Math.sin(yaw)], rt = [-w[2], 0, w[0]];
		const rel = (f, s, u) => [F[0] + w[0] * f + rt[0] * s, F[1] + u, F[2] + w[2] * f + rt[2] * s];
		const views = { side: [rel(2, 62, 24), rel(3, 0, 15), 40], left: [rel(2, -62, 24), rel(3, 0, 15), 40], front: [rel(62, 10, 14), rel(0, 0, 16), 40], back: [rel(-60, 24, 30), rel(0, 0, 14), 44], top: [rel(0, 1, 88), rel(1, 0, 0), 44], close: [rel(26, 12, 26), rel(0, 0, 22), 46], far: [[-60, 6, -1040], [F[0], F[1] + 14, F[2]], 50], gate: [[-96, 6, -1040], [F[0], F[1] + 14, F[2]], 50], mouth: [[69, -35.4, -1092], [67, -34, -1112], 78], kneel: [[40, -24, -1140], [62, -32, -1106], 60], beside: [[70, -34, -1122], [66, -33, -1106], 74] };
		if (o.view === 'rider') { const v = place.call(place.get(api, 'rider'), act.does === 'Ride' ? since : 0, o.duck ? 1.7 : 0); views.rider = [v.slice(0, 3), v.slice(3, 6), 72]; }
		const [from, to, fov] = views[o.view];
		const meshes = skins.stand(model);
		const picture = look({ width: o.wide, height: o.high, fov, from, to, even: 0.45, kit, parts: [...own, ...around], meshes: ground ? [...meshes, ground] : meshes, ground: o.pit ? built.ground : undefined, far: 260, lamp: { at: [from[0] - 8, from[1] + 14, from[2] + 6], range: 220, power: 0.85, color: [1, 1, 1] } });
		void head;
		pictures.push({ picture, text: `${act.does} ${since.toFixed(1)}  R ${r.toFixed(1)} L ${l.toFixed(1)}  butt ${butt.toFixed(1)}  steps ${steps}` });
	}
}
const rows = Math.ceil(pictures.length / o.cols), W = o.cols * (o.wide + 2), H = rows * (o.high + 2), sheet = new Uint8ClampedArray(W * H * 3).fill(40);
pictures.forEach(({ picture }, i) => { const X0 = (i % o.cols) * (o.wide + 2), Y0 = Math.floor(i / o.cols) * (o.high + 2); for (let q = 0; q < o.high; q++) sheet.set(picture.rgb.subarray(q * o.wide * 3, (q + 1) * o.wide * 3), ((Y0 + q) * W + X0) * 3); });
png(file, W, H, sheet);
console.log(pictures.map((p, i) => `${i % o.cols === 0 ? '\n' : ''}${p.text}`).join(' | '));
console.log(`the worst of it: right hand ${worst.Right.toFixed(1)} from the middle of the mast, left ${worst.Left.toFixed(1)}; its end ${sunk.toFixed(1)} under the ground; an ankle ${legs.toFixed(1)} over its sole`);
process.exit(0);

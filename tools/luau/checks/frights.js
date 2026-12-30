'use strict';
/*
	checks/frights.js - lets somebody walk through the Catacombs for some minutes, on the earth of the saved place, with the game's own
	client running, and tells which frights came and when (docs/systems/Fear.md).

		node --max-old-space-size=2600 tools/luau/checks/frights.js [minutes] [seed] [play=<name>] [--again] [--say]

	`play=dark` plays that one by its name as soon as they are in; `--again`: it is their second visit; `--say`: whatever is printed.
	The walk: from the first room along the ways of the maze to the levers and the chests, now and then they stand still, look
	round, bend down. The hunter walks his own way, far from them, and comes near twice.
	Exit code 1 when something went wrong: an error, a body left standing, the light away for too long, no fright at all.
*/
const { open } = require('../place.js');
const { saved } = require('../saved.js');
const { earth } = require('../earth.js');
const X = require('../roblox.js');

const args = process.argv.slice(2), say = args.includes('--say'), again = args.includes('--again');
const [minutes = 5, seed = 1] = args.filter((a) => /^[\d.]+$/.test(a)).map(Number);
const only = (args.find((a) => a.startsWith('play=')) || '').slice(5);
const wrong = [];
const bad = (text) => { if (wrong.length < 12) { wrong.push(text); console.log(`WRONG  ${text}`); } };
let t = 0;
const clock = () => `${String(Math.floor(t / 60)).padStart(2)}:${String(Math.floor(t % 60)).padStart(2, '0')}`;
const heard = [];
const place = open('world', {
	side: 'client', seed,
	print(kind, text, trace) {
		if (/Frights/.test(text)) { heard.push([t, text]); console.log(`${clock()}  ${text.replace(/^.*?Frights\]?:?\s*/, '')}`); if (kind === 'warn') bad(text); }
		else if (kind === 'error') bad(`${text}${trace ? `\n${trace}` : ''}`);
		else if (say) console.log(`        (${text.slice(0, 160)})`);
	},
});
place.patience = 1e9;
const ROOM = 'Workspace.Gameplay.Battleground.Decorations.Area4';
const castle = saved('ForgottenLands');
castle.into(place, `${ROOM}.Catacombs`);
castle.into(place, 'ServerStorage.Assets.Undead.dead_guard');
castle.into(place, 'ServerStorage.Assets.Undead.dead_buried');
const ground = earth('ForgottenLands', { x: [-200, 200], y: [-104, 60], z: [-1010, -720] }).under(place);
place.luau(`
	local shelf = Instance.new("Folder")
	shelf.Name = "TLK_Bodies"
	for _, m in game:GetService("ServerStorage").Assets.Undead:GetChildren() do m:Clone().Parent = shelf end
	shelf.Parent = game:GetService("ReplicatedStorage")
`);
// (the server makes the remotes; here is none: they are made from the same lists)
const net = require('node:fs').readFileSync(require('node:path').join(place.root, 'scripts/Shared/Net.luau'), 'utf8');
const names = (list) => [...(new RegExp(`local ${list}[^=]*= \\{([\\s\\S]*?)\\n\\}`).exec(net) || ['', ''])[1].matchAll(/^\s*"(\w+)"/gm)].map((m) => m[1]);
const remotes = Object.entries({ RemoteEvent: names('EVENT_NAMES'), UnreliableRemoteEvent: names('UNRELIABLE_NAMES'), RemoteFunction: names('FUNCTION_NAMES') });
if (!remotes[0][1].includes('FrightEvent')) bad('the lists of scripts/Shared/Net.luau could not be read');
place.luau(`
	local f = Instance.new("Folder")
	f.Name = "Remotes"
	${remotes.map(([kind, all]) => all.map((n) => `do local r = Instance.new("${kind}") r.Name = "${n}" r.Parent = f end`).join('\n')).join('\n')}
	f.Parent = game:GetService("ReplicatedStorage")
`);
const started = Date.now();
place.boot();
const [me] = place.luau('return game:GetService("Players").LocalPlayer');
if (again) place.luau('game:GetService("Players").LocalPlayer:SetAttribute("Frights", "visit_tombs=1,dark=1,steps=1")');
place.luau('game:GetService("Players").LocalPlayer:SetAttribute("FrightLog", true)');
place.luau('game:GetService("Players").LocalPlayer:LoadCharacter()');
const plan = place.luau(`
	local Shared = game:GetService("ReplicatedStorage").Shared
	local Config = require(Shared.Config)
	local Maze = require(Shared.World.CatacombMaze)
	local l = Config.get("Catacombs").Layout
	local maze = Maze.new(Config.get("CatacombsMaze"), l)
	return maze, l
`);
const [maze, layout] = plan;
const F = place.get(layout, 'FloorY');
console.log(`(booted in ${((Date.now() - started) / 1000).toFixed(1)} s)`);

// a dice of its own, so that a seed is a walk
let dice = seed * 7919 + 13;
const rnd = () => { dice = (dice * 1103515245 + 12345) % 2147483648; return dice / 2147483648; };
const cell = (c, r) => place.call(place.get(maze, 'centre'), maze, c, r);
const pathOf = (a, b) => {
	const list = place.luau(`
		local maze, ac, ar, bc, br = ...
		local out = {}
		for _, s in maze:path({ c = ac, r = ar }, { c = bc, r = br }) or {} do
			local x, z = maze:centre(s.c, s.r)
			table.insert(out, x)
			table.insert(out, z)
		end
		return table.unpack(out)
	`, maze, a[0], a[1], b[0], b[1]);
	const out = [];
	for (let i = 0; i < list.length; i += 2) out.push([list[i], list[i + 1]]);
	return out;
};
// every place that can be come to from the first room
const cells = [];
for (const s of place.luau(`
	local maze = ...
	local dist = maze:spread({ c = 13, r = 2 })
	local out = {}
	for k in dist do table.insert(out, k) end
	table.sort(out)
	return table.unpack(out)
`, maze)) cells.push(s.split(',').map(Number));

const [root] = place.luau('local c = game:GetService("Players").LocalPlayer.Character; return c.PrimaryPart');
const [camera] = place.luau('workspace.CurrentCamera.CameraType = Enum.CameraType.Custom; return workspace.CurrentCamera');
const [doctor] = place.luau(`
	local m = Instance.new("Model"); m.Name = "Doctor"
	local p = Instance.new("Part"); p.Name = "HumanoidRootPart"; p.Anchored = true; p.CanQuery = false; p.Parent = m
	m.PrimaryPart = p; m:SetAttribute("Doctor", true); m:SetAttribute("Hunts", true); m.Parent = workspace
	return p
`);
const at = [...cell(13, 2)];
let yaw = 0, way = [], still = 0, here = [13, 2], duck = 0;
const doc = { at: cell(3, 6), way: [], here: [3, 6] };
const walk = (who, speed, dt, choose) => {
	if (!who.way.length) { const to = choose(); const p = pathOf(who.here, to); if (!p.length) return 0; who.way = p.slice(1); who.here = to; if (!who.way.length) return 0; }
	const [x, z] = who.way[0], dx = x - who.at[0], dz = z - who.at[1], d = Math.hypot(dx, dz);
	if (d < speed * dt) { who.at[0] = x; who.at[1] = z; who.way.shift(); return Math.atan2(-dx, -dz); }
	who.at[0] += dx / d * speed * dt; who.at[1] += dz / d * speed * dt;
	return Math.atan2(-dx, -dz);
};
const you = { at, way, here };
const pick = () => cells[Math.floor(rnd() * cells.length)];
const EACH = 1 / 30;
let next = 6, turn = 0, darkFor = 0, darkest = 0;
const [Dark, Shades] = place.luau('local F = game:GetService("ReplicatedStorage").Shared.Fear; return require(F.Dark), require(F.Shades)');
const share = place.get(Dark, 'share');
const from = Date.now();
while (t < minutes * 60) {
	let speed = 0;
	if (still > 0) { still -= EACH; if (turn) yaw += turn * EACH; } else {
		speed = duck > 0 ? 5 : 12;
		const to = walk(you, speed, EACH, pick);
		let d = to - yaw; while (d > Math.PI) d -= 2 * Math.PI; while (d < -Math.PI) d += 2 * Math.PI;
		yaw += Math.max(-4 * EACH, Math.min(4 * EACH, d));
		next -= EACH; duck -= EACH;
		if (next <= 0) { next = 5 + rnd() * 14; const what = rnd(); if (what < 0.5) { still = 1 + rnd() * 5; turn = rnd() < 0.5 ? 0 : (rnd() < 0.5 ? 1 : -1) * 1.6; } else if (what < 0.7) duck = 4; }
	}
	const g = ground.ray([you.at[0], F + 3, you.at[1]], [0, -1, 0], 9), y = g ? g.p[1] : F;
	place.set(root, 'CFrame', place.make('CFrame', you.at[0], y + 3, you.at[1]));
	place.set(root, 'AssemblyLinearVelocity', new X.Vector3(-Math.sin(yaw) * speed, 0, -Math.cos(yaw) * speed));
	const cs = Math.cos(yaw), sn = Math.sin(yaw);
	place.set(camera, 'CFrame', new X.CFrame(you.at[0], y + 4.6, you.at[1], cs, 0, sn, 0, 1, 0, -sn, 0, cs));
	// the hunter: his own rounds, and twice he comes to where they are
	const near = (t % 200) > 170;
	if (near && doc.way.length > 1 && Math.floor(t) !== Math.floor(t - EACH)) { const [a] = place.call(place.get(maze, 'cellAt'), maze, doc.at[0], doc.at[1]); if (a) { doc.here = [place.get(a, 'c'), place.get(a, 'r')]; doc.way = []; } }
	walk(doc, near ? 13 : 8, EACH, () => {
		const [c] = near ? place.call(place.get(maze, 'cellAt'), maze, you.at[0], you.at[1]) : [];
		return c ? [place.get(c, 'c'), place.get(c, 'r')] : [2 + Math.floor(rnd() * 3), 5 + Math.floor(rnd() * 3)];
	});
	place.set(doctor, 'CFrame', place.make('CFrame', doc.at[0], F + 4, doc.at[1]));
	if (only && t < 4 && t + EACH >= 4) place.luau(`game:GetService("Players").LocalPlayer:SetAttribute("PlayFright", "${only}")`);
	place.run(EACH);
	t += EACH;
	if (args.includes('--where') && Math.floor(t / 10) !== Math.floor((t - EACH) / 10)) console.log(`        ${clock()}  they ${you.at.map((v) => v.toFixed(0))} to ${you.here}, the hunter ${doc.at.map((v) => v.toFixed(0))} to ${doc.here}: ${Math.hypot(you.at[0] - doc.at[0], you.at[1] - doc.at[1]).toFixed(0)} studs, ${place.luau(`local s = require(game:GetService("Players").LocalPlayer.PlayerScripts.Client.Controllers.FrightController).state() return ("way %.0f, dread %.2f, %s"):format(s.far, s.dread, s.running or "nothing runs")`)[0]}`);
	const [light] = place.call(share);
	if (light < 0.08) { darkFor += EACH; darkest = Math.max(darkest, darkFor); } else darkFor = 0;
}
if (darkest > 1.4) bad(`the light was away for ${darkest.toFixed(2)} s`);
const came = heard.filter(([, s]) => / begins/.test(s));
if (!came.length) bad('nothing came at all');
console.log(`${came.length} in ${minutes} minutes (${((Date.now() - from) / 1000).toFixed(0)} s of work); darkest ${darkest.toFixed(2)} s; ${place.unwritten && place.unwritten.size ? `not written offline: ${[...place.unwritten.keys ? place.unwritten.keys() : []].slice(0, 12).join(', ')}` : ''}`);
if (args.includes('--look')) console.log(place.luau(`local p = game:GetService('Players').LocalPlayer; local c = p.Character; local h = c and c:FindFirstChildOfClass('Humanoid'); return tostring(c), tostring(h), tostring(c and c.PrimaryPart), tostring(c and c.PrimaryPart and c.PrimaryPart.Position), os.clock(), tostring(p:GetAttribute('FrightLog')), tostring(workspace.CurrentCamera.CFrame.Position), tostring(p.PlayerGui:FindFirstChild('TLK_Frights')), tostring(workspace:FindFirstChild('Doctor')), tostring(workspace:FindFirstChild('Doctor') and workspace.Doctor:GetAttribute('Doctor')), tostring(workspace:FindFirstChild('Doctor') and workspace.Doctor:GetPivot().Position)`).join(' | '));
process.exitCode = wrong.length ? 1 : 0;

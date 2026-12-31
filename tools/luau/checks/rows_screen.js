'use strict';
/*
	checks/rows_screen.js - the Weeping Rows on ONE PLAYER'S SCREEN, without Studio: the whole client is booted in the street that
	tools/BuildRows.luau makes, and asked what it draws and how loud it is.

		node tools/luau/checks/rows_screen.js [--say]        exit code 1 when something is wrong
*/
const X = require('../roblox.js');
const { build } = require('./rows_place.js');
const { remotes, bodiesFollow } = require('../theatre.js');
const say = process.argv.includes('--say'), wrong = [], began = Date.now();
const check = (ok, text) => { if (!ok) wrong.push(text); if (!ok || say) console.log(`  ${ok ? 'ok ' : 'BAD'}  ${text}`); };
const { place } = build({ side: 'client', seed: 5, body: true, bad: (t) => check(false, t), print: (kind, text, trace) => { if (kind === 'error') check(false, `${text} ${String(trace || '').slice(0, 300)}`); } });
place.runFile(require('node:path').join(place.root, 'tools/BuildMourner.luau'));
place.luau('for _, c in game:GetService("Players").LocalPlayer.PlayerScripts:GetChildren() do if c.Name:find("^Build") or c.Name:find("^Pose") then c:Destroy() end end');
remotes(place); bodiesFollow(place); place.boot();
const [api] = place.luau(`
	local p = game:GetService("Players").LocalPlayer
	p:LoadCharacter()
	workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	local C = p.PlayerScripts.Client.Controllers
	local M, W = require(C.MournerController), require(C.RowsController)
	local rows = workspace.Gameplay.Battleground.Decorations.Area7.Rows
	local bodies = {}
	local api = {}
	-- (offline nobody carries the camera after him: it is set here)
	function api.go(x, z, tx, tz) p.Character:PivotTo(CFrame.new(x, 5, z)) workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(x, 6.6, z), Vector3.new(tx or x, 4, tz or z - 8)) end
	function api.body(name, unit, x, z)
		local m = game.ServerStorage.Assets.Undead[name]:Clone()
		m.Name = "SpawnedUnit"
		for k, v in { Type = unit, Unit = unit, EnemyId = unit, State = "Idle", Seq = 0, Move = 0, Hunts = 0, Doing = "weep", Pose = "heels", Seed = 2 } do m:SetAttribute(k, v) end
		m.PrimaryPart.Anchored = true
		for _, one in { { "Head", "Weep", 0.4 }, { "HumanoidRootPart", "Feet", 0 } } do
			local s = Instance.new("Sound") s.Name, s.Volume = one[2], one[3] s:SetAttribute("Full", 0.7) s.Parent = m[one[1]]
		end
		m:PivotTo(CFrame.new(x, 2 + m:GetAttribute("Sole"), z))
		m.Parent = workspace
		game:GetService("CollectionService"):AddTag(m, "TLK_Undead")
		bodies[name] = m
	end
	function api.does(name, doing) bodies[name]:SetAttribute("Doing", doing) end
	function api.move(name, d) bodies[name]:PivotTo(bodies[name]:GetPivot() + Vector3.new(d, 0, 0)) end
	function api.seen(name)
		local m = bodies[name]
		local knee, arm = m.RightLowerLeg:FindFirstChildWhichIsA("Motor6D"), m.RightUpperArm:FindFirstChildWhichIsA("Motor6D")
		local kx, ax = knee.Transform:ToEulerAnglesXYZ(), arm.Transform:ToEulerAnglesXYZ()
		local loud = 0
		for _, w in M.state() do if w.model == m then loud = w.loud end end
		return #M.state(), math.deg(kx), math.deg(ax), m.Head.Weep.Volume, m.HumanoidRootPart.Feet.Volume, loud
	end
	function api.street() local s = W.state() return s.rows, s.sheets, s.most, s.window, s.drum end
	function api.keep() rows:SetAttribute("KeepOut", workspace:GetServerTimeNow()) end
	function api.pull() local w = rows:FindFirstChild("Winch", true) w:SetAttribute("Pulled", workspace:GetServerTimeNow()) local d = w.Drum:GetDescendants() for _, q in d do if q:IsA("BasePart") then api.piece = q return end end end
	function api.turned() return api.piece.CFrame.UpVector.Y, api.piece.CFrame.UpVector.X, api.piece.CFrame.UpVector.Z end
	function api.lantern(covered)
		local held = p.Character:FindFirstChild("HeldLantern")
		if not held then
			held = Instance.new("Model") held.Name = "HeldLantern"
			local f = Instance.new("Part") f.Name = "Flame" f.Anchored = true f.Parent = held
			local l = Instance.new("PointLight") l.Name = "LanternLight" l.Range, l.Brightness = 9.4, 1.68 l.Parent = f
			held.Parent = p.Character
		end
		held:SetAttribute("Covered", if covered then true else nil)
		return held.Flame.LanternLight
	end
	return api
`);
const call = (name, ...a) => place.call(place.get(api, name), ...a);
call('go', -154, -1505, -146, -1514); call('body', 'the_mourner', 'mourner', -146, -1512); call('body', 'the_mother', 'old_mother', -150, -1516); call('does', 'the_mother', 'wander');
place.run(2.5);
let [n, knee, arm, weep, feet] = call('seen', 'the_mourner'); check(n === 2, `both of them are drawn (${n})`); check(knee < -120, `she sits on her heels: her knee is bent ${knee.toFixed(0)}`); check(weep > 0.3, `she is heard (${weep.toFixed(2)})`);
call('does', 'the_mourner', 'listen'); place.run(0.35); [, , , weep] = call('seen', 'the_mourner'); check(weep < 0.03, `she listens: a third of a second later it is quiet (${weep.toFixed(3)})`);
call('does', 'the_mourner', 'run'); for (let i = 0; i < 15; i++) { call('move', 'the_mourner', 2.3); place.run(0.1); }
[, knee, arm, , feet] = call('seen', 'the_mourner'); check(arm > 45, `she runs with her arms stretched out (${arm.toFixed(0)})`); check(feet > 0.4, `her feet are heard (${feet.toFixed(2)})`);
let [rows, sheets, most, window] = call('street'); check(rows && sheets >= 8 && window, `${sheets} sheets hang, the far window burns`);
call('keep'); place.run(2.2); [, , , window] = call('street'); check(!window, 'and goes out');
call('go', -101, -1597); place.run(0.4); for (let i = 0; i < 20; i++) { call('go', -101, -1597 - i * 0.35); place.run(0.05); } [, , most] = call('street'); check(most > 5 && most < 75, `the washing gives way to him (${most.toFixed(0)} degrees)`);
call('go', 146, -1650, 156, -1646); place.run(0.6); call('pull'); place.run(0.1); const a = call('turned'); place.run(0.35); const b = call('turned'); check(Math.hypot(...a.map((v, i) => v - b[i])) > 0.2, 'the drum of the winch runs');
const [light] = call('lantern', false); place.run(3); const open = [X.prop(light, 'Range'), X.prop(light, 'Brightness')]; call('lantern', true); place.run(1); const shut = [X.prop(light, 'Range'), X.prop(light, 'Brightness')];
check(shut[0] <= 6.2 && shut[1] < open[1] * 0.3, `covered, his lantern reaches ${shut[0].toFixed(1)} and gives ${shut[1].toFixed(2)} (open ${open.map((v) => v.toFixed(2))})`);
console.log(`${wrong.length ? `${wrong.length} wrong` : 'all well'}  (${((Date.now() - began) / 1000).toFixed(1)} s)`);
process.exit(wrong.length ? 1 : 0);

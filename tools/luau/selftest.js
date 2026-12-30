'use strict';
/*
	selftest.js - checks the tool itself: `node tools/luau/selftest.js [part of a name]`.

	selftest.txt holds the checks of the language, the datatypes, the instances and the services, each with what real Luau
	and Roblox answer. Here follow those of the Node side. Exit code 1 when something is wrong.
*/
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { open, LuauError } = require('./place.js');
const { internalFaults, tostring, toText } = require('./runtime.js');
const X = require('./roblox.js');

const only = (process.argv[2] || '').toLowerCase();
let passed = 0;
const wrong = [];
function check(name, f) {
	if (!name.toLowerCase().includes(only)) return;
	const faults = internalFaults.length;
	try { f(); assert.equal(internalFaults.length, faults, `a fault of the tool: ${internalFaults[faults] && internalFaults[faults].stack}`); passed++; } catch (e) { wrong.push(name); console.log(`WRONG  ${name}\n       ${String(e.message).replace(/\n/g, '\n       ')}`); }
}

//---------------------------------------------------------------- the checks written in Luau
const place = open('world');
const text = fs.readFileSync(path.join(__dirname, 'selftest.txt'), 'utf8').replace(/\r\n/g, '\n');
for (const block of text.trimEnd().split(/\n{2,}/)) {
	const [, name, code, expected] = /^-- (.+)\n([^]*?)\n=> ([^]*)$/.exec(block) || [];
	if (name === undefined) { if (/^(--|=>)/m.test(block) && passed > 0) wrong.push(`not a check: ${block}`); continue; }
	check(name, () => {
		let got;
		try { got = toText(place.luau(code).map(tostring).join(' ')); } catch (e) { if (!(e instanceof LuauError)) throw e; got = `error: ${e.message}`; }
		assert.equal(got, expected);
	});
}

//---------------------------------------------------------------- the side of Node
const near = (a, b) => assert.ok(Math.abs(a - b) < 1e-6, `${a} is not ${b}`);

check('node: a module is loaded once, and what it returns can be read and called', () => {
	const p = open('world');
	const moves = p.require('ReplicatedStorage.Shared.Anim.SwordMoves');
	assert.equal(p.require('ReplicatedStorage.Shared.Anim.SwordMoves'), moves);
	assert.equal(typeof p.get(moves, 'EYE', 'sword_fell', 'hit'), 'number');
	assert.equal(p.call(p.get(moves, 'side'), 'nothing')[0], 0);
});
check('node: datatypes from numbers and back, and parts that hang from joints', () => {
	const p = open('world');
	assert.deepEqual(p.numbers(p.make('Vector3', 1, 2.5, -3)), [1, 2.5, -3]);
	assert.deepEqual(p.numbers(p.make('CFrame', 1, 2, 3)), [1, 2, 3, 1, 0, 0, 0, 1, 0, 0, 0, 1]);
	assert.deepEqual(p.numbers(p.make('UDim2', 0.5, 10, 1, -4)), [0.5, 10, 1, -4]);
	assert.throws(() => p.numbers('x'), TypeError);
	const [arm, hand] = p.luau(`local model = Instance.new("Model", workspace)
		local arm, hand, joint = Instance.new("Part", model), Instance.new("Part", model), Instance.new("Motor6D", model)
		arm.CFrame = CFrame.new(0, 10, 0) joint.Part0, joint.Part1 = arm, hand
		joint.C0, joint.C1, joint.Transform = CFrame.new(0, -1, 0), CFrame.new(0, 1, 0), CFrame.Angles(0, 0, math.rad(90))
		return arm, hand`);
	assert.equal(p.solveJoints(arm), 2);
	p.numbers(p.get(hand, 'Position')).forEach((v, k) => near(v, [1, 9, 0][k])); // turned a quarter about the joint
});
check('node: two places share nothing', () => {
	const a = open('world'), b = open('world');
	a.luau('_G.x = 1; workspace:SetAttribute("x", 1); math.randomseed(1)');
	assert.equal(b.luau('return _G.x, workspace:GetAttribute("x")')[0], undefined);
	const name = 'ReplicatedStorage.Shared.Constants';
	assert.notEqual(a.require(name), b.require(name));
	a.run(3);
	assert.equal(b.now, 0);
});
check('node: which place, which side', () => {
	const hub = open('default'), world = open('world', { side: 'client' });
	assert.ok(hub.find('ServerScriptService.Server.Hub'));
	assert.ok(!hub.find('ServerScriptService.Server.World'));
	assert.notEqual(hub.luau('return game.PlaceId')[0], world.luau('return game.PlaceId')[0]);
	assert.equal(world.find('ServerScriptService.Server'), undefined);
	assert.deepEqual(world.luau('return game:GetService("RunService"):IsClient(), game.Players.LocalPlayer ~= nil'), [true, true]);
	assert.equal(hub.find('TestService.Tests.Gear.spec').$class.name, 'ModuleScript');
	assert.equal(hub.find('ServerScriptService.Server.Core.Bootstrap').$class.name, 'Script');
});
check('node: time goes only when it is told to', () => {
	const p = open('world');
	p.luau('_G.log = {} task.delay(1, function() table.insert(_G.log, os.clock()) end)');
	p.step(0.5);
	assert.deepEqual(p.toJS(p.luau('return _G.log')[0]), []);
	p.run(60, 1 / 30);
	near(p.now, 60.5);
	assert.ok(p.luau('return _G.log[1]')[0] >= 1 && p.luau('return _G.log[1]')[0] < 1.02);
});
check('node: tables to JS and back', () => {
	const p = open('world');
	const t = p.toLua({ list: [1, 2, 3], name: 'Έντα', deep: { on: true } });
	assert.deepEqual(p.luau('local t = ... return #t.list, #t.name, t.deep.on', t), [3, 8, true]);
	assert.deepEqual(p.toJS(t), { list: [1, 2, 3], name: 'Έντα', deep: { on: true } });
});
check('node: an error says where, and comes with its way', () => {
	const p = open('world');
	assert.throws(() => p.luau('local function f()\n\terror("no")\nend\nf()'), (e) => e instanceof LuauError && e.message === 'Luau:2: no' && /Luau:4/.test(e.trace));
	assert.throws(() => p.luau('local x = = 1'), /Luau:1: /);
	assert.throws(() => p.call(p.luau('return function() error({ code = 5 }) end')[0]), (e) => p.get(e.value, 'code') === 5);
	p.luau('task.spawn(function() local t = nil; t.x = 1 end)');
	assert.equal(p.output.at(-1).kind, 'error');
	assert.equal(p.output.at(-1).text, "Luau:1: attempt to index nil with 'x'");
});
check('node: a module that fails to load says why, with its file and line', () => {
	const p = open('world');
	const file = path.join(require('node:os').tmpdir(), `luau-selftest-${process.pid}.luau`);
	fs.writeFileSync(file, 'local x = nil\nreturn x.y\n');
	try {
		const script = p.world.create('ModuleScript', p.service('ReplicatedStorage'));
		script.$values.$file = file;
		assert.throws(() => p.require(script), /ReplicatedStorage\.ModuleScript:2: attempt to index nil with 'y'/);
		assert.equal(p.luau('return (select(2, pcall(require, game.ReplicatedStorage.ModuleScript)))')[0], 'Luau:1: Requested module experienced an error while loading');
	} finally { fs.unlinkSync(file); }
});
check('node: print and warn are kept', () => {
	const p = open('world');
	p.luau('print("a", 1, nil) warn("b")');
	assert.deepEqual(p.output.map((l) => [l.kind, l.text]), [['print', 'a 1 nil'], ['warn', 'b']]);
});
check('node: a fake player with a body', () => {
	const p = open('world');
	p.luau('game.Players.PlayerAdded:Connect(function(who) _G.who = who.Name end)');
	const who = p.addPlayer({ name: 'Edda', userId: 7 });
	assert.deepEqual(p.luau(`local p = ... local c = p.Character
		return _G.who, #game.Players:GetPlayers(), c.Humanoid.Health, c.HumanoidRootPart.Position.Y, game.Players:GetPlayerFromCharacter(c) == p, c.RightHand.RightWrist.Part0.Name, math.round(c.LeftFoot.Position.Y * 100) / 100`, who),
	['Edda', 1, 100, 3, true, 'RightLowerArm', 0.15]);
	p.removePlayer(who);
	assert.equal(p.luau('return #game.Players:GetPlayers()')[0], 0);
});
check('node: keys, clicks and signals from outside', () => {
	const p = open('world', { side: 'client' });
	p.luau(`_G.log = {} local UIS = game:GetService("UserInputService")
		UIS.InputBegan:Connect(function(i, taken) table.insert(_G.log, i.KeyCode.Name .. tostring(taken)) end)
		game:GetService("ContextActionService"):BindAction("a", function(name, state) table.insert(_G.log, name .. state.Name) end, false, Enum.KeyCode.E)`);
	p.press('W');
	assert.equal(p.luau('return game:GetService("UserInputService"):IsKeyDown(Enum.KeyCode.W)')[0], true);
	p.release('W');
	p.press('E');
	const button = p.luau('local b = Instance.new("TextButton") b.Activated:Connect(function() table.insert(_G.log, "click") end) return b')[0];
	p.click(button);
	assert.deepEqual(p.toJS(p.luau('return _G.log')[0]), ['Wfalse', 'aBegin', 'Etrue', 'Unknowntrue', 'click']);
	const prompt = p.luau('local x = Instance.new("ProximityPrompt") x.Triggered:Connect(function(who) _G.by = who end) return x')[0];
	p.fire(p.get(prompt, 'Triggered'), p.world.localPlayer);
	assert.equal(p.luau('return _G.by == game.Players.LocalPlayer')[0], true);
});
check('node: a test can say what a ray meets', () => {
	const p = open('world');
	const floor = p.world.create('Part', p.workspace, { Position: new X.Vector3(0, 0, 0) });
	p.hooks.raycast = (from, way) => (way.Y < 0 ? p.world.hit({ Instance: floor, Position: new X.Vector3(from.X, 0, from.Z), Normal: X.VY, Distance: from.Y }) : undefined);
	assert.deepEqual(p.luau('local r = workspace:Raycast(Vector3.new(1, 5, 2), Vector3.new(0, -10, 0)) return r.Instance.Name, tostring(r.Position), r.Distance, workspace:Raycast(Vector3.zero, Vector3.xAxis)'), ['Part', '1, 0, 2', 5, undefined]);
});
check('node: with boxes, rays meet parts', () => {
	const p = open('world', { boxes: true });
	assert.deepEqual(p.luau(`local function part(size, at, name) local x = Instance.new("Part") x.Size = size x.CFrame = at x.Name = name x.Parent = workspace return x end
		local floor = part(Vector3.new(100, 2, 100), CFrame.new(0, -1, 0), "Floor")
		local wall = part(Vector3.new(10, 10, 1), CFrame.new(0, 5, -10) * CFrame.Angles(0, math.rad(90), 0), "Wall")
		local ball = part(Vector3.one * 4, CFrame.new(20, 2, 0), "Ball") ball.Shape = Enum.PartType.Ball
		local down = workspace:Raycast(Vector3.new(1, 5, 2), Vector3.new(0, -10, 0))
		local side = workspace:Raycast(Vector3.new(5, 5, -10), Vector3.new(-20, 0, 0))
		local no = RaycastParams.new() no.FilterDescendantsInstances = { wall }
		local thick = workspace:Spherecast(Vector3.new(0, 9, 0), 0.5, Vector3.new(0, -20, 0))
		local near = OverlapParams.new() near.FilterType = Enum.RaycastFilterType.Include near.FilterDescendantsInstances = { wall, ball }
		return down.Instance.Name, tostring(down.Position), down.Distance, tostring(down.Normal), side.Instance.Name, math.round(side.Position.X * 10) / 10, workspace:Raycast(Vector3.new(5, 5, -10), Vector3.new(-20, 0, 0), no),
			thick.Distance, math.round(thick.Position.Y * 100) / 100, workspace:Raycast(Vector3.new(20, 9, 0), Vector3.new(0, -9, 0)).Distance, workspace:Raycast(Vector3.new(0, -1, 0), Vector3.new(0, -9, 0)),
			#workspace:GetPartBoundsInBox(CFrame.new(0, 1, -10), Vector3.one * 1.9), #workspace:GetPartBoundsInRadius(Vector3.new(16, 2, 0), 2.5, near), #workspace:GetPartsInPart(floor)`),
	['Floor', '1, 0, 2', 5, '0, 1, 0', 'Wall', 0.5, undefined, 8.5, 0, 5, undefined, 1, 1, 0]);
	// what comes, goes, moves and grows after that
	assert.deepEqual(p.luau(`local function below(x) local hit = workspace:Raycast(Vector3.new(x, 50, 40), Vector3.new(0, -40, 0)) return hit and hit.Instance.Name end
		local m = Instance.new("Model") m.Name = "Crate" local a = Instance.new("Part", m) a.Name = "A" a.Size = Vector3.one * 2 a.CFrame = CFrame.new(0, 20, 40)
		local out = { tostring(below(0)) }
		m.Parent = workspace table.insert(out, tostring(below(0)))
		m:PivotTo(CFrame.new(10, 20, 40)) table.insert(out, tostring(below(0))) table.insert(out, tostring(below(10)))
		a.Size = Vector3.new(24, 2, 2) table.insert(out, tostring(below(0)))
		local copy = m:Clone() copy.A.Name = "B" copy:PivotTo(CFrame.new(10, 30, 40)) copy.Parent = workspace table.insert(out, below(10))
		m:Destroy() table.insert(out, tostring(below(0))) copy:Destroy() table.insert(out, tostring(below(0)))
		for i = 1, 3000 do local q = Instance.new("Part") q.Name = "Q" .. i q.Size = Vector3.one q.CFrame = CFrame.new(100 + i * 2, 20, 40) q.Parent = workspace end
		table.insert(out, below(100 + 6000)) workspace.Q1500:Destroy() table.insert(out, tostring(below(100 + 3000))) table.insert(out, below(100 + 6000))
		return table.concat(out, " ")`), ['nil A nil A A B B nil Q3000 nil Q3000']);
});
check('node: the direction of nothing is no direction, and a thing that is put there is an error', () => {
	const p = open('world');
	// (each of these answers was read off in Studio, 30 Dec 2026)
	assert.deepEqual(p.luau(`local at = Vector3.new(1, 2, 3)
		return tostring(Vector3.zero.Unit), tostring(CFrame.lookAt(at, at)), tostring(CFrame.lookAlong(at, Vector3.zero)), tostring(CFrame.fromAxisAngle(Vector3.zero, 1)),
			tostring(CFrame.fromMatrix(at, Vector3.zero, Vector3.yAxis)), tostring(CFrame.lookAt(at, at + Vector3.yAxis).LookVector.Y)`),
	['nan, nan, nan', '1, 2, 3' + ', nan'.repeat(9), '1, 2, 3' + ', nan'.repeat(9), '0, 0, 0' + ', nan'.repeat(9), '1, 2, 3, 0, 0, 0, 0, 1, 0, 0, 0, 0', '1']);
	assert.throws(() => p.luau('local q = Instance.new("Part") q.Name = "Lost" q.CFrame = CFrame.lookAt(Vector3.one, Vector3.one)'), /Lost is put where there is no place/);
	assert.throws(() => p.luau('local j = Instance.new("Motor6D") j.Name = "Neck" j.Transform = CFrame.new(0 / 0, 0, 0)'), /Neck is put where there is no place/);
});
check('node: a model turned a thousand times is still as large as it was', () => {
	const p = open('default');
	const [far, long] = p.luau(`local m = Instance.new("Model") local a, b = Instance.new("Part"), Instance.new("Part") a.Parent, b.Parent = m, m
		a.CFrame, b.CFrame = CFrame.new(1, 2, 3), CFrame.new(1, 6, 3) m.PrimaryPart = a m.Parent = workspace
		for i = 1, 1000 do local at = m:GetPivot().Position m:PivotTo(CFrame.lookAt(at, at + Vector3.new(math.sin(i), 0.1, math.cos(i)))) end
		return (b.Position - a.Position).Magnitude, a.CFrame.LookVector.Magnitude`);
	assert.ok(Math.abs(far - 4) < 1e-4 && Math.abs(long - 1) < 1e-6, `${far} ${long}`);
});
check('node: render steps, by priority, on a client only', () => {
	const p = open('default', { side: 'client' });
	p.luau(`_G.log = {} local R = game:GetService("RunService")
		R:BindToRenderStep("b", 200, function(dt) table.insert(_G.log, "b") end)
		R:BindToRenderStep("a", 100, function(dt) table.insert(_G.log, "a") end)
		R.Heartbeat:Once(function() table.insert(_G.log, "beat") end)`);
	p.step();
	p.luau('game:GetService("RunService"):UnbindFromRenderStep("b") game:GetService("RunService"):UnbindFromRenderStep("nobody")');
	p.step();
	assert.deepEqual(p.toJS(p.luau('return _G.log')[0]), ['a', 'b', 'beat', 'a']);
	assert.throws(() => open('default').luau('game:GetService("RunService").RenderStepped:Connect(print)'), /local scripts/);
});

check('node: signals later (deferred) and slow services (latency), when a test asks for them', () => {
	const late = open('world', { deferred: true });
	assert.equal(late.luau(`local e, log = Instance.new("BindableEvent"), {} e.Event:Connect(function() table.insert(log, "event") end)
		e:Fire() table.insert(log, "after") task.wait() return table.concat(log, " ")`)[0], 'after event');
	const slow = open('world', { latency: 0.5 });
	assert.ok(slow.luau('local from = os.clock() game:GetService("DataStoreService"):GetDataStore("x"):GetAsync("k") return os.clock() - from')[0] >= 0.5);
});

console.log(`${passed} right, ${wrong.length} wrong`);
process.exitCode = wrong.length > 0 ? 1 : 0;

'use strict';
/*
	checks/rows_play.js - the Weeping Rows PLAYED on the server, in the street that tools/BuildRows.luau makes, without Studio.

		node tools/luau/checks/rows_play.js [--say] [showing|candle|light|maud|bells|loud|lit|again ...]
		exit code 1 when something is wrong

	The game's own Trial/Rows, Trial/Mourner and Trial/OldWoman; one who plays goes from place to place (`walk`), with a lantern or without.
	  showing   the wind has Anne's shutter; she runs to it and blows the light out; and whoever goes by her crouched is let by
	  candle    her candle is lit from inside: she comes in, shuts the door, sits down, and does nothing to him; he goes out by the back
	  light     an open lantern in the square: she runs, and he is in her arms; and one who shuts a door in her face is not
	  maud      the woman in the street: the loaf, the hand, the key, and she is gone
	  bells     three bells tied, the rope pulled: the gate screams, he runs, and is out
	  loud      not one of them tied: all of them come at once
	  lit       all seven windows: nobody comes, and the deed is done
	  again     a second run finds the street as it was built
*/
const { build } = require('./rows_place.js');
const say = process.argv.includes('--say'), only = process.argv.slice(2).filter((a) => !a.startsWith('--')), wrong = [];
const check = (ok, text) => { if (!ok) wrong.push(text); if (!ok || say) console.log(`  ${ok ? 'ok ' : 'BAD'}  ${text}`); };
const began = Date.now();
const errors = [];
const { place } = build({ side: 'server', seed: 5, body: true, bad: (t) => check(false, t), print: (kind, text, trace) => { if (kind === 'error') { errors.push(text); check(false, `${text} ${String(trace || '').slice(0, 400)}`); } } });
console.log(place.runFile(require('node:path').join(place.root, 'tools/BuildMourner.luau')).map(String).join(' '));
place.luau(`
	require(game.ReplicatedStorage.Shared.Net) -- (makes the remotes)
	local World = game.ServerScriptService.Server.World
	local Players = game:GetService("Players")
	_G.said, _G.warned, _G.lift, _G.taken = {}, {}, 0, {}
	local Death = require(World.DeathService)
	Death.isAlive = function(player) return player:GetAttribute("Gone") ~= true end
	Death.setRespawnPoint = function(cf) _G.wakes = cf end
	Death.onRunBegin = function() end
	require(World.AreaService).setOpenFraction = function(_, f) _G.lift = f end
	local Lantern = require(World.LanternService)
	Lantern.has = function() return true end
	Lantern.give = function() return false end
	Lantern.isOpen = function(player) return player:GetAttribute("Open") == true end
	require(World.LootService).grantAll = function(prize) _G.prize = prize end
	local Combat = require(World.CombatService)
	local by, damage = Combat.getEntityByInstance, Combat.applyDamage
	Combat.getEntityByInstance = function(inst)
		local p = Players:GetPlayerFromCharacter(inst)
		if not p then return by(inst) end
		return { id = "player_" .. p.Name, health = { current = 100 }, isAlive = function() return p:GetAttribute("Gone") ~= true end, isInvulnerable = function() return false end }
	end
	Combat.applyDamage = function(d)
		local name = tostring(d.targetId):match("^player_(.+)")
		if not name then return damage(d) end
		local p = Players:FindFirstChild(name)
		if p then p:SetAttribute("Gone", true) table.insert(_G.taken, name) end
	end
	-- the dead of the yards are not what is asked here
	local Enemy = require(World.EnemyService)
	local spawn = Enemy.spawn
	Enemy.spawn = function(id, ...)
		if id == "dead_villager" then error("not here") end
		return spawn(id, ...)
	end
	local Rows, Lit = require(World.Trial.Rows), require(World.Trial.RowsLit)
	_G.begin = function()
		if _G.trial then _G.trial.stop() _G.trial.dev.women().stop() end
		if _G.folder then _G.folder:Destroy() end
		_G.folder = Instance.new("Folder")
		_G.folder.Name = "TrialRows"
		_G.folder.Parent = workspace
		_G.done, _G.deed, _G.prize, _G.lift = nil, nil, nil, 0
		table.clear(_G.said)
		table.clear(_G.warned)
		table.clear(_G.taken)
		local shared, h = {}, nil
		local function ctx(done)
			return { area = 7, folder = _G.folder, shared = shared, trial = {}, hint = function(t) table.insert(_G.said, tostring(t)) end, progress = function() end, note = function(t) table.insert(_G.said, "note: " .. t) end,
				signal = function() end, warn = function(t) table.insert(_G.warned, t) end, done = done }
		end
		h = Rows.create(ctx(function() _G.done = os.clock() h.stop() end), {})
		_G.trial = h
		_G.lit = Lit.create(ctx(function() _G.deed = true end), { prize = "deed_rows_letters" })
		h.start()
		_G.lit.start()
	end
	_G.root = function(p) return p.Character:FindFirstChild("HumanoidRootPart") end
	_G.press = function(name, player)
		local a = _G.folder:FindFirstChild(name)
		local prompt = a and a:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt or not prompt.Enabled then return false end
		return prompt, (_G.root(player).Position - a.Position).Magnitude
	end
	_G.she = function(id) local w = _G.trial.dev.women().brain.byId[id] return w.doing, w.at.X, w.at.Z, w.lit, w.attention end
`);
const luau = (code, ...args) => place.luau(code, ...args);
const me = place.addPlayer({ name: 'One', userId: 11, join: true });
luau('local p = ... p:LoadCharacter()', me); place.run(0.5);
const at = () => { const [x, y, z] = luau('local r = _G.root(...) return r.Position.X, r.Position.Y, r.Position.Z', me); return [x, z, y]; };
const put = (x, z) => luau('local p, x, z = ... local r = _G.root(p) r.Anchored = false r.CFrame = CFrame.new(x, 5, z)', me, x, z);
const she = (id) => { const [doing, x, z, lit, attention] = luau('return _G.she(...)', id); return { doing, x, z, lit, attention }; };
const state = () => luau('return _G.trial.dev.state()')[0];
const said = () => luau('return table.concat(_G.said, " | ")')[0];
const gone = () => luau('return (...):GetAttribute("Gone") == true', me)[0] === true;
const open = (on) => luau('local p, on = ... p:SetAttribute("Open", on)', me, on);
const press = (name) => { const [prompt, far] = luau('return _G.press(...)', name, me); if (!prompt) return false; place.fire(place.get(prompt, 'Triggered'), me); return Number(far); };
/* He goes along the points; `each` is asked at every step, and ends it with false. */
function walk(points, speed, each) {
	let [x, z] = at(), t = 0;
	for (const [px, pz] of points) for (;;) {
		if (gone()) return t;
		const d = Math.hypot(px - x, pz - z), s = speed * 0.1; if (d < 0.05) break;
		x += (px - x) * Math.min(1, s / d); z += (pz - z) * Math.min(1, s / d); put(x, z); place.run(0.1); t += 0.1;
		if (each && each(t) === false) return t;
	}
	return t;
}
const wait = (seconds, until) => { let t = 0; while (t < seconds) { place.run(0.1); t += 0.1; if (until && until()) return t; } return until ? -1 : t; };
const begin = (x = -154, z = -1500) => { luau('local p = ... p:SetAttribute("Gone", nil) p:SetAttribute("Open", nil)', me); put(x, z); luau('_G.begin()'); place.run(0.3); const w = luau('return table.concat(_G.warned, " / ")')[0]; check(w === '', `nothing is missing ${w}`); };

const scenes = {
	showing() {
		begin(); check(/Do not wake them/.test(said()), 'the rule is said'); check(she('anne').doing === 'weep', 'Anne weeps in the road');
		walk([[-154, -1540]], 8); check(luau('return workspace.Gameplay.Battleground.Decorations.Area7.Rows:GetAttribute("KeepOut") ~= nil')[0], 'the far window has gone out');
		const seen = new Set(); let lit = false, dark = false; walk([[-154, -1563], [-146, -1564]], 8);
		wait(11, () => { seen.add(she('anne').doing); const l = luau('return workspace.Gameplay.Battleground.Decorations.Area7.Rows.Windows.anne:GetAttribute("Lit")')[0]; if (l) lit = true; else if (lit) dark = true; return she('anne').doing === 'weep' && dark; });
		check(seen.has('show') && lit && dark, `she has run to her window, and her breath has put the light out (${[...seen]})`);
		const a = she('anne'); check(a.doing === 'weep' && Math.hypot(a.x + 95.5, a.z + 1568.7) < 1, `now she weeps under it (${a.x.toFixed(1)}, ${a.z.toFixed(1)})`);
		let most = 0; walk([[-120, -1561], [-88.5, -1562.4], [-87, -1566], [-87, -1576]], 7.6, () => { most = Math.max(most, she('anne').attention); });
		check(!gone() && she('anne').doing !== 'run', `crouched he goes by her into the house (she has noticed ${most.toFixed(2)})`);
	},
	candle() {
		scenes.showing(); walk([[-93, -1576]], 7.6); const far = press('Candle_anne'); check(far !== false && far < 8, `the candle can be lit (${far})`);
		const came = wait(20, () => she('anne').doing === 'inside'); check(came > 0, `she comes home after ${came.toFixed(1)} s`); check(!gone(), 'and does nothing to him');
		wait(1); const [f, b] = luau('local r = _G.trial.dev return r.door("anne_front").open, r.door("anne_back").open'); check(!f && !b, 'both doors are shut'); check(/She is home/.test(said()), 'it is said');
		walk([[-96, -1586]], 7.6); press('Door_anne_back'); place.run(0.3); check(luau('return _G.trial.dev.door("anne_back").open')[0], 'from within the back door opens');
		walk([[-96, -1594]], 8); wait(4); check(!luau('return _G.trial.dev.door("anne_back").open')[0], 'and falls shut behind him');
	},
	light() {
		begin(-43, -1608); open(true); walk([[-24, -1604]], 8); const woke = wait(6, () => /rise|run/.test(she('bess').doing)); check(woke >= 0, `an open lantern wakes Bess after ${woke.toFixed(1)} s (${she('bess').doing})`);
		const t = wait(8, gone); check(t > 0 && t < 5, `she is at him ${t.toFixed(1)} s later, and he is in her arms`); check(place.sent.some((s) => /CaughtEvent/.test(s.remote) && place.get(s.args[0], 'kind') === 'mourner'), 'his screen is told');
		// and one who shuts a door between them
		begin(42, -1606); open(true); luau('local b = _G.trial.dev.women().brain b.byId.bess.at = Vector3.new(20, 2, -1606)'); wait(4, () => she('bess').doing === 'run'); press('Door_home_front'); open(false);
		wait(7); check(!gone(), `a door shut in her face: he lives (she ${she('bess').doing})`);
	},
	maud() {
		begin(-46, -1608); const seen = new Set(); let near = 99;
		const t = wait(40, () => { const [phase, x, z] = luau('local m = _G.trial.dev.maud() return m.phase(), m.at().X, m.at().Z'); seen.add(phase); if (phase === 'goes') { const [px, pz] = at(); near = Math.min(near, Math.hypot(px - x, pz - z)); } return phase === 'gone'; });
		check(t > 8 && seen.has('goes'), `she has come and gone in ${t.toFixed(1)} s, ${near.toFixed(1)} from him`); check(luau('return _G.folder:FindFirstChild("HerLoaf") ~= nil')[0], 'the loaf lies on the step');
		check(she('bess').doing !== 'run', 'and nobody was woken');
	},
	bells() {
		begin(140, -1652); luau('_G.trial.dev.tie("all")'); check(/Pull the rope/.test(said()), 'all three are tied: "Pull the rope"');
		walk([[150.5, -1646.5]], 8); const far = press('Winch'); check(far !== false && far < 9, `he pulls the rope (${far})`); wait(1.2); check(!/run|rise/.test(state()), 'nobody is awake yet');
		const up = () => luau('return _G.lift * 26')[0], rose = () => { const r = she('rose'), [x, z] = at(); return Math.hypot(r.x - x, r.z - z); };
		walk([[142, -1652], [142, -1690], [142, -1722]], 24); const came = up(); wait(4, () => up() >= 4.4 || gone()); const near = rose(); walk([[142, -1731]], 8); const t = wait(12, () => luau('return _G.done ~= nil')[0]);
		check(t >= 0 && !gone(), `he comes to the gate (${came.toFixed(1)} high), waits, goes under it crouched with Rose ${near.toFixed(1)} from him, and is out alive`); check(Math.abs(luau('return _G.lift * 26')[0] - 12) < 0.3, 'it stands twelve high');
		wait(6); check(!gone(), `behind the gate nobody takes him: ${state()}`);
	},
	loud() {
		begin(142, -1660); luau('_G.trial.dev.pull()'); place.run(1.2); const up = (state().match(/ (rise|run)/g) || []).length; check(up === 7, `with no bell tied all seven are up at once (${up})`);
		const t = wait(20, gone); check(t > 0, `who only stands there is taken after ${t.toFixed(1)} s`);
	},
	lit() {
		begin(142, -1660); for (const h of ['anne', 'joan', 'ellen', 'kate', 'bess', 'agnes', 'rose']) luau('_G.trial.dev.light(...)', h);
		const t = wait(75, () => /home 7/.test(state())); check(t > 0, `all seven are home after ${t.toFixed(1)} s`); wait(1); check(luau('return _G.deed == true and _G.prize')[0] === 'deed_rows_letters', 'the deed is done and paid'); check(/Every window has a light/.test(said()), 'it is said');
		luau('_G.trial.dev.pull()'); wait(11.5); check(!gone() && luau('return _G.done ~= nil')[0], 'the gate screams, and nobody comes');
	},
	again() {
		scenes.bells(); begin(); const [lit, tied, lift] = luau('local r = workspace.Gameplay.Battleground.Decorations.Area7.Rows local l, t = 0, 0 for _, w in r.Windows:GetChildren() do if w:GetAttribute("Lit") then l += 1 end end for _, b in r.Works.Bells:GetChildren() do if b:GetAttribute("Tied") then t += 1 end end return l, t, _G.lift');
		check(lit === 0 && tied === 0 && lift === 0, `a second run: ${lit} windows lit, ${tied} bells tied, the gate at ${lift}`);
	},
};
for (const name of only.length ? only : Object.keys(scenes).filter((n) => n !== 'showing')) { console.log(name); try { scenes[name](); } catch (e) { check(false, `${name}: ${String(e && e.stack || e).slice(0, 900)}`); } }
console.log(`${wrong.length ? `${wrong.length} wrong` : 'all well'}  (${((Date.now() - began) / 1000).toFixed(1)} s)`);
process.exit(wrong.length ? 1 : 0);

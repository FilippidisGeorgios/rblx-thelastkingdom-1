'use strict';
/*
	checks/pesthouse_tape.js - A SCENE OF THE PEST HOUSE, SERVER AND SCREEN TOGETHER, without Studio. The whole server plays it
	(pesthouse_people.js) and everything that a screen could read of it is written down, twenty times a second: every flame, door, board and
	blanket, the Nurse, the sleepers, the person and their torch. Then the whole client, in a place of its own, is given exactly that again
	(pesthouse_eyes.js). So what the pictures show is what the real rules did, seen by the real screen.

		const tape = record(function* (G, me) { ... })            the script of one person: Puppet in pesthouse_people.js
		replay(E, tape, { from, to, look(t, now), each(t, now) })

	A tape is plain JSON: `keep(name, make)` writes it into $TEMP/film/pest and takes it from there the next time (`FRESH=1`: anew).
	Not a check by itself: checks/pesthouse_film.js takes pictures with it, checks/pesthouse_screen.js measures.
*/
const fs = require('node:fs');
const { Game, DT } = require('./pesthouse_people.js');

const WHAT = ['Candles', 'Fires', 'Hearth', 'Torch', 'Doors', 'Window', 'Shared', 'Lamps', 'Lying', 'Hiding', 'Lamb', 'Zones'];
const HOUSE = 'Workspace.Gameplay.Battleground.Decorations.Area1.PestHouse';
const TIMES = new Set(['Wind', 'Drawn', 'At', 'Shut']); // attributes that are moments of the clock

/* Things by their way in the tree; brothers of one name by their number. */
const INDEX = `
	local house, what = ...
	local list, ways = { house }, { "" }
	local function walk(at, way)
		local count = {}
		for _, d in at:GetChildren() do
			count[d.Name] = (count[d.Name] or 0) + 1
			local own = way .. "/" .. d.Name .. "#" .. count[d.Name]
			table.insert(list, d)
			table.insert(ways, own)
			walk(d, own)
		end
	end
	for name in string.gmatch(what, "%a+") do
		local f = house:FindFirstChild(name)
		if f then table.insert(list, f) table.insert(ways, "/" .. name) walk(f, "/" .. name) end
	end
	return list, ways`;

const WATCH = `
	local list = ...
	local PROPS = { "Transparency", "Enabled", "Brightness", "Range" }
	local was, attrs = {}, {}
	local CollectionService, Players = game:GetService("CollectionService"), game:GetService("Players")
	local tape = {}
	local function value(v)
		local t = typeof(v)
		if t == "CFrame" then return { "c", v:GetComponents() } end
		if t == "Vector3" then return { "v", v.X, v.Y, v.Z } end
		if t == "number" or t == "boolean" or t == "string" then return { "p", v } end
		return nil
	end
	-- what is another than at the last look: { which, "." name or "@" attribute, value }
	function tape.look()
		local out = {}
		for i, d in list do
			local mine = was[i]
			local first = mine == nil
			if first then
				mine = { props = {}, attrs = {} }
				for _, name in PROPS do
					local ok, v = pcall(function() return (d :: any)[name] end)
					if ok and v ~= nil then mine.props[name] = v end
				end
				if d:IsA("BasePart") then mine.at = d.CFrame end
				for name, v in d:GetAttributes() do mine.attrs[name] = v end
				was[i] = mine
				continue
			end
			if mine.at and d.CFrame ~= mine.at then
				mine.at = d.CFrame
				table.insert(out, { i, ".CFrame", value(d.CFrame) })
			end
			for name, v in mine.props do
				local now = (d :: any)[name]
				if now ~= v then
					mine.props[name] = now
					table.insert(out, { i, "." .. name, value(now) })
				end
			end
			local now = d:GetAttributes()
			for name, v in now do
				if mine.attrs[name] ~= v then
					mine.attrs[name] = v
					local x = value(v)
					if x then table.insert(out, { i, "@" .. name, x }) end
				end
			end
			for name in mine.attrs do
				if now[name] == nil then
					mine.attrs[name] = nil
					table.insert(out, { i, "@" .. name, { "n" } })
				end
			end
		end
		return out
	end
	-- the dead that are about: { number, name, where, attributes }
	local numbers, n = {}, 0
	function tape.dead()
		local out = {}
		for _, m in CollectionService:GetTagged("TLK_Undead") do
			if m:IsA("Model") and m.PrimaryPart and m:IsDescendantOf(workspace) then
				if not numbers[m] then n += 1 numbers[m] = n end
				local a = {}
				for name, v in m:GetAttributes() do
					if type(v) ~= "userdata" and type(v) ~= "vector" then table.insert(a, name) table.insert(a, v) end
				end
				table.insert(out, { numbers[m], m.Name, { m.PrimaryPart.CFrame:GetComponents() }, a })
			end
		end
		return out
	end
	-- what the body of the person says ("Caught" and its like)
	function tape.body()
		local c, a = Players:GetPlayers()[1].Character, {}
		for name, v in if c then c:GetAttributes() else {} do
			if name ~= "ScenePose" and type(v) ~= "userdata" and type(v) ~= "vector" then table.insert(a, name) table.insert(a, v) end
		end
		return a
	end
	function tape.now() return workspace:GetServerTimeNow() end
	return tape`;

/* Everything one scene says to a screen. `script(G, me)` gives the generator of what the person does. */
function record(script, { seed = 1, most = 90, danger = 0, people = ['puppet'], bad = (t) => { throw new Error(t); } } = {}) {
	const G = new Game({ seed, people, danger, bad }), { place } = G, house = place.find(HOUSE);
	const [list, ways] = place.luau(INDEX, house, WHAT.join(' ')), [tape] = place.luau(WATCH, list);
	const ask = (name) => place.toJS(place.call(place.get(tape, name))[0]);
	const me = G.people[0], frames = [], marks = {}; let heard = place.sent.length;
	/* The moments the server tells this one screen: that she has them (Trial/Catch). */
	const told = () => { const now = place.sent.slice(heard).filter((s) => s.to === me.player && /CaughtEvent$/.test(s.remote)).map((s) => ({ kind: String(place.get(s.args[0], 'kind')), seconds: place.get(s.args[0], 'seconds') })); heard = place.sent.length; return now; };
	G.mark = (name, what) => { marks[name] = what === undefined ? G.time : what; };
	me.does(() => script(G, me)); ask('look');
	const end = G.time + most;
	while (G.time < end && !G.people.every((p) => p.idle)) {
		G.tick();
		frames.push({ t: G.time, now: ask('now'), you: [me.at[0], me.at[1], me.yaw * 180 / Math.PI], alive: me.alive, caught: me.caught, torch: me.torch ? [me.torch.lit, me.torch.left, me.torch.full] : null, changes: ask('look'), dead: ask('dead'), body: ask('body'), told: told() });
	}
	return { ways: place.toJS(ways), frames, marks };
}

/* From the folder of the films if it is there. */
function keep(name, make) {
	const folder = `${process.env.TEMP}/film/pest`, file = `${folder}/${name}.json`;
	if (!process.env.FRESH && fs.existsSync(file)) return JSON.parse(fs.readFileSync(file, 'utf8'));
	const tape = make(); fs.mkdirSync(folder, { recursive: true }); fs.writeFileSync(file, JSON.stringify(tape)); return tape;
}

const APPLY = `
	local list = ...
	local cfg = require(game:GetService("ReplicatedStorage").Config.PestHouse)
	local CollectionService = game:GetService("CollectionService")
	local shelf = game:GetService("ReplicatedStorage").TLK_Bodies
	local api = {}
	local function value(kind, ...)
		if kind == "c" then return CFrame.new(...) elseif kind == "v" then return Vector3.new(...) elseif kind == "n" then return nil end
		return (...)
	end
	function api.set(i, name, kind, ...)
		local d, v, own = list[i], value(kind, ...), string.sub(name, 2)
		if not d then return end
		if string.sub(name, 1, 1) == "@" then
			d:SetAttribute(own, v)
			if own == "Fixture" then CollectionService:AddTag(d, "TLK_Fixture") end
		else (d :: any)[own] = v end
	end
	local dead, small = {}, { "dead_villager", "dead_soldier", "dead_buried", "dead_scullion", "dead_burned" }
	function api.dead(n, name, ...)
		local m = dead[n]
		if not m then
			m = (if name == cfg.Nurse.Id then shelf.dead_nurse else shelf[small[n % #small + 1]]):Clone() -- (which of the five he was, the server did not say)
			if name == cfg.Nurse.Id then require(game:GetService("ServerScriptService").Server.Domain.HunterGlow).put(m, cfg.Nurse.Glow) end
			m.PrimaryPart.Anchored = true
			m:PivotTo(CFrame.new(...))
			m.Parent = workspace
			dead[n] = m
		end
		m:PivotTo(CFrame.new(...))
		return m
	end
	function api.tag(n) CollectionService:AddTag(dead[n], "TLK_Undead") end
	function api.gone(n) if dead[n] then dead[n]:Destroy() dead[n] = nil end end
	function api.caught(by, kind, seconds) return game:GetService("ReplicatedStorage").Remotes.CaughtEvent.OnClientEvent, { kind = kind, by = by, seconds = seconds } end
	return api`;

/*
	Gives the tape to an opened screen (pesthouse_eyes.js), from `from` to `to` (seconds of the tape). `look(t, frame)` says where they look:
	{ yaw, pitch }, nothing: as the person of the scene stood; `each(t, frame)` before every picture; false ends it. What was before `from` is given at once.
*/
function replay(E, tape, { from = 0, to = Infinity, look, each } = {}) {
	const { place } = E;
	if (!E.list) { const [list, ways] = place.luau(INDEX, E.house, WHAT.join(' ')); E.list = list; E.ways = new Map(place.toJS(ways).map((w, i) => [w, i + 1])); [E.apply] = place.luau(APPLY, list); }
	const fn = Object.fromEntries(['set', 'dead', 'tag', 'gone', 'caught'].map((n) => [n, place.get(E.apply, n)]));
	const map = tape.ways.map((w) => E.ways.get(w)), about = new Set();
	const shift = () => E.now();
	/* The attributes of a thing as they are now: new ones, and none that is not there any more. */
	const says = (thing, attrs) => {
		const now = new Map(); for (let k = 0; k < attrs.length; k += 2) now.set(attrs[k], attrs[k + 1]);
		for (const [name, v] of now) if (!thing.taped || thing.taped.get(name) !== v) E.say(thing, name, v);
		for (const name of thing.taped ? thing.taped.keys() : []) if (!now.has(name)) E.say(thing, name, undefined);
		thing.taped = now;
	};
	const give = (f, moment) => {
		if (f.body && f.alive) says(E.X.prop(E.me, 'Character'), f.body);
		for (const [i, name, [kind, ...v]] of f.changes) if (map[i - 1]) place.call(fn.set, map[i - 1], name, kind, ...(TIMES.has(name.slice(1)) && typeof v[0] === 'number' ? [v[0] - f.now + moment] : v));
		const here = new Set();
		for (const [n, , at, attrs] of f.dead) {
			here.add(n); const type = attrs[attrs.indexOf('Type') + 1], [m] = place.call(fn.dead, n, type, ...at); if (type === E.num('Nurse', 'Id')) E.her = m;
			says(m, attrs); if (!about.has(n)) { about.add(n); place.call(fn.tag, n); }
		}
		for (const n of about) if (!here.has(n)) { about.delete(n); place.call(fn.gone, n); }
		for (const c of f.told || []) if (E.her) place.fire(...place.call(fn.caught, E.her, c.kind, c.seconds));
		const lit = f.torch && f.torch[0];
		if (!f.torch) { if (E.held) E.torch(null); } else if (!E.held) E.torch({ left: f.torch[1], lit }); else if (lit !== E.burning) E.flame(lit, f.torch[1]); else if (lit && Math.abs(f.torch[1] - (E.left ?? 0)) > 0.4) E.flame(true, f.torch[1]);
		if (f.torch && (lit !== E.burning || Math.abs(f.torch[1] - (E.left ?? 0)) > 0.4)) { E.burning = lit; E.left = f.torch[1]; }
	};
	const { frames } = tape; let i = 0;
	const start = Math.max(from, frames[0].t);
	while (i < frames.length - 1 && frames[i].t < start) { give(frames[i], shift() - (start - frames[i].t)); i++; }
	const stand = (a, b, k) => { const w = b.you[2] - a.you[2], turn = w - 360 * Math.round(w / 360); E.you.at = [a.you[0] + (b.you[0] - a.you[0]) * k, E.num('Floor'), a.you[1] + (b.you[1] - a.you[1]) * k]; return a.you[2] + turn * k; };
	for (let t = start; t < to && i < frames.length; t += 1 / 60) {
		while (i < frames.length && frames[i].t <= t + 1e-9) { give(frames[i], shift()); i++; }
		if (i >= frames.length) break;
		const b = frames[i], a = frames[Math.max(0, i - 1)], k = Math.min(1, Math.max(0, (t - a.t) / DT)), yaw = stand(a, b, k), eye = look && look(t, b);
		E.you.yaw = eye ? eye.yaw : yaw; E.you.pitch = eye ? eye.pitch : 0;
		if (each && each(t, b) === false) break;
		E.step();
	}
}

module.exports = { record, replay, keep };

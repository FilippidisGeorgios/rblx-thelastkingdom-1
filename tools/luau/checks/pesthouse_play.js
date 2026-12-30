'use strict';
/*
	checks/pesthouse_play.js - somebody plays the Pest House, without Studio. Not a check by itself: checks/pesthouse.js (the times, the
	deaths) and checks/pesthouse_reel.js (the pictures) ask for it.

		const { Game } = require('./pesthouse_play.js');
		const G = new Game({ seed: 1, people: ['careful'] });     the whole server of the game, booted, with the house and the Nurse in it
		G.play(720);                                              until the gate is open, or so many seconds
		G.people[0].log                                           what became of him

	WHAT IS REAL: every service of the server (the trial, the torch, the deaths, the camps), the house as its tool builds it, her brain.
	WHAT IS NOT: the players. They are the few rules below: eyes (a cone of 112 degrees, as far as something is lit), a memory of what they
	have seen, and somewhere to go. They know nothing of the plan: they find the rooms, the fires and the candles by seeing them.
	There are no bodies that push one another here, so the small dead get up but do not walk.
*/
const path = require('node:path');
const { stage, X } = require('./pesthouse_stage.js');
const R = require('../runtime.js');

const DT = 0.05, HALF = 56 * Math.PI / 180;
const hyp = Math.hypot;
const wrap = (a) => a - 2 * Math.PI * Math.round(a / (2 * Math.PI));

/*
	The kinds. pace: studs a second; look: how long he stands and looks about when he comes into a room; relight: below this share of his
	flame he goes to a candle, `near`: and to one that is so near anyway below `top`; reads: the page; runs: how much of the time he runs;
	heed: what he does when he sees her (seconds he stands); hands: whether he takes hold of whatever offers an E.
*/
const KINDS = {
	careful: { pace: 13, look: 2.2, relight: 0.42, near: 16, top: 0.66, reads: true, runs: 0, heed: 1.6, wakes: 3.5 },
	runner: { pace: 16, look: 0, relight: 0.2, near: 6, top: 0.4, reads: false, runs: 1, heed: 0, wakes: 1.5 },
	stander: { pace: 13, look: 6, relight: 0.3, near: 10, top: 0.5, reads: true, runs: 0, heed: 9, wakes: 5 },
	careless: { pace: 16, look: 0.6, relight: 0, near: 0, top: 0, reads: false, runs: 0.35, heed: 0.8, wakes: 2 },
};

/* A small random of our own, so that a seed plays the same game again. */
const chance = (seed) => { let a = seed >>> 0 || 1; return () => { a = (a + 0x6D2B79F5) >>> 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; };

class Game {
	constructor({ seed = 1, people = ['careful'], bad = (text) => { throw new Error(text); }, say = false, danger = 0 } = {}) {
		this.seed = seed; this.time = 0; this.notes = []; this.events = [];
		const print = (kind, text, trace) => {
			if (kind === 'error') bad(`${text}${trace ? `\n${trace}` : ''}`);
			else if (kind === 'warn' && /pesthouse|nurse|Torch|Trial/i.test(text)) bad(`warned: ${text}`);
			else if (say && kind !== 'print') console.log(`        (${String(text).slice(0, 180)})`);
		};
		const S = this.stage = stage({ options: { side: 'server', seed, print } });
		const { place } = S;
		this.place = place;
		this.said = [S.said, String(place.runFile(path.join(place.root, 'tools/BuildNurse.luau'))[0])];
		[this.api] = place.luau(LUA, danger);
		place.boot();
		this.cfg = place.toJS(place.luau('local c = {} for k, v in require(game.ReplicatedStorage.Config.PestHouse) do if type(v) ~= "function" then c[k] = v end end return c')[0]);
		this.map = new Map_(this);
		this.fn = {};
		for (const name of ['look', 'put', 'prompts', 'press', 'choose', 'trial']) this.fn[name] = place.get(this.api, name);
		this.people = people.map((kind, i) => new Person(this, kind, ['Edda', 'Bram', 'Wulf', 'Osric'][i], i));
		this.tell = 0; this.seldom = 0;
	}

	/* One twentieth of a second: everybody is put where he goes, the server lives through it, and what is true then is read. */
	tick() {
		const { place } = this;
		for (const p of this.people) p.stand();
		place.run(DT);
		this.time += DT;
		this.read();
		if ((this.seldom -= DT) <= 0) { this.seldom = 0.25; this.prompts = readPrompts(this); }
		for (const p of this.people) p.sense();
		for (const p of this.people) p.think(DT);
	}

	read() {
		const t = place_(this, 'look');
		this.nurse = t.nurse; this.fires = t.fires; this.lit = new Set(t.candles); this.done = t.done; this.count = t.count; this.risen = t.risen;
		t.people.forEach((q, i) => this.people[i].told(q));
		if (this.done && this.doneAt === undefined) this.doneAt = this.time;
	}

	/* Until everybody is through the gate, or `most` seconds. `each(game)` after every step; false ends it. */
	play(most = 900, each) {
		const end = this.time + most;
		while (this.time < end) { this.tick(); if (each && each(this) === false) break; if (this.doneAt !== undefined && this.people.every((p) => p.out)) break; }
		return this;
	}

	/* Somebody has held E long enough at the prompt so named. */
	press(person, name) { const [signal] = this.place.call(this.fn.press, person.nth + 1, name); if (signal !== undefined) this.place.fire(signal, person.player); }
	/* Somebody who lies there presses one of the buttons (Shared/Death: "Revive", "Wait", "Lobby"). */
	choose(person, what) { this.place.fire(this.place.call(this.fn.choose)[0], person.player, R.fromText ? R.fromText(what) : what); }

	/* What was sent to the screens since the last time this was asked. */
	news() { const s = this.place.sent, from = this.heard || 0; this.heard = s.length; return s.slice(from); }
}
const place_ = (G, name, ...args) => G.place.toJS(G.place.call(G.fn[name], ...args)[0]);

/* The ground, in squares of one stud: where a body may stand, where one sees over, which room it is. */
class Map_ {
	constructor(G) {
		const { Box } = G.cfg;
		this.x0 = Box.X0 - 4; this.z0 = Box.Z0 - 24; this.w = Box.X1 + 4 - this.x0; this.h = -26 - this.z0;
		const [free, open, rooms] = G.place.luau(`
			local R = game:GetService("ReplicatedStorage")
			local H, PestPlan = require(R.Config.PestHouse), require(R.Shared.World.PestPlan)
			local x0, z0, w, h = ...
			local more = { { id = "yard", X0 = -34, X1 = 34, Z0 = -88, Z1 = -28 }, { id = "gate", X0 = 128, X1 = 164, Z0 = -240, Z1 = -220 } }
			local plan = PestPlan.new(H, 1, { more = more })
			local free, open, rooms = table.create(w * h, false), table.create(w * h, false), {}
			for j = 0, h - 1 do for i = 0, w - 1 do
				local x, z = x0 + i + 0.5, z0 + j + 0.5
				free[j * w + i + 1] = plan:isFree(x, z)
				open[j * w + i + 1] = plan:sees(x, z, x, z)
				rooms[j * w + i + 1] = plan:roomAt(x, z) or ""
			end end
			return free, open, rooms`, this.x0, this.z0, this.w, this.h).map((t) => G.place.toJS(t));
		this.free = Uint8Array.from(free, Number); this.open = Uint8Array.from(open, Number); this.rooms = rooms;
		this.n = this.w * this.h;
		this.queue = new Int32Array(this.n);
	}
	cell(x, z) { const i = Math.floor(x - this.x0), j = Math.floor(z - this.z0); return i < 0 || j < 0 || i >= this.w || j >= this.h ? -1 : j * this.w + i; }
	at(c) { return [this.x0 + (c % this.w) + 0.5, this.z0 + Math.floor(c / this.w) + 0.5]; }
	/* Is there nothing higher than the eyes between the two? */
	sees(ax, az, bx, bz) {
		const d = hyp(bx - ax, bz - az), n = Math.ceil(d / 0.6);
		for (let k = 1; k < n; k++) { const c = this.cell(ax + (bx - ax) * k / n, az + (bz - az) * k / n); if (c < 0 || !this.open[c]) return false; }
		return true;
	}
	clear(ax, az, bx, bz) {
		const d = hyp(bx - ax, bz - az), n = Math.ceil(d / 0.4);
		for (let k = 1; k <= n; k++) { const c = this.cell(ax + (bx - ax) * k / n, az + (bz - az) * k / n); if (c < 0 || !this.free[c]) return false; }
		return true;
	}
}

class Person {
	constructor(G, kind, name, nth) {
		Object.assign(this, { G, kind, name, nth, k: KINDS[kind], rnd: chance(G.seed * 7919 + nth * 131 + 17) });
		this.player = G.place.addPlayer({ name });
		this.at = [-2 + 5 * nth, -36 - 3 * nth]; this.yaw = Math.PI; this.v = [0, 0];
		this.seen = new Uint8Array(G.map.n); this.dist = new Float64Array(G.map.n); this.from = new Int32Array(G.map.n);
		this.known = { fires: {}, candles: {}, page: false }; // what he has seen of them
		this.log = { deaths: [], fires: [], relit: 0, out: 0, dark: 0, looks: 0, way: 0, rooms: {}, met: 0 };
		this.alive = true; this.torch = null; this.state = { wait: 0 }; this.stamina = 6; this.visited = new Set();
		this.lastRoom = ''; this.goal = null; this.plan = null; this.planned = -9; this.busy = null;
	}

	/* What the server says of him. */
	told(q) {
		const was = this.torch;
		if (q.char !== this.char) { this.char = q.char; if (q.x !== undefined) this.at = [q.x, q.z]; this.yaw = Math.PI; this.v = [0, 0]; this.busy = null; this.goal = null; this.plan = null; this.woke = this.G.time; }
		const dead = !q.alive;
		if (dead && this.alive) { this.log.deaths.push({ t: this.G.time, at: this.at.slice(), room: this.room(), by: this.taken ? 'nurse' : 'other', left: was ? was.left : 0 }); this.fell = this.G.time; this.taken = false; }
		this.alive = !dead;
		if (q.caught && !this.caught) { this.taken = true; this.at = [q.x, q.z]; }
		this.caught = q.caught;
		this.torch = q.has ? { lit: q.lit, left: q.left, full: q.full } : null;
		if (was && this.torch && was.lit && !this.torch.lit && this.alive) this.log.out++;
		if (this.alive && !this.caught && (!this.torch || !this.torch.lit) && this.dark()) this.log.dark += DT;
	}
	room() { const c = this.G.map.cell(...this.at); return c < 0 ? '' : this.G.map.rooms[c]; }
	dark() { const r = this.room(); return r !== '' && r !== 'wash' && r !== 'yard' && r !== 'gate'; }

	stand() { if (this.alive && !this.caught) this.G.place.call(this.G.fn.put, this.nth + 1, this.at[0], this.at[1], this.yaw, this.v[0], this.v[1]); }

	//---------------------------------------------------------------- his eyes
	/* How far off something can be made out from here: where it is lit. */
	lights() {
		const { G } = this, list = [];
		for (const p of G.people) if (p.alive && p.torch && p.torch.lit) list.push([...p.at, 10 + 8 * Math.min(1, p.torch.left / p.torch.full * 3)]);
		for (const f of G.fires) if (f.burning) list.push([f.x, f.z, 30]);
		for (let i = 0; i < 5; i++) if ([1, 2, 3].some((k) => G.lit.has(`c${String(3 * i + k).padStart(2, '0')}a`))) list.push([G.cfg.Pairs[3 * i + 1], -103, 15]);
		if (G.count >= 4) list.push([130, -170, 90]);
		return list;
	}
	sense() {
		if (!this.alive) return;
		const { G } = this, { map } = G, t = G.time;
		if (t < (this.nextLook || 0)) return;
		this.nextLook = t + 0.2;
		const [ax, az] = this.at, lit = this.lights(), rays = 75;
		for (let k = 0; k < rays; k++) {
			const a = this.yaw + (k / (rays - 1) - 0.5) * 2 * HALF, dx = -Math.sin(a), dz = -Math.cos(a);
			for (let d = 0.5; d < 44; d += 0.7) {
				const x = ax + dx * d, z = az + dz * d, c = map.cell(x, z);
				if (c < 0) break;
				if (!this.seen[c]) {
					const r = map.rooms[c];
					if (d < 4 || r === 'wash' || r === 'yard' || r === 'gate' || lit.some((l) => (x - l[0]) ** 2 + (z - l[1]) ** 2 < l[2] ** 2)) this.seen[c] = 1;
				}
				if (!map.open[c]) break;
			}
		}
		const inView = (x, z, far) => { const dx = x - ax, dz = z - az, d = hyp(dx, dz); return d < far && (d < 2 || Math.abs(wrap(Math.atan2(-dx, -dz) - this.yaw)) < HALF) && map.sees(ax, az, x, z); };
		for (const c of G.cfg.Candles) if (inView(c.at[0], c.at[2], 130) || hyp(c.at[0] - ax, c.at[2] - az) < 3) { const on = G.lit.has(c.id); this.known.candles[c.id] = { at: [c.at[0], c.at[2]], on }; }
		for (const f of G.fires) {
			const lamp = lit.some((l) => hyp(f.x - l[0], f.z - l[1]) < l[2]);
			if (inView(f.x, f.z, f.burning ? 130 : 34) && (f.burning || lamp)) this.known.fires[f.id] = { id: f.id, at: [f.x, f.z], on: f.burning, lit: f.counted };
		}
		const n = G.nurse, sees = n.here && inView(n.x, n.z, 34);
		if (sees && !this.sees) { this.log.met++; this.sawAt = t; }
		this.sees = sees;
	}

	//---------------------------------------------------------------- his ways
	/* How far everything he knows of is from here (`dist`), and by which square (`from`). */
	flood(also) {
		const { map } = this.G, { dist, from } = this, q = map.queue, { w } = map;
		dist.fill(Infinity);
		let c = map.cell(...this.at);
		if (c < 0) return;
		if (!map.free[c]) { let best = -1, far = 9e9; for (let j = -3; j <= 3; j++) for (let i = -3; i <= 3; i++) { const n = c + j * w + i; if (map.free[n]) { const d = i * i + j * j; if (d < far) { far = d; best = n; } } } if (best < 0) return; c = best; }
		// (a queue is enough: steps of 1 and 1.41, put right where a shorter way turns up)
		let head = 0, tail = 0; const inq = this.inq || (this.inq = new Uint8Array(map.n)); inq.fill(0);
		dist[c] = 0; from[c] = -1; q[tail++] = c; inq[c] = 1;
		while (head !== tail) {
			const a = q[head]; head = (head + 1) % map.n; inq[a] = 0;
			for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) {
				if (!i && !j) continue;
				const b = a + j * w + i;
				if (b < 0 || b >= map.n || !map.free[b] || !(this.seen[b] || (also && also(b)))) continue;
				if (i && j && !(map.free[a + i] && map.free[a + j * w])) continue;
				const d = dist[a] + (i && j ? 1.414 : 1);
				if (d < dist[b] - 1e-6) { dist[b] = d; from[b] = a; if (!inq[b]) { q[tail] = b; tail = (tail + 1) % map.n; inq[b] = 1; } }
			}
		}
	}
	/* The nearest square he knows from which `at` can be reached with a hand. */
	beside(at, reach) {
		const { map } = this.G; let best = -1, far = Infinity;
		const r = Math.ceil(reach), c = map.cell(...at); if (c < 0) return null;
		for (let j = -r; j <= r; j++) for (let i = -r; i <= r; i++) { const n = c + j * map.w + i; if (n < 0 || n >= map.n || !isFinite(this.dist[n])) continue; const p = map.at(n), d = hyp(p[0] - at[0], p[1] - at[1]); if (d <= reach && map.sees(p[0], p[1], p[0] + (at[0] - p[0]) * 0.7, p[1] + (at[1] - p[1]) * 0.7) && this.dist[n] + d * 0.3 < far) { far = this.dist[n] + d * 0.3; best = n; } }
		return best < 0 ? null : { cell: best, at: map.at(best), far: this.dist[best] };
	}
	/* The nearest edge of what he knows, rather ahead than behind him; `toward`: rather that way. */
	edge(toward) {
		const { map } = this.G, { w } = map; let best = null, least = Infinity;
		for (let c = w + 1; c < map.n - w - 1; c++) {
			const d = this.dist[c];
			if (!isFinite(d) || d < 1.5) continue;
			const r = map.rooms[c]; if (r === 'yard' || r === 'gate') continue;
			let blank = 0;
			for (const s of [1, -1, w, -w]) if (!this.seen[c + s]) blank++;
			if (!blank) continue;
			const p = map.at(c), dx = p[0] - this.at[0], dz = p[1] - this.at[1], turn = Math.abs(wrap(Math.atan2(-dx, -dz) - (this.heading ?? this.yaw)));
			let score = d + turn * 7;
			if (toward) score = d * 0.5 + hyp(p[0] - toward[0], p[1] - toward[1]) * 1.6;
			if (score < least) { least = score; best = { cell: c, at: p, far: d }; }
		}
		return best;
	}
	path(cell) {
		const { map } = this.G, cells = [];
		for (let c = cell; c >= 0 && cells.length < 4000; c = this.from[c]) cells.push(c);
		cells.reverse();
		// pulled straight
		const pts = cells.map((c) => map.at(c)), out = []; let i = 0, here = this.at;
		while (i < pts.length) { let j = Math.min(pts.length - 1, i + 40); while (j > i && !map.clear(here[0], here[1], pts[j][0], pts[j][1])) j--; out.push(pts[j]); here = pts[j]; i = j + 1; }
		return out;
	}

	//---------------------------------------------------------------- what he does
	face(at, dt, quick = 7) { const want = Math.atan2(-(at[0] - this.at[0]), -(at[1] - this.at[1])), off = wrap(want - this.yaw); this.yaw += Math.max(-quick * dt, Math.min(quick * dt, off)); return Math.abs(off) < 0.25; }
	speed(dt) {
		const { k } = this, wantRun = this.rush || (k.runs === 1 ? true : k.runs > 0 && (Math.floor(this.G.time / 5) * 0.618 % 1) < k.runs);
		if (wantRun && (this.stamina > 0.2 && !this.spent)) { this.stamina -= dt; if (this.stamina <= 0.2) this.spent = true; return 24; }
		this.stamina = Math.min(6, this.stamina + dt * 0.4); if (this.stamina > 3) this.spent = false;
		return this.rush ? 16 : k.pace;
	}
	walk(dt) {
		const p = this.plan; this.v = [0, 0];
		if (!p || !p.length) return true;
		let left = this.speed(dt) * dt; const from = this.at.slice();
		while (left > 1e-6 && p.length) {
			const dx = p[0][0] - this.at[0], dz = p[0][1] - this.at[1], d = hyp(dx, dz);
			if (d <= left) { this.at = p.shift().slice(); left -= d; } else { this.at = [this.at[0] + dx / d * left, this.at[1] + dz / d * left]; left = 0; }
		}
		this.v = [(this.at[0] - from[0]) / dt, (this.at[1] - from[1]) / dt];
		this.log.way += hyp(this.at[0] - from[0], this.at[1] - from[1]);
		if (p.length) { this.face(p[0], dt); this.heading = Math.atan2(-this.v[0], -this.v[1]); }
		return !p.length;
	}
	/* Holds E at the prompt so named, when it is offered to him and near enough. */
	press(name) {
		const pr = this.G.prompts.find((q) => q.name === name && q.on && this.offered(q));
		if (!pr) return false;
		const reach = pr.by !== undefined ? pr.by : Math.max(Math.min(pr.reach, 4.2), pr.reach * 0.7), y = Math.max(5.3 - 2.6, Math.min(5.3 + 2.4, pr.y));
		if (Math.hypot(pr.x - this.at[0], pr.z - this.at[1], pr.y - y) > reach) return false;
		this.busy = { name, at: [pr.x, pr.z], till: this.G.time + 0.35 + pr.hold };
		return true;
	}
	offered(q) {
		const t = this.torch, low = t && (!t.lit || t.left / t.full <= this.G.cfg.Torch.Low);
		if (q.needs === 'torch') return !t;
		if (q.needs === 'any') return !t || low;
		if (q.needs === 'fire' || q.needs === 'friend') return !!t && low && q.owner !== this.nth;
		if (q.needs === 'flame') return !!t && t.lit;
		return true;
	}
	/* The nearest flame he knows of: [name of its prompt, where]. */
	flame() {
		const out = [];
		for (const [id, c] of Object.entries(this.known.candles)) if (c.on) out.push([`Candle_${id}`, c.at, 4]);
		for (const f of Object.values(this.known.fires)) if (f.on) out.push([`Fire_${f.id}`, f.at, 5]);
		if (this.known.hearth) out.push(['Hearth', [28.4, -98.5], 5]);
		let best = null, far = Infinity;
		for (const [name, at, reach] of out) { const b = this.beside(at, reach); if (b && b.far < far) { far = b.far; best = { name, at, ...b }; } }
		return best;
	}

	think(dt) {
		const { G, k } = this, t = G.time, room = this.room();
		this.v = [0, 0];
		if (!this.alive) {
			if (t - this.fell > k.wakes && !this.asked) { this.asked = true; G.choose(this, G.people.some((p) => p !== this && p.alive) ? 'Wait' : 'Revive'); }
			else if (this.asked && t - this.fell > k.wakes + 4) { this.asked = false; this.fell = t - k.wakes; }
			return;
		}
		this.asked = false;
		if (this.caught) return;
		if (room && !this.visited.has(room)) { this.visited.add(room); this.log.rooms[room] = t; if (k.look && this.dark()) this.wait = { till: t + k.look, sweep: true }; }
		if (room === 'wash') this.known.hearth = true;
		// an E that is being held
		if (this.busy) {
			this.face(this.busy.at, dt);
			if (t < this.busy.till) return;
			const b = this.busy; this.busy = null;
			const had = this.torch && { ...this.torch };
			G.press(this, b.name);
			if (/^Fire_/.test(b.name) && had && had.lit && !(this.known.fires[b.name.slice(5)] || {}).on) this.log.fires.push({ t, id: b.name.slice(5), left: had.left });
			else if (/^(Candle|Fire|Hearth)/.test(b.name)) this.log.relit++;
			this.goal = null; this.plan = null; this.wait = { till: t + 0.3 };
			return;
		}
		// she stands there: how long they look at her
		if (this.sees && k.heed && t - (this.heeded || -99) > 14 && !this.rush && this.torch && this.torch.lit) { this.heeded = t; this.wait = { till: t + k.heed * (0.6 + 0.8 * this.rnd()), her: true }; }
		if (this.wait) {
			if (t < this.wait.till && !(this.torch && !this.torch.lit && this.dark())) {
				if (this.wait.her && G.nurse.here) this.face([G.nurse.x, G.nurse.z], dt, 3);
				else if (this.wait.sweep) this.yaw += Math.cos((this.wait.till - t) * 2.4) * 2.2 * dt;
				return;
			}
			this.wait = null;
		}
		// where to
		if (!this.goal || t > this.planned) { this.planned = t + 0.5; this.decide(t, room); }
		if (this.plan) { const there = this.walk(dt); if (there) { this.arrive(t, dt); } }
	}

	aim(kind, spot, extra) { const same = this.goal && this.goal.kind === kind && this.goal.cell === spot.cell; this.goal = { kind, ...spot, ...extra }; if (!same || !this.plan) this.plan = this.path(spot.cell); }

	decide(t, room) {
		const { G, k } = this, { cfg } = G, torch = this.torch;
		this.rush = false;
		if (G.doneAt !== undefined || G.count >= 4) { this.flood(() => true); const b = this.beside([153, -230], 2); if (G.done && b) return this.aim('out', b); if (b && !G.done) { this.goal = null; this.plan = null; return undefined; } }
		this.flood();
		// out in the yard: the torch, and in
		if (!torch) {
			if (room === 'yard') { const b = this.beside([cfg.Torch.Wall.At[0], cfg.Torch.Wall.At[2] + 1], 3.4); if (b) return this.aim('torch', b); }
			this.flood((c) => G.map.rooms[c] === 'yard' || G.map.rooms[c] === 'wash'); const b = this.beside([cfg.Torch.Wall.At[0], cfg.Torch.Wall.At[2] + 1], 3.4); if (b) return this.aim('torch', b);
		}
		if (room === 'yard') {
			this.flood((c) => G.map.rooms[c] === 'yard' || G.map.rooms[c] === 'wash');
			// (the leaves take a moment)
			const open = G.time - (this.tookAt || 0) > 2 || !this.tookAt; const b = this.beside(open ? [0, -93.5] : [0, -84.5], 1.5); if (b) return this.aim('in', b);
		}
		if (k.reads && !this.known.page && room === 'wash') { const b = this.beside([0, -98.4], 4); if (b) return this.aim('page', b); }
		// the corridor: before the gesture they stop where she stands, and come on
		const share = torch ? (torch.lit ? torch.left / torch.full : 0) : 1;
		if (torch && !torch.lit && this.dark()) {
			// no fire: to the nearest flame he knows, and quickly
			const f = this.flame();
			this.rush = true;
			if (f) return this.aim('flame', f, { name: f.name, look: f.at });
			// (he sees one far off, and does not know the way)
			const star = Object.values(this.known.candles).filter((c) => c.on).concat(Object.values(this.known.fires).filter((q) => q.on)).sort((a, b) => hyp(a.at[0] - this.at[0], a.at[1] - this.at[1]) - hyp(b.at[0] - this.at[0], b.at[1] - this.at[1]))[0];
			const e = this.edge(star && star.at);
			if (e) return this.aim('dark', e);
			this.goal = null; this.plan = null; return undefined;
		}
		if (torch && this.dark() && share < k.top) {
			const f = this.flame();
			if (f && (f.far < k.near || share < k.relight)) { return this.aim('flame', f, { name: f.name, look: f.at }); }
		}
		const cold = Object.values(this.known.fires).filter((f) => !f.on).map((f) => ({ f, b: this.beside(f.at, 4.6) })).filter((q) => q.b).sort((a, b) => a.b.far - b.b.far)[0];
		if (cold && torch && torch.lit) return this.aim('fire', cold.b, { name: `Fire_${cold.f.id}`, look: cold.f.at });
		const e = this.edge();
		if (e) return this.aim('look', e);
		this.goal = null; this.plan = null; this.log.lost = (this.log.lost || 0) + 1;
		return undefined;
	}
	arrive(t) {
		const g = this.goal; if (!g) return;
		this.plan = null;
		if (g.kind === 'torch') { if (this.press('TakeTorch')) this.tookAt = t; this.goal = null; }
		else if (g.kind === 'page') { this.known.page = true; this.wait = { till: t + 9 }; this.goal = null; }
		else if (g.kind === 'flame' || g.kind === 'fire') { if (!this.press(g.name)) { this.missed = (this.missed || 0) + 1; if (this.missed > 12) this.missed = 0; } this.goal = null; this.planned = t + 0.15; }
		else if (g.kind === 'out') { this.out = this.out || t; this.goal = null; }
		else this.goal = null;
	}
}

function readPrompts(G) { return Object.values(place_(G, 'prompts')).map((q) => ({ ...q, owner: q.owner === undefined ? undefined : G.people.findIndex((p) => p.player.$values.UserId === q.owner) })); }

/* What the checks ask of the server, made before it boots. */
const LUA = `
	local Server = game:GetService("ServerScriptService").Server
	local R = game:GetService("ReplicatedStorage")
	local Players = game:GetService("Players")
	local danger = ...
	-- nobody is a tester here
	local Test = require(Server.World.TestModeService)
	Test.has = function() return false end
	Test.isTester = function() return false end
	local Torch = require(Server.World.TorchService)
	local Trials = require(Server.World.TrialService)
	local Areas = require(Server.World.AreaService)
	local Net = require(R.Shared.Net)
	local H = require(R.Config.PestHouse)
	local done = false
	Areas.onCleared(function(area) if area == 1 then done = true end end)
	local api = {}
	local ids, last = setmetatable({}, { __mode = "k" }), 0
	local function idOf(thing)
		if not thing then return 0 end
		if not ids[thing] then last += 1 ids[thing] = last end
		return ids[thing]
	end
	local function list() local t = Players:GetPlayers() table.sort(t, function(a, b) return a.UserId < b.UserId end) return t end
	function api.trial() return Trials.devHandle(1, "house") end
	function api.look()
		local out = { people = {}, fires = {}, candles = {}, done = done, count = 0, risen = 0, nurse = { here = false, state = "none" } }
		for i, p in list() do
			local c = p.Character
			local root = c and c:FindFirstChild("HumanoidRootPart")
			local h = c and c:FindFirstChildOfClass("Humanoid")
			local left, full = Torch.left(p)
			out.people[i] = { char = idOf(c), alive = h ~= nil and h.Health > 0, x = root and root.Position.X, z = root and root.Position.Z,
				caught = c ~= nil and c:GetAttribute("Caught") ~= nil, has = Torch.has(p), lit = Torch.isLit(p), left = left, full = full }
		end
		local t = Trials.devHandle(1, "house")
		if t and t.dev.nurse() then
			local n = t.dev.nurse()
			local b = n.brain()
			out.nurse = { here = b.here, state = b.state, x = b.at.X, z = b.at.Z, fx = b.face.X, fz = b.face.Z, gesture = b.gesture, speed = b.speed }
			for i, f in t.dev.fires() do
				out.fires[i] = { id = f.id, x = f.at.X, z = f.at.Z, burning = f.burning, counted = f.counted }
				out.count += if f.counted then 1 else 0
			end
			for _, c in t.dev.candles() do if c.lit then table.insert(out.candles, c.id) end end
			out.risen = t.dev.risen()
		else
			for i, f in H.Fires do out.fires[i] = { id = f.id, x = f.at.X, z = f.at.Z, burning = false, counted = false } end
			for _, c in H.Candles do table.insert(out.candles, c.id) end
		end
		return out
	end
	function api.put(i, x, z, yaw, vx, vz)
		local p = list()[i]
		local c = p and p.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if not root or root.Anchored then return end
		local floor = if H.contains(Vector3.new(x, 5, z)) then H.Floor else H.Ground
		local at = CFrame.new(x, floor + 3, z) * CFrame.Angles(0, yaw, 0)
		root.CFrame = at
		root.AssemblyLinearVelocity = Vector3.new(vx, 0, vz)
		local head = c:FindFirstChild("Head")
		if head then head.CFrame = at * CFrame.new(0, 1.6, 0) end
	end
	-- (those of the trial, and the ones that hang on somebody's torch)
	local function prompts()
		local all = {}
		local t = Trials.devHandle(1, "house")
		local first = t and t.dev.candles()[1]
		local roots = {}
		if first then table.insert(roots, first.prompt.Parent.Parent) end
		for _, p in Players:GetPlayers() do
			local held = p.Character and p.Character:FindFirstChild("HeldTorch")
			if held then table.insert(roots, held) end
		end
		for _, root in roots do
			for _, d in root:GetDescendants() do
				if d:IsA("ProximityPrompt") then table.insert(all, d) end
			end
		end
		return all
	end
	function api.prompts()
		local out = {}
		for i, d in prompts() do
			local at = d.Parent
			if at:IsA("BasePart") and d.Enabled then
				table.insert(out, { name = if d.Name == "Prompt" then at.Name else d.Name, x = at.Position.X, y = at.Position.Y, z = at.Position.Z, on = d.Enabled, needs = d:GetAttribute("Needs"),
					owner = d:GetAttribute("Owner"), reach = d.MaxActivationDistance, by = d:GetAttribute("Reach"), hold = d.HoldDuration, action = d.ActionText, object = d.ObjectText })
			end
		end
		return out
	end
	function api.press(i, name)
		for _, d in prompts() do
			if d.Enabled and (if d.Name == "Prompt" then d.Parent.Name else d.Name) == name then
				return d.Triggered
			end
		end
		return nil
	end
	function api.choose()
		return Net.getEvent("RequestDeathChoice").OnServerEvent
	end
	return api
`;

module.exports = { Game, KINDS, X, DT };

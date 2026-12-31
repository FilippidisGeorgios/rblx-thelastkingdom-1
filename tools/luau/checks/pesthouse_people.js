'use strict';
/*
	checks/pesthouse_people.js - somebody plays the Pest House, without Studio. Not a check by itself: checks/pesthouse_play.js (the scenes,
	the times, the deaths) and what a screen makes of it (pesthouse_tape.js, for checks/pesthouse_screen.js and _film.js) ask for it.

		const { Game } = require('./pesthouse_people.js');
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
	The kinds. pace: studs a second; look: how long he stands and looks about when he comes into a room; stops: how often on the way he stands
	a moment, not knowing where to (share of the time); relight: below this share of his flame he goes to a candle, `near`: and to one that is
	so near anyway below `top`; reads: the page; lights: a dead candle so near is lit in passing; runs: how much of the time he runs (learns: until his flame has died so often; from then on he lights what he passes, too); heed: how long he stands when he sees her; wakes: how long
	he looks at the card when he has fallen; hall: what he does while the candles go out: he stands until she has stood so long before him,
	goes so far back, and then on so fast. lost: without a flame he remembers nothing: he goes to what he sees burning, or anywhere.
*/
const KINDS = {
	careful: { pace: 11.5, look: 3, stops: 0.18, relight: 0.42, near: 16, top: 0.66, reads: true, lights: 8, runs: 0, heed: 2.4, wakes: 3.5, hall: { stand: 2, back: 0, pace: 9 } },
	runner: { pace: 16, look: 0, stops: 0, relight: 0.2, near: 6, top: 0.4, reads: false, runs: 1, learns: 3, heed: 0, wakes: 1.5, hall: { stand: 0, back: 0, pace: 24 } },
	stander: { pace: 11, look: 6, stops: 0.3, relight: 0.3, near: 10, top: 0.5, reads: true, lights: 5, runs: 0, heed: 9, wakes: 5, hall: { stand: 12, back: 6, pace: 8 } },
	careless: { pace: 15, look: 0.8, stops: 0.05, relight: 0, near: 0, top: 0, reads: false, lights: 4.5, runs: 0.35, heed: 0.8, wakes: 2, hall: { stand: 0.6, back: 0, pace: 15 } },
	lost: { pace: 12, look: 2, stops: 0.35, relight: 0.3, near: 9, top: 0.5, reads: false, lights: 6, runs: 0.15, heed: 2, wakes: 4, lost: true, hall: { stand: 1.2, back: 3, pace: 10 } },
	friend: { pace: 14, look: 0.5, stops: 0, relight: 0.42, near: 14, top: 0.66, reads: false, runs: 0, heed: 0.5, wakes: 3, follows: true, hall: { stand: 0, back: 0, pace: 9 } },
};

/* A small random of our own, so that a seed plays the same game again. */
const chance = (seed) => { let a = seed >>> 0 || 1; return () => { a = (a + 0x6D2B79F5) >>> 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; };

/* A thing of Luau as one of ours; its places ({ X, Y, Z } when they come over) are lists of three. */
const plain = (v) => {
	if (v === null || typeof v !== 'object') return v;
	if (Array.isArray(v)) return v.map(plain);
	if (typeof v.X === 'number' && typeof v.Y === 'number' && typeof v.Z === 'number') return [v.X, v.Y, v.Z];
	const out = {}; for (const [k, w] of Object.entries(v)) out[k] = plain(w); return out;
};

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
		this.cfg = plain(place.toJS(place.luau('local c = {} for k, v in require(game.ReplicatedStorage.Config.PestHouse) do if type(v) ~= "function" then c[k] = v end end return c')[0]));
		this.map = new Map_(this);
		this.blown = this.cfg.Doors.find((d) => d.id === this.cfg.Gust.Door);
		this.map.shut(this.blown, this.cfg.Door.Wide);
		this.fn = {};
		for (const name of ['look', 'put', 'prompts', 'press', 'choose', 'trial', 'light', 'take', 'gesture', 'more']) this.fn[name] = place.get(this.api, name);
		this.people = people.map((kind, i) => new (kind === 'puppet' ? Puppet : Person)(this, kind, ['Edda', 'Bram', 'Wulf', 'Osric'][i], i));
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
		if (t.wind && this.windAt === undefined) { this.windAt = this.time; this.map.fly(); }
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
	press(person, name) { const owner = /^Fire@(\d)/.exec(name), [signal] = this.place.call(this.fn.press, owner ? this.people[owner[1]].player.$values.UserId : undefined, name); if (signal !== undefined) this.place.fire(signal, person.player); }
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
	/* The door the wind opens: a wall until then. */
	shut(d, wide) { this.door = []; for (let z = d.z - wide / 2 - 0.5; z <= d.z + wide / 2 + 0.5; z++) for (const x of [d.x - 1.5, d.x - 0.5, d.x + 0.5, d.x + 1.5]) { const c = this.cell(x, z); if (c >= 0) { this.door.push([c, this.free[c], this.open[c]]); if (Math.abs(x - d.x) < 1) this.open[c] = 0; this.free[c] = 0; } } }
	fly() { for (const [c, free, open] of this.door || []) { this.free[c] = free; this.open[c] = open; } this.door = null; }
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
		this.log = { deaths: [], fires: [], met: [], rooms: {}, relit: 0, candles: 0, friend: 0, out: 0, dark: 0, way: 0, lifted: 0, nearest: 999, stood: 0 };
		this.alive = true; this.torch = null; this.stamina = 6; this.visited = new Set();
		this.goal = null; this.plan = null; this.planned = -9; this.busy = null; this.wait = null; this.back = null; this.hall = {};
	}

	/* What the server says of him. */
	told(q) {
		const was = this.torch, t = this.G.time;
		if (q.char !== this.char) {
			// (a new body: wherever it was put)
			const first = this.char === undefined; this.char = q.char;
			if (!first && q.x !== undefined) { this.at = [q.x, q.z]; this.yaw = Math.PI; this.log.woke = t; const d = this.log.deaths.at(-1); if (d) { d.woke = t; d.at2 = this.at.slice(); if (hyp(this.at[0] - d.at[0], this.at[1] - d.at[1]) > 12) this.back = d.at; else this.back = null; } }
			this.v = [0, 0]; this.busy = null; this.goal = null; this.plan = null; this.wait = first ? null : { till: t + 1 };
		}
		const dead = !q.alive;
		if (dead && this.alive) { this.log.deaths.push({ t, at: this.at.slice(), room: this.room(), by: this.taken ? 'nurse' : 'other', left: was && was.lit ? was.left : 0, state: this.goal ? this.goal.kind : '' }); this.fell = t; this.taken = false; this.asked = false; }
		this.alive = !dead;
		if (q.caught && !this.caught) this.taken = true;
		this.caught = q.caught;
		this.torch = q.has ? { lit: q.lit, left: q.left, full: q.full } : null; if (q.has) this.log.full = q.full;
		if (was && this.torch && was.lit && !this.torch.lit && this.alive) {
			this.log.out++; this.outAt = t;
			// (the wind: it is dark all round, and it is said. What he still knows of is what he sees now)
			if (was.left > 1.5) { for (const c of Object.values(this.known.candles)) c.on = false; for (const f of Object.values(this.known.fires)) if (f.id === 'still') f.on = false; this.log.wind = +t.toFixed(1); this.goal = null; this.toward = null; this.wait = { till: t + 1.4, face: [this.G.blown.x, this.G.blown.z], stays: true }; }
		}
		if (this.alive && !this.caught && (!this.torch || !this.torch.lit) && this.dark() && !this.ringed()) { this.log.dark += DT; this.inDark = (this.inDark || 0) + DT; this.log.longest = Math.max(this.log.longest || 0, this.inDark); } else this.inDark = 0;
		const n = this.G.nurse; if (this.alive && n.here && this.dark()) this.log.nearest = Math.min(this.log.nearest, hyp(n.x - this.at[0], n.z - this.at[1]));
	}
	room() { const c = this.G.map.cell(...this.at); return c < 0 ? '' : this.G.map.rooms[c]; }
	dark() { const r = this.room(); return r !== '' && r !== 'wash' && r !== 'yard' && r !== 'gate'; }
	/* In the ring of a fire, or of a friend's torch: no hand of hers comes there. */
	ringed() { const { G } = this, { Fire, Torch } = G.cfg, near = (x, z, r) => hyp(x - this.at[0], z - this.at[1]) < r; return G.fires.some((f) => f.burning && near(f.x, f.z, Fire.Ring)) || G.people.some((p) => p !== this && p.alive && p.torch && p.torch.lit && near(...p.at, Torch.Ring)); }
	share() { const t = this.torch; return t ? (t.lit ? t.left / t.full : 0) : 1; }

	stand() { if (this.alive && !this.caught) this.G.place.call(this.G.fn.put, this.nth + 1, this.at[0], this.at[1], this.yaw, this.v[0], this.v[1]); }

	//---------------------------------------------------------------- his eyes
	/* Where it is light: [x, z, how far]. */
	lights() {
		const { G } = this, list = [];
		for (const p of G.people) if (p.alive && p.torch && p.torch.lit) list.push([...p.at, 10 + 8 * Math.min(1, p.torch.left / p.torch.full * 3)]);
		for (const f of G.fires) if (f.burning) list.push([f.x, f.z, 30]);
		for (let i = 0; i < 5; i++) if ([1, 2, 3].some((k) => G.lit.has(`c${String(3 * i + k).padStart(2, '0')}a`))) list.push([G.cfg.Pairs[3 * i + 1], -103, 15]);
		if (G.windAt !== undefined && G.lit.has('star')) { const [x, , z] = G.cfg.Candles.find((c) => c.id === 'star').at; list.push([x, z, 9]); }
		if (G.count >= 4) list.push([130, -170, 90]);
		return list;
	}
	views(x, z, far) { const dx = x - this.at[0], dz = z - this.at[1], d = hyp(dx, dz); return d < far && (d < 2 || Math.abs(wrap(Math.atan2(-dx, -dz) - this.yaw)) < HALF) && this.G.map.sees(this.at[0], this.at[1], x, z); }
	sense() {
		if (!this.alive) return;
		const { G } = this, { map } = G, t = G.time;
		if (t < (this.nextLook || 0)) return;
		this.nextLook = t + 0.2;
		const [ax, az] = this.at, lit = this.lights(), rays = 75, shone = (x, z) => lit.some((l) => (x - l[0]) ** 2 + (z - l[1]) ** 2 < l[2] ** 2);
		for (let k = 0; k < rays; k++) {
			const a = this.yaw + (k / (rays - 1) - 0.5) * 2 * HALF, dx = -Math.sin(a), dz = -Math.cos(a);
			for (let d = 0.5; d < 44; d += 0.7) {
				const x = ax + dx * d, z = az + dz * d, c = map.cell(x, z);
				if (c < 0) break;
				if (!this.seen[c]) { const r = map.rooms[c]; if (d < 4 || r === 'wash' || r === 'yard' || r === 'gate' || shone(x, z)) this.seen[c] = 1; }
				if (!map.open[c]) break;
			}
		}
		// a flame is seen from far, and so is that it is not there any more
		for (const c of G.cfg.Candles) {
			const on = G.lit.has(c.id), old = this.known.candles[c.id];
			if (this.views(c.at[0], c.at[2], on || (old && old.on) ? 130 : 16)) this.known.candles[c.id] = { at: [c.at[0], c.at[2]], on };
		}
		for (const f of G.fires) {
			const old = this.known.fires[f.id];
			if (this.views(f.x, f.z, f.burning || (old && old.on) ? 130 : 30) && (f.burning || shone(f.x, f.z) || (old && old.on))) this.known.fires[f.id] = { id: f.id, at: [f.x, f.z], on: f.burning };
		}
		const n = G.nurse, sees = n.here && this.views(n.x, n.z, n.state === 'Scene' ? 100 : 30);
		if (sees && !this.sees && t - (this.lostHer ?? -9) > 2) this.log.met.push({ t: +t.toFixed(1), off: +hyp(n.x - ax, n.z - az).toFixed(0), state: n.state });
		if (sees) this.lostHer = t;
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
	blank(c) { const { w } = this.G.map; return !this.seen[c + 1] || !this.seen[c - 1] || !this.seen[c + w] || !this.seen[c - w]; }
	/* The nearest edge of what he knows, rather ahead than behind him; `toward`: rather that way. */
	edge(toward) {
		const { map } = this.G, { w } = map; let best = null, least = Infinity;
		for (let c = w + 1; c < map.n - w - 1; c++) {
			const d = this.dist[c];
			if (!(d >= 1.5 && d < Infinity)) continue;
			const r = map.rooms[c]; if (r === 'yard' || r === 'gate' || !this.blank(c)) continue;
			const p = map.at(c), dx = p[0] - this.at[0], dz = p[1] - this.at[1], turn = Math.abs(wrap(Math.atan2(-dx, -dz) - (this.heading ?? this.yaw)));
			const score = toward ? d * 0.5 + hyp(p[0] - toward[0], p[1] - toward[1]) * 1.6 : d + turn * 7;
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

	//---------------------------------------------------------------- his body
	face(at, dt, quick = 7) { const want = Math.atan2(-(at[0] - this.at[0]), -(at[1] - this.at[1])), off = wrap(want - this.yaw); this.yaw += Math.max(-quick * dt, Math.min(quick * dt, off)); return Math.abs(off) < 0.25; }
	speed(dt) {
		const { k } = this, wantRun = this.rush || (k.runs === 1 && this.log.out + this.log.deaths.length < (k.learns || 1e9)) || (k.runs > 0 && (Math.floor(this.G.time / 5) * 0.618 % 1) < k.runs);
		if (wantRun && this.stamina > 0.2 && !this.spent) { this.stamina -= dt; if (this.stamina <= 0.2) this.spent = true; return 24; }
		this.stamina = Math.min(6, this.stamina + dt * 0.4); if (this.stamina > 3) this.spent = false;
		return this.rush ? 16 : this.slow || k.pace;
	}
	/* On along `plan`. True: he is there. */
	walk(dt, fast) {
		const p = this.plan; this.v = [0, 0];
		if (!p || !p.length) return true;
		let left = (fast || this.speed(dt)) * dt; const from = this.at.slice();
		while (left > 1e-6 && p.length) {
			const dx = p[0][0] - this.at[0], dz = p[0][1] - this.at[1], d = hyp(dx, dz);
			if (d <= left) { this.at = p.shift().slice(); left -= d; } else { this.at = [this.at[0] + dx / d * left, this.at[1] + dz / d * left]; left = 0; }
		}
		this.v = [(this.at[0] - from[0]) / dt, (this.at[1] - from[1]) / dt];
		this.log.way += hyp(this.at[0] - from[0], this.at[1] - from[1]);
		if (p.length) { this.face(p[0], dt); this.heading = Math.atan2(-this.v[0], -this.v[1]); }
		return !p.length;
	}

	//---------------------------------------------------------------- his hand
	/* Holds E at the prompt so named, when it is offered to him and near enough. */
	press(name) {
		const pr = this.G.prompts.find((q) => q.name === name && this.offered(q));
		if (!pr) return false;
		// (as Shared/PromptRule: seven tenths of its reach, no less than an arm and a step; from the knee to over the head)
		const reach = pr.by !== undefined ? pr.by : Math.max(Math.min(pr.reach, 4.2), pr.reach * 0.7), y = Math.max(5.3 - 2.6, Math.min(5.3 + 2.4, pr.y));
		if (Math.hypot(pr.x - this.at[0], pr.z - this.at[1], pr.y - y) > reach) return false;
		this.busy = { name, at: [pr.x, pr.z], till: this.G.time + 0.35 + pr.hold };
		return true;
	}
	/* Shared/World/TorchFlame.offers, as his screen asks it. */
	offered(q) {
		const t = this.torch, low = t && (!t.lit || t.left / t.full <= this.G.cfg.Torch.Low);
		if (q.needs === 'torch') return !t;
		if (q.needs === 'any') return !t || low;
		if (q.needs === 'friend') { const his = q.owner === this.nth ? null : this.G.people[q.owner].torch; return !!t && !!his && his.lit && (!t.lit || his.left - t.left >= this.G.cfg.Torch.Friend); }
		if (q.needs === 'fire') return !!t && low;
		if (q.needs === 'flame') return !!t && t.lit;
		return true;
	}
	/* The nearest flame he knows of. */
	flame() {
		const out = [];
		for (const [id, c] of Object.entries(this.known.candles)) if (c.on) out.push([`Candle_${id}`, c.at, 4]);
		for (const f of Object.values(this.known.fires)) if (f.on) out.push([`Fire_${f.id}`, f.at, 5]);
		if (this.known.hearth) out.push(['Hearth', [28.4, -98.5], 5]);
		for (const p of this.G.people) if (p !== this && p.alive && p.torch && p.torch.lit && p.torch.left > (this.torch && this.torch.lit ? this.torch.left + 5 : 6) && hyp(p.at[0] - this.at[0], p.at[1] - this.at[1]) < 60) out.push([`Fire@${p.nth}`, p.at, 4]);
		let best = null, far = Infinity;
		for (const [name, at, reach] of out) { const b = this.beside(at, reach); if (b && b.far < far) { far = b.far; best = { name, look: at, cell: b.cell, at: b.at, far: b.far }; } }
		return best;
	}

	//---------------------------------------------------------------- what he does
	think(dt) {
		const { G, k } = this, t = G.time, room = this.room();
		this.v = [0, 0];
		if (!this.alive) {
			if (!this.asked && t - this.fell > k.wakes) { this.asked = true; G.choose(this, G.people.some((p) => p !== this && p.alive) ? 'Wait' : 'Revive'); }
			else if (this.asked && t - this.fell > k.wakes + 20) { this.asked = false; this.fell = t - k.wakes; }
			return;
		}
		if (this.caught) return;
		if (room && !this.visited.has(room)) { this.visited.add(room); this.log.rooms[room] = +t.toFixed(1); if (k.look && this.dark() && room !== 'corridor') this.wait = { till: t + k.look, sweep: true }; }
		if (room === 'wash') this.known.hearth = true;
		if (this.busy) {
			this.face(this.busy.at, dt);
			if (t < this.busy.till) return;
			const b = this.busy, had = this.torch; this.busy = null; this.goal = null; this.plan = null; this.wait = { till: t + 0.3 };
			const cold = /^Fire_/.test(b.name) && !(G.fires.find((f) => f.id === b.name.slice(5)) || {}).burning;
			G.press(this, b.name);
			if (cold && had && had.lit) this.log.fires.push({ t: +t.toFixed(1), id: b.name.slice(5), left: +had.left.toFixed(1) });
			else if (/^Fire@/.test(b.name)) this.log.friend++;
			else if (/^Candle/.test(b.name) && had && had.lit && !G.lit.has(b.name.slice(7))) this.log.candles++;
			else if (/^(Candle|Fire|Hearth)/.test(b.name)) this.log.relit++;
			return;
		}
		if (this.inHall(dt, room)) return;
		// she stands there: how long he looks at her
		if (this.sees && k.heed && t - (this.heeded ?? -99) > 14 && !this.rush && this.torch && this.torch.lit && this.share() > 0.3) { this.heeded = t; this.wait = { till: t + k.heed * (0.6 + 0.8 * this.rnd()), her: true }; }
		if (this.wait) {
			if (t < this.wait.till && (this.wait.stays || !(this.torch && !this.torch.lit && this.dark() && t - this.outAt > 0.8))) {
				this.log.stood += dt;
				if (this.wait.her && G.nurse.here) this.face([G.nurse.x, G.nurse.z], dt, 3);
				else if (this.wait.face) this.face(this.wait.face, dt, 5);
				else if (this.wait.sweep) this.yaw += Math.cos((this.wait.till - t) * 2.4) * 2.2 * dt;
				return;
			}
			this.wait = null;
		}
		if (!this.goal || t > this.planned) { this.planned = t + 0.4; this.decide(t, room); }
		if (this.plan && this.goal && this.walk(dt)) this.arrive(t);
	}

	/* While the candles go out: he stands, he goes a step back, he goes on (the kind says which). True: that is all he does now. */
	inHall(dt, room) {
		const { G, k } = this, h = this.hall, n = G.nurse, m = k.hall, t = G.time;
		if (n.gesture) { if (h.began && !h.over) { h.over = t; this.log.gesture = +t.toFixed(1); } this.slow = h.over && t - h.over < 5 ? Math.min(m.pace, k.pace) : undefined; return false; }
		if (room !== 'corridor' || n.state !== 'Scene' || !this.torch || !this.torch.lit) return false;
		if (!h.began) { const out = Object.entries(this.known.candles).filter(([id, c]) => id[0] === 'c' && /\d/.test(id) && !c.on).length; if (out < 2) return false; h.began = t; h.stood = 0; h.gone = 0; }
		this.goal = null; this.plan = null;
		if (n.here && hyp(n.x - this.at[0], n.z - this.at[1]) < 26 && Math.abs(n.speed) < 2) h.stood += dt;
		if (m.stand && h.stood < m.stand && t - h.began < 30) { this.face([-141, -103], dt, 4); return true; }
		const go = (way, fast) => { this.at = [Math.max(-138, Math.min(-21, this.at[0] + way * fast * dt)), this.at[1] + Math.max(-2 * dt, Math.min(2 * dt, -103 - this.at[1]))]; this.v = [way * fast, 0]; this.log.way += fast * dt; };
		this.face([-141, -103], dt, 4);
		if (h.gone < m.back) { go(1, 8); h.gone += 8 * dt; if (h.gone >= m.back) h.stood = m.stand - 3; return true; }
		go(-1, m.pace);
		return true;
	}

	aim(kind, spot, extra) { const same = this.goal && this.goal.kind === kind && this.goal.cell === spot.cell; this.goal = { kind, ...spot, ...extra }; if (!same || !this.plan || !this.plan.length || this.G.time > (this.fresh || 0)) { this.plan = this.path(spot.cell); this.fresh = this.G.time + 1.5; } }
	nothing() { this.goal = null; this.plan = null; }

	decide(t, room) {
		const { G, k } = this, { cfg, map } = G, torch = this.torch;
		this.rush = false;
		// it is done: out by the last door
		if (G.count >= 4 && !this.back) {
			if (!G.done) { if (!this.wait) this.wait = { till: t + 0.6, sweep: true }; return this.nothing(); }
			this.flood(() => true); const b = this.beside([153, -230], 2); return b ? this.aim('out', b) : this.nothing();
		}
		this.flood();
		const yardly = (c) => map.rooms[c] === 'yard' || map.rooms[c] === 'wash';
		if (!torch) {
			const at = room === 'yard' ? [cfg.Torch.Wall.At[0], cfg.Torch.Wall.At[2] + 1] : [cfg.Hearth.Bundle[0], cfg.Hearth.Bundle[2]];
			let b = this.beside(at, room === 'yard' ? 3.4 : 4.2); if (!b) { this.flood(yardly); b = this.beside(at, 4.2); }
			return b ? this.aim('torch', b) : this.nothing();
		}
		if (room === 'yard') {
			// (the leaves take a moment)
			this.flood(yardly);
			const b = this.beside(t - (this.tookAt ?? -9) > 2 ? [0, -93.5] : [0, -84.5], 1.5); if (b) return this.aim('in', b);
		}
		const mate = G.people.find((p) => p !== this && !p.alive && !p.caught && this.share() > 0.35);
		if (mate) { const b = this.beside(mate.at, 5); if (b && b.far < 140) return this.aim('lift', b); }
		if (k.reads && !this.known.page && room === 'wash') { const b = this.beside([0, -98.4], 4); if (b) return this.aim('page', b); }
		const share = this.share();
		if (!torch.lit && this.dark()) {
			// no fire: to the nearest flame he knows, and quickly
			this.rush = true;
			// (one that he sees from where he stands, before one that he remembers; it may be that he does not know the floor on the way to it)
			const seen = Object.entries(this.known.candles).filter(([, c]) => c.on).map(([id, c]) => [`Candle_${id}`, c.at, 4]).concat(Object.values(this.known.fires).filter((f) => f.on).map((f) => [`Fire_${f.id}`, f.at, 5]))
				.map((q) => [...q, hyp(q[1][0] - this.at[0], q[1][1] - this.at[1])]).filter((q) => q[3] < 130 && map.sees(...this.at, ...q[1])).sort((a, b) => a[3] - b[3])[0];
			if (seen) this.toward = seen;
			// (who reads what is said, "One candle still burns.", goes where the door has flown open; who does not, goes back to what he knows)
			else if (k.reads && this.log.wind && t - this.log.wind < 8 && !this.toward && hyp(G.blown.x - this.at[0], G.blown.z - this.at[1]) > 5) this.toward = ['door', [G.blown.x + 5, G.blown.z], 3];
			const f = this.flame(), to = this.toward;
			if (to && (to[0] === 'door' ? hyp(to[1][0] - this.at[0], to[1][1] - this.at[1]) > 3 : G.lit.has(to[0].slice(7))) && (!f || f.name !== to[0])) {
				const b = this.beside(to[1], to[2]) || this.edge(to[1]);
				if (b) return this.aim('dark', b);
			}
			if (f && !k.lost) return this.aim('flame', f);
			if (k.lost) {
				// (somewhere: a few steps, a stop, a few steps)
				if (this.goal && this.goal.kind === 'dark' && this.plan && this.plan.length) return;
				for (let i = 0; i < 30; i++) { const a = this.rnd() * 2 * Math.PI, d = 6 + 16 * this.rnd(), c = map.cell(this.at[0] + Math.sin(a) * d, this.at[1] + Math.cos(a) * d); if (c >= 0 && isFinite(this.dist[c])) return this.aim('dark', { cell: c, at: map.at(c), far: this.dist[c] }); }
				return this.nothing();
			}
			// (he sees one far off, and does not know the way)
			const far = Object.values(this.known.candles).concat(Object.values(this.known.fires)).filter((c) => c.on).sort((a, b) => hyp(a.at[0] - this.at[0], a.at[1] - this.at[1]) - hyp(b.at[0] - this.at[0], b.at[1] - this.at[1]))[0];
			const e = this.edge(far && far.at);
			return e ? this.aim('dark', e) : this.nothing();
		}
		if (!torch.lit) { const f = this.flame(); if (f) return this.aim('flame', f); }
		if (share < k.top) {
			const f = this.flame();
			// (a flame before his eyes that is nearer than any he knows a way to: on, not back)
			const on = share < k.relight && Object.entries(this.known.candles).filter(([, c]) => c.on).map(([id, c]) => [id, c.at, hyp(c.at[0] - this.at[0], c.at[1] - this.at[1])]).filter((q) => q[2] < 130 && q[2] * 1.2 < (f ? f.far : 1e9) && map.sees(...this.at, ...q[1])).sort((a, b) => a[2] - b[2])[0];
			if (on) { const b = this.beside(on[1], 4) || this.edge(on[1]); if (b) return this.aim(hyp(b.at[0] - on[1][0], b.at[1] - on[1][1]) < 4.2 ? 'flame' : 'toward', b, { name: `Candle_${on[0]}`, look: on[1] }); }
			if (f && (f.far < k.near || share < k.relight)) return this.aim('flame', f);
		}
		// a dead candle beside his way: he lights it
		const lights = k.lights || (k.learns && this.log.out + this.log.deaths.length >= k.learns ? 6 : 0);
		if (lights && share > 0.25) for (const [id, c] of Object.entries(this.known.candles)) if (!c.on && hyp(c.at[0] - this.at[0], c.at[1] - this.at[1]) < lights) { const b = this.beside(c.at, 4); if (b && b.far < lights + 3) return this.aim('candle', b, { name: `Candle_${id}`, look: c.at }); }
		const cold = Object.values(this.known.fires).filter((f) => !f.on && !(G.count >= 3 && f.id === 'still')).map((f) => ({ f, b: this.beside(f.at, 4.6) })).filter((q) => q.b).sort((a, b) => a.b.far - b.b.far)[0];
		if (cold) return this.aim('fire', cold.b, { name: `Fire_${cold.f.id}`, look: cold.f.at });
		if (k.follows) {
			const lead = G.people[0]; if (!lead.alive) return this.nothing();
			this.flood(() => true); if (hyp(lead.at[0] - this.at[0], lead.at[1] - this.at[1]) < 8) return this.nothing();
			const b = this.beside(lead.at, 6); return b ? this.aim('after', b) : this.nothing();
		}
		if (this.back) { if (hyp(this.back[0] - this.at[0], this.back[1] - this.at[1]) < 14) this.back = null; else { const b = this.beside(this.back, 10); if (b) return this.aim('back', b); this.back = null; } }
		// on: the edge he has set out for, until he has seen what is behind it
		const old = this.goal;
		if (old && old.kind === 'look' && isFinite(this.dist[old.cell]) && this.dist[old.cell] > 1.5 && this.blank(old.cell)) return this.aim('look', { cell: old.cell, at: old.at, far: this.dist[old.cell] });
		const e = this.edge();
		if (!e) { this.log.lost = (this.log.lost || 0) + 1; return this.nothing(); }
		if (k.stops && this.dark() && this.rnd() < k.stops * 0.6) { this.wait = { till: t + 0.6 + 1.2 * this.rnd(), sweep: true }; }
		return this.aim('look', e);
	}
	arrive(t) {
		const g = this.goal; this.plan = null;
		if (g.kind === 'torch') { if (this.press(this.room() === 'yard' ? 'TakeTorch' : 'Bundle')) this.tookAt = t; this.goal = null; }
		else if (g.kind === 'page') { this.known.page = true; this.wait = { till: t + 9 }; this.goal = null; }
		else if (g.kind === 'flame' || g.kind === 'fire' || g.kind === 'candle') {
			this.goal = null;
			if (!this.press(g.name)) {
				this.wait = { till: t + 0.25 };
				// (he stands before it now: he sees whether it burns)
				const c = this.known.candles[g.name.slice(7)], f = this.known.fires[g.name.slice(5)];
				if (c) c.on = this.G.lit.has(g.name.slice(7)); if (f) f.on = this.G.fires.find((q) => q.id === f.id).burning; this.log.missed = (this.log.missed || 0) + 1; if (this.log.missed > 400) throw new Error(`${this.name} stands at ${g.name} and it is not offered to him`); }
		} else if (g.kind === 'lift') { this.wait = { till: t + 0.5 }; this.goal = null; const m = this.G.people.find((p) => p !== this && !p.alive); if (m && this.lifts !== m.fell) { this.lifts = m.fell; this.log.lifted++; } }
		else if (g.kind === 'out') { this.out = this.out || t; this.goal = null; }
		else this.goal = null;
	}
}

/* Somebody who does what a scene tells him, and nothing else: `does(function* (me) { yield* me.walk([x, z], 13); ... })`. */
class Puppet extends Person {
	constructor(G, kind, name, nth) { super(G, 'careful', name, nth); }
	does(script) { this.steps = script(this); this.idle = false; return this; }
	think() { this.v = [0, 0]; if (this.steps && this.steps.next().done) { this.steps = null; this.idle = true; } }
	*stay(seconds) { const till = this.G.time + seconds; while (this.G.time < till) yield; }
	*until(what, most = 60) { const till = this.G.time + most; while (!what()) { if (this.G.time > till) return false; yield; } return true; }
	/* By the shortest way to within `near` of a place; at a steady pace. */
	*walk(to, speed, near = 1.2) {
		this.flood(() => true); const b = this.beside(to, near); if (!b) throw new Error(`${this.name}: no way from ${this.at.map((v) => v.toFixed(0))} to ${to}`);
		this.plan = this.path(b.cell); while (this.plan && this.plan.length) { this.walkOn(speed); yield; }
	}
	walkOn(speed) { super.walk(DT, speed); }
	/* Straight on, whatever is there. */
	*step(dx, dz, speed) { let left = hyp(dx, dz); const n = left; while (left > 1e-6) { const d = Math.min(left, speed * DT); this.at = [this.at[0] + dx / n * d, this.at[1] + dz / n * d]; this.v = [dx / n * speed, dz / n * speed]; left -= d; yield; } }
	*turn(at, seconds = 0.4) { const till = this.G.time + seconds; while (this.G.time < till) { this.face(at, DT, 6); yield; } }
	/* Holds E at a prompt until it is done. False: it is not offered to him, or he is too far off. */
	*use(name) {
		this.G.prompts = readPrompts(this.G);
		if (!this.press(name)) return false;
		while (this.G.time < this.busy.till) { this.face(this.busy.at, DT); yield; }
		this.busy = null; this.G.press(this, name); yield; return true;
	}
}

function readPrompts(G) {
	return Object.values(place_(G, 'prompts')).map((q) => {
		if (q.owner === undefined) return q;
		// (on somebody's torch: called after him, and where he is: nothing here carries a stick along with a hand)
		const owner = G.people.findIndex((p) => p.player.$values.UserId === q.owner), p = G.people[owner];
		return { ...q, owner, name: `Fire@${owner}`, x: p.at[0], y: 6, z: p.at[1] };
	});
}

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
	-- a harder run: what the run says of itself when it begins (World/RunDifficultyService) is this
	if danger > 0 then
		local Scaling = require(R.Shared.Scaling)
		local set = Scaling.setRunDanger
		Scaling.setRunDanger = function() set(danger) end
	end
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
	-- (for a scene that begins late in the house)
	function api.light(id, i) local t = Trials.devHandle(1, "house") t.dev.light(id, i and list()[i] or nil) end
	function api.take(i) local t = Trials.devHandle(1, "house") t.dev.take(list()[i]) end
	function api.gesture(soon) local t = Trials.devHandle(1, "house") local b = t.dev.nurse().brain() b.gesture = true if soon then b.state, b.here, b.till = "Gone", false, os.clock() + soon else b.state = "Far" b.till = os.clock() + 1e6 end for _, c in t.dev.candles() do c.prompt.Enabled = true end end
	function api.more()
		local house = workspace:FindFirstChild("PestHouse", true)
		local out = { doors = {}, lamps = 0, up = {}, drawn = 0, takes = nil }
		for _, id in { "front", "cold", "last" } do out.doors[id] = house.Doors[id].LeafW:GetAttribute("Turned") == true end
		for i = 1, 4 do if house.Lamps["Lamp" .. i]:GetAttribute("Lit") then out.lamps += 1 end end
		for _, h in house.Hiding:GetChildren() do if h:GetAttribute("Drawn") then out.drawn += 1 end end
		for _, m in workspace:GetDescendants() do
			if m:IsA("Model") and m:GetAttribute("EnemyId") == H.Sleepers.Id and m:FindFirstChild("HumanoidRootPart") then
				table.insert(out.up, { x = m:GetPivot().Position.X, z = m:GetPivot().Position.Z, guard = m:GetAttribute("Guard") == "face" })
			end
		end
		return out
	end
	function api.look()
		local out = { people = {}, fires = {}, candles = {}, done = done, count = 0, risen = 0, wind = false, nurse = { here = false, state = "none" } }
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
			out.nurse = { here = b.here, state = b.state, x = b.at.X, z = b.at.Z, fx = b.face.X, fz = b.face.Z, gesture = b.gesture, speed = b.speed, pace = b.pace }
			for i, f in t.dev.fires() do
				out.fires[i] = { id = f.id, x = f.at.X, z = f.at.Z, burning = f.burning, counted = f.counted }
				out.count += if f.counted then 1 else 0
			end
			for _, c in t.dev.candles() do if c.lit then table.insert(out.candles, c.id) end end
			out.risen = t.dev.risen()
			local house = workspace:FindFirstChild("PestHouse", true)
			out.wind = house ~= nil and house:GetAttribute("Wind") ~= nil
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
		-- (the arrival film has no marks here, so nobody ever comes down from its hill: he has)
		if c:GetAttribute("ScenePose") then c:SetAttribute("ScenePose", nil) end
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
	function api.press(owner, name)
		for _, d in prompts() do
			if d.Enabled and (if owner then d:GetAttribute("Owner") == owner else (if d.Name == "Prompt" then d.Parent.Name else d.Name) == name) then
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

module.exports = { Game, KINDS, X, DT, place_ };

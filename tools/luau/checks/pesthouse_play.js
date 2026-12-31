'use strict';
/*
	checks/pesthouse_play.js - the Pest House played on the whole real server, without Studio: its scenes one by one, and the way from door
	to door by players who know nothing of it.

		node tools/luau/checks/pesthouse_play.js                         the scenes (a minute and a half)
		node tools/luau/checks/pesthouse_play.js gust two                only these
		node tools/luau/checks/pesthouse_play.js whole careful           from door to door, three seeds: the time, the deaths, what was left of the flame
		node tools/luau/checks/pesthouse_play.js whole runner stander careless lost careful,friend 2
		node tools/luau/checks/pesthouse_play.js whole careful 3 danger=100      the same in the hardest run there is (Hard with new players: 26)
		node tools/luau/checks/pesthouse_play.js whole lost seed=5               one of them alone, with this seed

	What a player is here and what he is not: checks/pesthouse_people.js. Exit code: how many things are not as they should be.
*/
const { Game, KINDS, place_ } = require('./pesthouse_people.js');
const { unjoined } = require('./pesthouse_stage.js');

let bad = 0;
const say = (ok, text) => { if (!ok) bad++; console.log(`  ${ok ? 'ok ' : 'BAD'}  ${text}`); };
const f1 = (v) => v.toFixed(1), off = (G, p) => Math.hypot(G.nurse.x - p.at[0], G.nurse.z - p.at[1]);
const danger = Number((process.argv.find((a) => /^danger=\d+$/.test(a)) || '').split('=')[1] || 0), only = Number((process.argv.find((a) => /^seed=\d+$/.test(a)) || '').split('=')[1] || 0);
const start = (people, seed = 1) => new Game({ seed, people, danger, bad: (t) => say(false, String(t).slice(0, 900)) });
const run = (G, seconds, each) => { const end = G.time + seconds; while (G.time < end) { G.tick(); if (each && each(G) === false) return true; } return false; };
const more = (G) => place_(G, 'more');
/* Lets everybody finish what he was told. */
const act = (G, most = 60, each) => { const done = run(G, most, () => { if (each) each(G); return !G.people.every((p) => p.idle) ; }); if (!done) say(false, `it is not over after ${most} seconds`); return done; };

/* In the yard, with a burning torch, and the door open: how every scene begins. */
function* begins(me) { yield* me.until(() => me.G.nurse.state !== 'none', 20); yield* me.walk([5.2, -83.4], 14, 2.5); yield* me.use('TakeTorch'); yield* me.stay(1.2); }
/* A scene that begins later: she has stepped back already, and is somewhere else; `soon`: in so many seconds she is about. */
const later = (G, soon) => { G.place.call(G.fn.gesture, soon); };

/* Somebody falls, whoever did it. */
const kill = (G, p) => { G.place.luau(`
	local C = require(game:GetService("ServerScriptService").Server.World.CombatService)
	local e = C.getEntityByInstance((...).Character)
	C.applyDamage({ sourceId = "nobody", targetId = e.id, amount = e.health.current, damageType = "Physical", flags = { slay = true, ignoreInvulnerability = true } })`, p.player); };

const scenes = {
	/* THE CORRIDOR: the candles go out one after another; she stands; a step forward, and she takes one back. */
	corridor() {
		const G = start(['puppet']), [me] = G.people, out = []; let lit = new Set(G.lit), before, after, came, least = 99, moved, note = false;
		me.does(function* () {
			yield* begins(me); say(me.torch.lit && me.torch.left === me.torch.full, `the torch burns, ${me.torch.full} s of it`);
			yield* me.walk([-26, -103], 13); const t0 = G.time;
			yield* me.until(() => G.nurse.here && off(G, me) < 21 && G.nurse.speed < 0.5, 30);
			came = G.time - t0; yield* me.stay(1.5);
			say(came > 6 && came < 20, `${f1(came)} s after he has come in she stands before him, ${f1(off(G, me))} off`);
			say(Math.abs(off(G, me) - G.cfg.Corridor.Stop) < 2.5 && G.nurse.speed < 0.3, 'and stands quite still');
			say(!G.nurse.gesture && me.torch.left === me.torch.full, 'she has done nothing yet, and the torch has not burnt down');
			before = [me.at[0], G.nurse.x]; yield* me.step(-4, 0, 7); yield* me.stay(0.6); after = [me.at[0], G.nurse.x];
			say(after[1] < before[1] - 3, `he takes ${f1(before[0] - after[0])} studs forward, she takes ${f1(before[1] - after[1])} back`);
			const t1 = G.time; yield* me.walk([-134, -103], 11); moved = G.time - t1; yield* me.walk([-137, -116], 11);
			say(!G.nurse.here || off(G, me) > 12, 'round the corner she is gone'); say(me.torch.left > 8, `in the ward he has ${f1(me.torch.left)} s of flame left`);
		});
		act(G, 70, () => {
			for (const id of lit) if (!G.lit.has(id) && /^c\d/.test(id)) out.push([G.time, Number(id.slice(1, 3)), id]); lit = new Set(G.lit);
			if (G.nurse.here && G.nurse.state === 'Scene') least = Math.min(least, off(G, me));
			for (const s of G.news()) if (JSON.stringify(s.args ?? s).includes('She fears fire')) note = true;
		});
		const pairs = [...new Map(out.map((o) => [o[1], o[0]])).entries()], gaps = pairs.slice(1).map((p, i) => p[1] - pairs[i][1]);
		say(pairs.length > 8 && pairs.every((p, i) => !i || p[0] < pairs[i - 1][0]), `${pairs.length} pairs of candles go out, the farthest first, each nearer than the last`);
		const quick = gaps.slice(1, -1).filter((g) => g < 2); say(Math.min(...gaps) > 0.3 && Math.max(...quick) < 0.7, `one every ${f1(quick.reduce((a, b) => a + b, 0) / quick.length)} s (the first ${f1(gaps[0])} s alone)`);
		say(least > 11, `she is never nearer than ${f1(least)}`); say(G.nurse.gesture && note, 'and it is said: "She fears fire."');
	},

	/* THE FOUR FIRES: each is lit with a torch and only with one, lights its lamp, and gives a whole new flame. */
	fires() {
		const G = start(['puppet']), [me] = G.people; const cfg = G.cfg;
		me.does(function* () {
			yield* begins(me); later(G);
			{ const X = require('../roblox.js'), it = G.place.get(me.player, 'Character', 'HeldTorch'), hand = G.place.get(me.player, 'Character', 'LeftHand'), off = unjoined(G.place, it, hand); say(!off.length, `the torch: ${X.partsOf(it).length} parts, each hangs on his hand${off.length ? `; ${off.slice(0, 6).join('; ')}` : ''}`); }
			yield* me.walk([-26, -103], 14);
			for (const f of cfg.Fires.slice(0, 2)) {
				yield* me.walk([f.at[0], f.at[2]], 16, 4.6); const left = me.torch.left, t = G.time;
				say(yield* me.use(`Fire_${f.id}`), `${f.id}: E is offered`); yield* me.stay(0.3);
				const m = more(G); say(G.fires.find((q) => q.id === f.id).burning && m.lamps === G.count, `${f.id} burns after ${f1(G.time - t)} s; ${m.lamps} of 4 lamps; he had ${f1(left)} s left and has ${f1(me.torch.left)}`);
				if (f.id === 'ward') { yield* me.stay(6); say(more(G).drawn >= 3, `${more(G).drawn} of them have drawn their blankets over their heads`); }
			}
			// one whose torch is out stands before the third
			yield* me.walk([49, -190], 16, 3); yield* me.until(() => !me.torch.lit, 40); const third = cfg.Fires[2];
			yield* me.walk([third.at[0], third.at[2]], 24, 4.6); yield* me.use(`Fire_${third.id}`); yield* me.stay(0.3);
			say(!G.fires[2].burning && G.count === 2, 'without a flame the third does not catch');
		});
		act(G, 160);
	},

	/* THE GUST, AND THE WAY THROUGH THE DARK, walking, running, and with a stop on it. */
	gust() {
		for (const [name, speed, stop] of [['walking', 16, 0], ['running', 24, 0], ['slowly', 11, 0], ['with a stop of two seconds', 16, 2]]) {
			const G = start(['puppet']), [me] = G.people; const cfg = G.cfg, star = cfg.Candles.find((c) => c.id === 'star'); let least = 99, way, t0, atStar;
			me.does(function* () {
				yield* begins(me); later(G); G.place.call(G.fn.light, 'ward'); G.place.call(G.fn.light, 'linen');
				me.at = [47, -117.5]; yield* me.stay(0.3); if (!speed_first(G)) say(!more(G).doors.cold, 'the door of the cold room is shut'); yield* me.use('Fire_still');
				yield* me.until(() => G.windAt !== undefined, 5); t0 = G.time; yield* me.stay(0.2);
				const left = [...G.lit].filter((id) => { const [x, , z] = cfg.Candles.find((c) => c.id === id).at; return x > -73 && z < -110; });
				say(!me.torch.lit && !G.fires[2].burning && G.count === 3 && left.length === 1 && left[0] === 'star' && more(G).doors.cold, `the wind: his torch and the fire are out, the door stands open, and of all candles ${left} burns`);
				say(G.nurse.here && off(G, me) > 24, `she stands ${f1(off(G, me))} from him`);
				yield* me.stay(0.9); me.flood(() => true); const from = me.log.way;
				if (stop) { yield* me.walk([95, -157], speed, 4); yield* me.stay(stop); }
				yield* me.walk([star.at[0], star.at[2]], speed, 3); atStar = G.time; way = me.log.way - from;
				say(me.alive, `${name}: ${way.toFixed(0)} studs in ${f1(atStar - t0)} s, she is never nearer than ${f1(least)}`);
				const was = off(G, me); yield* me.use('Candle_star'); say(me.alive && me.torch.lit, `the torch burns again; she was ${f1(was)} behind him`);
				yield* me.stay(1.4); say(off(G, me) > cfg.Torch.Ring && G.nurse.here, `the light has thrown her back: ${f1(off(G, me))}`);
			});
			act(G, 90, () => { if (G.windAt !== undefined && atStar === undefined && me.alive && G.nurse.here) least = Math.min(least, off(G, me)); });
		}
		function speed_first(G) { const was = scenes.gust.said; scenes.gust.said = true; return was; }
		// and one who only stands there
		const G = start(['puppet']), [me] = G.people; let t0, t1;
		me.does(function* () { yield* begins(me); later(G); G.place.call(G.fn.light, 'ward'); G.place.call(G.fn.light, 'linen'); me.at = [47, -117.5]; yield* me.stay(0.3); yield* me.use('Fire_still'); yield* me.until(() => G.windAt !== undefined, 5); t0 = G.time; yield* me.until(() => !me.alive, 30); t1 = G.time;
			say(!me.alive && t1 - t0 > 5 && t1 - t0 < 16, `who only stands there is taken after ${f1(t1 - t0)} s`); say(!G.fires[2].burning, 'and the third fire is out still');
			yield* me.stay(1); G.choose(me, 'Revive'); yield* me.until(() => me.alive && me.torch, 8); const third = G.cfg.Fires[2];
			say(me.alive && me.torch.lit && G.fires[2].burning && Math.hypot(me.at[0] - third.at[0], me.at[1] - third.at[2]) < G.cfg.Fire.Ring, `its ember has caught again, and he wakes beside it (${me.at.map((v) => v.toFixed(0))}) with a torch that burns`);
			yield* me.stay(1); const from = me.log.way; yield* me.walk([G.cfg.Candles.find((c) => c.id === 'star').at[0], G.cfg.Candles.find((c) => c.id === 'star').at[2]], 11.5, 3); say(me.alive && me.torch.lit, `from there he walks to the one candle: ${(me.log.way - from).toFixed(0)} studs, with ${f1(me.torch.left)} s of flame left`);
			say(G.count === 3, 'and three fires count, as before');
		});
		act(G, 120);
	},

	/* ONE WHO RUNS: his flame dies three times as fast; he stands in the dark; she comes; he wakes in the yard with a new torch. */
	runner() {
		const G = start(['puppet']), [me] = G.people; let t0, t1, dead;
		me.does(function* () {
			yield* begins(me); later(G); yield* me.walk([-26, -103], 14); t0 = G.time; const from = me.log.way;
			while (me.torch.lit) { yield* me.walk([-132, -103], 24); yield* me.walk([-30, -103], 24); if (G.time - t0 > 30) break; }
			t1 = G.time; say(t1 - t0 > 7 && t1 - t0 < 14, `at a run the flame is out after ${f1(t1 - t0)} s and ${(me.log.way - from).toFixed(0)} studs`);
			yield* me.until(() => !me.alive, 40); dead = G.time; say(!me.alive && dead - t1 > 4.5 && dead - t1 < 12, `he stands in the dark and has ${f1(dead - t1)} s`);
			yield* me.stay(1); G.choose(me, 'Revive'); const t = G.time; const up = yield* me.until(() => me.alive && me.torch, 20);
			const W = G.cfg.Wake.At, by = () => Math.hypot(me.at[0] - W[0], me.at[1] - W[2]);
			say(up && me.torch.lit && by() < 3, `he wakes ${f1(G.time - t)} s after he has said so, before the door (${me.at.map((v) => v.toFixed(0))}), with a torch that ${me.torch && me.torch.lit ? 'burns' : 'is out'}`);
			yield* me.stay(2.5); say(me.torch && me.torch.lit && by() < 3, 'and it is still in his hand two breaths later');
			say(G.nurse.gesture, 'and what has happened has happened: the corridor is over');
		});
		act(G, 120);
	},

	/* ONE WHO STANDS IN THE DARK BESIDE A BED: the sleeper gets up; in a light it stands still, its arms before its face. */
	bed() {
		const G = start(['puppet']), [me] = G.people; const cfg = G.cfg, s = cfg.Sleepers.List[0]; let up;
		me.does(function* () {
			yield* begins(me); later(G); me.at = [s.at[0] + (s.at[0] < -115 ? 7 : -7), s.at[2] + 4]; yield* me.stay(3);
			say(more(G).up.length === 0, `beside the bed of ${s.id}, with a flame: it lies still`);
			yield* me.until(() => !me.torch.lit, 40); const t = G.time; yield* me.until(() => more(G).up.length > 0, 10); up = G.time - t;
			say(up > 1.5 && up < 3.2, `without one it gets up after ${f1(up)} s`);
			const at = more(G).up[0]; say(at && Math.hypot(at.x - s.up[0], at.z - s.up[2]) < 1, 'and stands beside its bed');
			G.place.call(G.fn.take, 1); G.place.luau('local p = game:GetService("Players"):GetPlayers()[1] require(game:GetService("ServerScriptService").Server.World.TorchService).light(p)');
			me.at = [at.x + 3, at.z]; yield* me.stay(0.6); say(more(G).up[0].guard, 'in the light it stops and holds its arms before its face');
			me.at = [at.x + 14, at.z]; yield* me.stay(0.6); say(!more(G).up[0].guard, 'out of it, it goes on');
		});
		act(G, 90);
		// the eighth of them is there for a party of four and not for one alone (who comes when area 1 has long begun counts, too)
		for (const kinds of [['puppet'], ['puppet', 'puppet', 'puppet', 'puppet']]) {
			const G = start(kinds), [me] = G.people, s = G.cfg.Sleepers.List[7];
			me.does(function* () { yield* begins(me); later(G); me.at = [s.up[0], s.up[2] - 3]; G.place.luau('require(game:GetService("ServerScriptService").Server.World.TorchService).snuff((...))', me.player); yield* me.stay(4); say((more(G).up.length > 0) === (kinds.length > 1), `the sleeper ${s.id} ${more(G).up.length ? 'gets up' : 'is not there'} for ${kinds.length}`); });
			for (const p of G.people.slice(1)) p.does(function* () { yield* p.stay(1); });
			act(G, 40);
		}
	},

	/* THE LAST FIRE AND THE LAST DOOR. */
	last() {
		const G = start(['puppet']), [me] = G.people; const cfg = G.cfg;
		me.does(function* () {
			yield* begins(me); later(G); for (const id of ['ward', 'linen', 'still']) G.place.call(G.fn.light, id); yield* me.until(() => G.windAt !== undefined, 5);
			me.at = [147, -201]; yield* me.stay(0.2); yield* me.use('Candle_star'); const f = cfg.Fires[3]; yield* me.walk([f.at[0], f.at[2]], 12, 4.6); yield* me.use('Fire_last'); const t = G.time; yield* me.stay(0.3);
			say(!G.nurse.here && more(G).lamps === 4 && !more(G).doors.last, 'the last fire burns: she is gone, four lamps burn, the door is still shut');
			yield* me.until(() => more(G).doors.last, 8); say(Math.abs(G.time - t - cfg.Last.Door) < 0.7, `it opens ${f1(G.time - t)} s after the fire has caught`);
			say(G.done, 'and the area is done'); yield* me.stay(2.5); yield* me.walk([153, -230], 14); yield* me.stay(8);
			say(G.nurse.state === 'Gone' && !G.nurse.here, 'she does not come any more');
			say(me.torch && me.torch.lit && G.lit.size === cfg.Candles.length, `${G.lit.size} candles burn again, all of the house; his torch burns and does not go down (${f1(me.torch.left)})`);
			// who dies here now wakes at the next camp, and nobody puts a torch into his hand there
			G.place.luau('require(game:GetService("ServerScriptService").Server.World.DeathService).setRespawnPoint(CFrame.new(153, 5, -300))'); kill(G, me); yield* me.until(() => !me.alive, 3); yield* me.stay(0.4);
			G.choose(me, 'Revive'); yield* me.until(() => me.alive, 8); let had = false; for (let k = 0; k < 20; k++) { yield* me.stay(0.1); had ||= Boolean(me.torch); }
			say(me.alive && !had && me.at[1] < -290, `one who dies after the end wakes at the next camp (${me.at.map((v) => v.toFixed(0))}) and has no torch there`);
		});
		act(G, 60);
	},

	/* TWO: one gives the other of his flame, as much as he has himself; one lies there, and is lifted; the game goes on. */
	two() {
		const G = start(['puppet', 'puppet']), [a, b] = G.people; let given;
		a.does(function* () {
			yield* begins(a); yield* a.until(() => b.torch && b.torch.lit, 20); later(G); yield* a.walk([-26, -103], 14); yield* a.walk([-60, -103], 24); yield* a.walk([-26, -103], 24); yield* a.walk([-70, -103], 24);
			yield* a.until(() => !a.torch.lit, 30); say(b.torch.lit, `his flame is out, his friend has ${f1(b.torch.left)} s`);
			yield* a.walk(b.at, 16, 4); given = b.torch.left; const did = yield* a.use('Fire@1'); say(did && a.torch.lit && Math.abs(a.torch.left - b.torch.left) < 1.6, `he takes fire from him: ${f1(a.torch.left)} s, as much as the friend has (${f1(b.torch.left)})`);
			yield* a.stay(0.3); say(!a.offered({ needs: 'friend', owner: 1 }), 'and is not offered it again');
			// he walks off into the dark, and does not come back
			yield* a.walk([-137, -118], 14); yield* a.until(() => !a.torch.lit, 30); yield* a.until(() => !a.alive, 40); const dead = G.time;
			say(!a.alive && b.alive, 'he is taken, the friend is not'); yield* a.stay(1); G.choose(a, 'Wait');
			yield* a.until(() => a.alive, 60); say(a.alive && a.room() !== 'yard', `the friend lifts him where he lies, ${f1(G.time - dead)} s later (${a.room()})`);
			yield* a.stay(1); say(a.torch && !a.torch.lit, 'with a torch that is out'); yield* a.use('Fire@1'); say(a.torch.lit, 'and gives him of his fire');
		});
		b.does(function* () {
			yield* b.until(() => a.torch, 20); yield* b.walk([5.2, -83.4], 14, 2.5); yield* b.use('TakeTorch'); yield* b.stay(1); yield* b.walk([-24, -103], 12);
			yield* b.until(() => a.torch && a.torch.lit && G.nurse.gesture && a.at[0] < -100, 90); yield* b.until(() => !a.alive, 90);
			// (a new flame from the nearest candle, and to him)
			const c = G.cfg.Candles.find((q) => q.id === 'c01a').at; yield* b.walk([c[0], c[2]], 14, 3.5); yield* b.use('Candle_c01a'); yield* b.stay(1.6); yield* b.walk(a.at, 16, 3.4); yield* b.until(() => a.alive && a.torch && a.torch.lit, 40);
		});
		act(G, 240);
	},

	/* EVERY "E" OF THE HOUSE: somebody can stand where it is offered, looking at it (Shared/PromptRule, PromptSight), and nobody has it through a wall. */
	marks() {
		const G = start(['puppet']), [me] = G.people; me.does(function* () { yield* begins(me); later(G); yield* me.stay(0.5); }); act(G, 40);
		Object.assign(G.place.world.hooks, require('../boxes.js')(G.place.world)); // (a server offline has nothing for a ray to meet, unless it is given it: here every part by its box)
		const rows = G.place.toJS(G.place.luau(`
			local RS = game:GetService("ReplicatedStorage")
			local rule, Rule, Sight = require(RS.Config.Prompts), require(RS.Shared.PromptRule), require(RS.Shared.PromptSight)
			local H = require(RS.Config.PestHouse)
			local plan = require(RS.Shared.World.PestPlan).new(H, 0.9, { more = nil })
			local stands = OverlapParams.new()
			stands.RespectCanCollide = true
			local free = {}
			local function isFree(x, z)
				local key = x * 1000 + z
				if free[key] == nil then
					local floor = if H.roomAt(Vector3.new(x, H.Floor, z)) then H.Floor else H.Ground
					free[key] = #workspace:GetPartBoundsInBox(CFrame.new(x, floor + 3.1, z), Vector3.new(1.7, 4.2, 1.7), stands) == 0 and floor
				end
				return free[key]
			end
			local out = {}
			-- (the lamb's mark comes only when the last fire burns: here it is asked for beforehand, as Trial/PestHouse makes it)
			local lamb = Instance.new("Part")
			lamb.Name, lamb.Anchored, lamb.CanCollide, lamb.CanQuery, lamb.CanTouch = "Lamb", true, false, false, false
			lamb.Size, lamb.Position = Vector3.new(0.4, 0.4, 0.4), H.Lamb.At
			local take = Instance.new("ProximityPrompt")
			take.MaxActivationDistance = H.Lamb.Reach
			take.Parent = lamb
			lamb.Parent = workspace
			for _, prompt in workspace:GetDescendants() do
				local at = prompt.Parent
				local spot = if prompt:IsA("ProximityPrompt") and at then (if at:IsA("Attachment") then at.WorldPosition elseif at:IsA("BasePart") then at.Position else nil) else nil
				if spot and spot.X > H.Box.X0 and spot.X < H.Box.X1 and spot.Z > H.Box.Z0 - 4 and spot.Z < -80 then
					local home = if at:IsA("Attachment") then at.WorldPosition else at.Position
					local reach = Rule.reach(rule, prompt.MaxActivationDistance, prompt:GetAttribute("Reach") or at:GetAttribute("Reach"))
					local places, hidden, through, room = 0, 0, 0, H.roomAt(home)
					for x = math.floor(home.X - reach), math.ceil(home.X + reach) do
						for z = math.floor(home.Z - reach), math.ceil(home.Z + reach) do
							local floor = isFree(x, z)
							if floor then
								local body, eye = Vector3.new(x, floor + 3, z), Vector3.new(x, floor + 4.6, z)
								if Rule.weigh(rule, body, eye, (home - eye).Unit, home, reach) then
									if Sight.reaches(rule, home, eye, body, nil, nil) then
										places += 1
										if H.roomAt(body) ~= room and room and H.roomAt(body) and not plan:sees(x, z, home.X, home.Z) then through += 1 end
									else hidden += 1 end
								end
							end
						end
					end
					table.insert(out, { prompt.Name, at.Name, places, hidden, through, home.X, home.Y, home.Z })
				end
			end
			return out`)[0]);
		const name = (r) => `${/Prompt$/.test(r[0]) ? r[1] : r[0]} (${r[5].toFixed(0)}, ${r[6].toFixed(1)}, ${r[7].toFixed(0)})`, few = rows.filter((r) => r[2] < 5), through = rows.filter((r) => r[4] > 0);
		say(rows.length > 55 && !few.length, `${rows.length} marks; each is offered from ${Math.min(...rows.map((r) => r[2]))} places at least${few.length ? `; too few: ${few.map((r) => `${name(r)} ${r[2]} (hidden ${r[3]})`).join('; ')}` : ''}`);
		say(!through.length, `none of them through a wall${through.length ? `: ${through.map((r) => `${name(r)} ${r[4]}`).join('; ')}` : ''}`);
	},

	/* WHOEVER IS ALONE WAKES FREE (World/DeathService), at once and always; and so does one whose friend goes home while he lies there. */
	wakes() {
		const gold = (G, p, n) => G.place.luau('local p, n = ... local d = require(game:GetService("ServerScriptService").Server.Services.DataService).get(p) if n then d.currency = n end return d.currency', p.player, n)[0];
		// what the one who lies there was last told
		const told = (G, p) => G.place.sent.filter((s) => s.to === p.player && s.args[0] && G.place.get(s.args[0], 'kind') !== undefined && ['downed', 'waiting', 'reviveDenied', 'revived', 'leftRun', 'wiped'].includes(String(G.place.get(s.args[0], 'kind')))).map((s) => ({ kind: String(G.place.get(s.args[0], 'kind')), cost: G.place.get(s.args[0], 'reviveCost'), wait: G.place.get(s.args[0], 'canWait') })).at(-1) || {};
		{
			const G = start(['puppet']), [me] = G.people;
			me.does(function* () {
				yield* begins(me); later(G); gold(G, me, 0);
				for (const nth of ['the first time', 'and again, seconds later']) {
					yield* me.stay(1); kill(G, me); yield* me.until(() => !me.alive, 3); yield* me.stay(0.4); const t = told(G, me), from = G.time; G.choose(me, 'Revive'); yield* me.until(() => me.alive, 8);
					say(me.alive && G.time - from < 1 && t.cost === 0 && t.wait === false, `alone, without a coin: asked for ${t.cost} gold, up ${f1(G.time - from)} s after his choice (${nth})`);
				}
				yield* me.stay(1); kill(G, me); yield* me.until(() => !me.alive, 3); const from = G.time; yield* me.until(() => me.alive, 80); say(me.alive && G.time - from < 65, `who does not choose wakes too, after ${f1(G.time - from)} s`); say(gold(G, me) === 0, 'and has not paid for it');
			});
			act(G, 160);
		}
		{
			const G = start(['puppet', 'puppet']), [a, b] = G.people;
			a.does(function* () {
				yield* begins(a); later(G); gold(G, a, 250); yield* a.stay(1); kill(G, a); yield* a.until(() => !a.alive, 3); yield* a.stay(0.4); let t = told(G, a); say(t.cost === 100 && t.wait === true, `with a friend in the run it takes ${t.cost} gold, or he waits for him`);
				G.choose(a, 'Revive'); yield* a.until(() => a.alive, 8); say(a.alive && gold(G, a) === 150, 'he pays, and is up'); yield* a.stay(1); kill(G, a); yield* a.until(() => !a.alive, 3); yield* a.stay(0.4); G.choose(a, 'Revive'); yield* a.stay(1); say(!a.alive && told(G, a).kind === 'reviveDenied', 'a second time within fifteen seconds he is told to wait');
				G.choose(a, 'Wait'); yield* a.stay(1); say(told(G, a).kind === 'waiting', 'he waits for his friend'); G.place.removePlayer(b.player); b.out = true; yield* a.stay(0.5); t = told(G, a); say(t.kind === 'downed' && t.cost === 0 && t.wait === false, `the friend goes home: he is asked anew, for ${t.cost} gold`);
				G.choose(a, 'Revive'); yield* a.until(() => a.alive, 8); say(a.alive && gold(G, a) === 150, 'and wakes free');
			});
			b.does(function* () { yield* b.until(() => b.out, 100); });
			act(G, 160);
		}
	},
};

/* FROM DOOR TO DOOR. */
const LAW = { careful: [240, 460, 2], 'careful,friend': [200, 480, 2], stander: [300, 800, 3], runner: [120, 700, 5], careless: [120, 700, 5], lost: [240, 900, 5] };
function whole(kinds, seeds) {
	for (const kind of kinds) {
		const times = [];
		for (let seed = only || 1; seed <= (only || seeds); seed++) {
			const G = start(kind.split(','), seed).play(900), [least, most, dead] = LAW[kind] || [60, 900, 9]; times.push(G.doneAt);
			if (danger) { const quick = 1 + 0.1 * danger / 100, full = 25 - 5 * danger / 100, p = G.people[0].log; say(Math.abs(G.nurse.pace - quick) < 1e-6 && Math.abs(p.full - full) < 0.01, `danger ${danger}: she is ${G.nurse.pace.toFixed(3)} as quick, a flame lasts ${f1(p.full)} s`); }
			const deaths = G.people.map((p) => p.log.deaths.length), left = G.people.flatMap((p) => p.log.fires).sort((a, b) => a.t - b.t);
			// (a hunter who is not there is no fair one: she is seen, and nobody walks about in the dark for ever)
			const absent = G.people.filter((p) => p.log.met.length < 5 || (p.log.longest || 0) > 40).map((p) => `${p.name} is left alone: seen ${p.log.met.length} times, ${f1(p.log.longest || 0)} s in the dark at a stretch`);
			if (absent.length) say(false, absent.join('; '));
			say(G.doneAt !== undefined && G.doneAt >= least && G.doneAt <= most && Math.max(...deaths) <= dead, `${kind}, seed ${seed}: ${G.doneAt === undefined ? 'NOT DONE after 900 s' : `${Math.floor(G.doneAt / 60)}:${String(Math.floor(G.doneAt % 60)).padStart(2, '0')}`}; deaths ${deaths}; flame left at the fires ${left.map((f) => `${f.id} ${f.left}`).join(', ')}`);
			for (const p of G.people) { const l = p.log; console.log(`         ${p.name}: seen her ${l.met.length} times, nearest ${f1(l.nearest)}; torch out ${l.out} times, ${f1(l.dark)} s in the dark (${f1(l.longest || 0)} at a stretch); relit ${l.relit}, from a friend ${l.friend}, candles lit ${l.candles}; ${l.way.toFixed(0)} studs; got up ${G.risen}${l.deaths.map((d) => `; died at ${d.t.toFixed(0)} s in ${d.room} (${d.at.map((v) => v.toFixed(0))}), by ${d.by}`).join('')}`); }
		}
	}
}

if (require.main === module) {
	const args = process.argv.slice(2).filter((a) => !/^(danger|seed)=/.test(a)), t0 = Date.now();
	if (args[0] === 'whole') { const n = Number(args.at(-1)); const kinds = args.slice(1).filter((a) => !/^\d+$/.test(a)); whole(kinds.length ? kinds : Object.keys(LAW), n || 3); }
	else for (const name of args.length ? args : Object.keys(scenes)) { if (!scenes[name]) { console.log(`no scene ${name}: ${Object.keys(scenes).join(' ')}`); bad++; continue; } console.log(name); scenes[name](); }
	console.log(`${bad ? `${bad} NOT AS IT SHOULD BE` : 'all as it should be'}  (${((Date.now() - t0) / 1000).toFixed(0)} s)`);
	process.exitCode = Math.min(bad, 99);
}
module.exports = { scenes, start, run, act, begins, later, off, more };

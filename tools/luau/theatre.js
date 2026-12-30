'use strict';
/*
	theatre.js - film strips of the frights (docs/systems/Fear.md) without Studio: the real place, the game's own client running in it,
	the game's own bodies, seen by the offline camera from the player's eyes.

		node tools/luau/theatre.js <fright> <out.png> [key=value ...]

		at=x,z          where they stand (the middle of a way: CatacombMaze.centre)      look=degrees or look=x,y,z   whither
		seen=0          how often this one has come before              calm=1           less motion
		y=-30           how high they stand (on a stair; else the floor)
		from=0 to=4 every=0.25      seconds of it, and one picture for so many           cols=5 wide=420 high=236
		bright=1        more light than there is in the game (to see where things are)
		do="walk 12 @1; stand @3; turn 90 0.4 @3.5; look 12,-66,-800 @5; crouch @6; up @7; hold Lever_x @8; let Lever_x @9; done Lever_x @9;
		    page A letter @1; page map @1; page shut @5; go x,z @3; lua <code> @2"
		                what the player does, and when

	It prints what was said, dimmed and thrown, second by second. As a module, for a film of several scenes with one start (4 s):

		const { theatre } = require('./tools/luau/theatre.js');
		const T = theatre({ area: 'tombs' });
		T.film({ play: 'dark', at: [40, -800], look: 90, file: 'dark.png', to: 4 });
		T.film({ ...another });                   // also: scene.each = (t, T) => {} at every picture, scene.before = (T) => {}

	What it cannot show: pictures on the earth and on the bodies, shadows, mist, dust; and nothing can be heard. What it is for: does it
	stand where it should, is it seen when it should be, how near, how large, how long, does the light fail in time.
*/
const fs = require('node:fs');
const path = require('node:path');
const { open } = require('./place.js');
const { part } = require('./saved.js');
const { earth } = require('./earth.js');
const { shapes } = require('./shapes.js');
const { bodies } = require('./bodies.js');
const { look, png } = require('./look.js');
const { flat } = require('./flat.js');
const X = require('./roblox.js');

const FOLDER = process.env.TLK_BODIES || path.join(process.env.TEMP || '/tmp', 'film');
const V = (v) => [v.X, v.Y, v.Z];
const EACH = 1 / 60;

/* Three at a time on this computer (the film is drawn on it, and Studio is open), and a second or a third only while there is memory
   for it: whoever comes later waits his turn. */
const ROOM = 500 * 2 ** 20;
function turn(most = 3) {
	const locks = Array.from({ length: most }, (_, i) => path.join(require('node:os').tmpdir(), `tlk_theatre_${i + 1}.lock`)), alive = (pid) => { try { process.kill(pid, 0); return true; } catch (e) { return e.code === 'EPERM'; } };
	const holder = (lock) => { try { return Number(fs.readFileSync(lock, 'utf8')); } catch { return -1; } };
	if (locks.some((l) => holder(l) === process.pid)) return;
	let lock;
	for (let waited = 0; !lock; waited += 1) {
		const tight = require('node:os').freemem() < ROOM && locks.some((l) => { const pid = holder(l); return pid > 0 && alive(pid); });
		for (const l of tight ? [] : locks) {
			const pid = holder(l);
			if (pid > 0 && !alive(pid)) { try { fs.unlinkSync(l); } catch { /* somebody else was quicker */ } }
			try { fs.writeFileSync(l, String(process.pid), { flag: 'wx' }); lock = l; break; } catch (e) { if (e.code !== 'EEXIST') throw e; }
		}
		if (lock) break;
		if (waited === 0) console.log('(other theatres are playing: waiting)');
		if (waited > 600) throw new Error('the other theatres never ended');
		Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 1000);
	}
	process.on('exit', () => { try { if (Number(fs.readFileSync(lock, 'utf8')) === process.pid) fs.unlinkSync(lock); } catch { /* it is gone */ } });
}

/* The remotes the server would have made, from the lists of scripts/Shared/Net.luau. */
function remotes(place) {
	const net = require('node:fs').readFileSync(path.join(place.root, 'scripts/Shared/Net.luau'), 'utf8');
	const names = (list) => [...(new RegExp(`local ${list}[^=]*= \\{([\\s\\S]*?)\\n\\}`).exec(net) || ['', ''])[1].matchAll(/^\s*"(\w+)"/gm)].map((m) => m[1]);
	const all = Object.entries({ RemoteEvent: names('EVENT_NAMES'), UnreliableRemoteEvent: names('UNRELIABLE_NAMES'), RemoteFunction: names('FUNCTION_NAMES') });
	if (!all[0][1].includes('FrightEvent')) throw new Error('the lists of scripts/Shared/Net.luau could not be read');
	place.luau(`
		local f = Instance.new("Folder")
		f.Name = "Remotes"
		${all.map(([kind, list]) => list.map((n) => `do local r = Instance.new("${kind}") r.Name = "${n}" r.Parent = f end`).join('\n')).join('\n')}
		f.Parent = game:GetService("ReplicatedStorage")
	`);
}

/* What hangs on a body's joints goes with it (the offline place has no physics): said once, holds from then on. */
function bodiesFollow(place) {
	place.world.steppers.push(() => {
		const stage = place.find('Workspace.TLK_Shades'), here = place.service('Workspace').$children.filter((m) => /^dead_/.test(m.$name));
		for (const m of [...(stage ? stage.$children : []), ...here]) if (X.isA(m, 'Model') && X.prop(m, 'PrimaryPart')) place.solveJoints(X.prop(m, 'PrimaryPart'));
	});
}

const AREAS = {
	tombs: {
		root: 'Workspace.Gameplay.Battleground.Decorations.Area4.Catacombs',
		more: ['Workspace.Gameplay.Battleground.Decorations.Area4.WallTorches', 'ServerStorage.Assets.TombKit'],
		earth: { x: [-200, 200], y: [-104, 96], z: [-1010, -720] },
		build: 'tools/BuildTombs.luau',
		bodies: ['dead_guard', 'dead_buried', 'dead_starved', 'dead_scullion'],
		shelf: {}, models: ['assets/Models/tombs/tombs.glb', 'assets/Models/tombs/tombs2.glb', 'assets/Models/vault/vault.glb'], kit: 'ServerStorage.Assets.TombKit',
		fog: [7, 20], lamp: { range: 13, power: 1.45, color: [1, 0.86, 0.66] }, even: 0.02, floor: -70,
	},
	wood: {
		root: 'Workspace.Gameplay.Battleground.Decorations.Area6.Forest', more: [], build: 'tools/MendWood.luau', parts: [''], // (until the place is saved with it)
		bodies: ['dead_guard', 'dead_buried', 'dead_villager', 'dead_burned', 'dead_huntsman'],
		earth: { x: [-420, 260], y: [-40, 60], z: [-1560, -1180] }, models: ['assets/Models/garth/garth.glb', 'assets/Models/works/works.glb'], kit: null,
		shelf: { StagSkull: 'ServerStorage.Assets.Forest.StagSkull', Rope: 'ServerStorage.Assets.WorksKit.BellRope_Hemp', Scarecrow: ['ServerStorage.Assets.Forest.Scarecrow', 'Workspace.Gameplay.Battleground.Decorations.Area3.Garden.Scarecrow'] }, // (configs/Frights.Shelf)
		fog: [10, 42], lamp: { range: 13, power: 1.3, color: [1, 0.86, 0.66] }, even: 0.1, floor: 3,
	},
};

const FLAT = new Set(['DocumentUi', 'TiredEyes', 'ScreenEdges']); // what of the screen is drawn over the picture (flat.js)

const DIGITS = { 0: [7, 5, 5, 5, 7], 1: [2, 6, 2, 2, 7], 2: [7, 1, 7, 4, 7], 3: [7, 1, 7, 1, 7], 4: [5, 5, 7, 1, 1], 5: [7, 4, 7, 1, 7], 6: [7, 4, 7, 5, 7], 7: [7, 1, 1, 2, 2], 8: [7, 5, 7, 5, 7], 9: [7, 5, 7, 1, 7], '.': [0, 0, 0, 0, 2] };
function write(rgb, width, x, y, text, size = 2) {
	for (const c of text) {
		(DIGITS[c] || []).forEach((row, j) => { for (let i = 0; i < 3; i++) if (row & (4 >> i)) for (let a = 0; a < size; a++) for (let b = 0; b < size; b++) { const q = ((y + j * size + a) * width + x + i * size + b) * 3; rgb[q] = 255; rgb[q + 1] = 210; rgb[q + 2] = 120; } });
		x += 4 * size;
	}
}

function theatre({ area = 'tombs', say = false, print } = {}) {
	turn();
	const A = AREAS[area], heard = [];
	const place = open('world', {
		side: 'client',
		print(kind, text, trace) {
			heard.push([place ? place.world.scheduler.now : 0, kind, text]);
			if (print) print(kind, text, trace);
			else if (kind === 'error' || (kind === 'warn' && /Fright/.test(text))) console.log(`${kind.toUpperCase()}  ${text}${trace ? `\n${trace}` : ''}`);
			else if (say) console.log(`        (${text.slice(0, 200)})`);
		},
	});
	place.patience = 1e9;
	const things = [A.root, ...A.more, ...Object.values(A.shelf).flat(), ...A.bodies.map((n) => `ServerStorage.Assets.Undead.${n}`)], castle = part('ForgottenLands', ['Workspace.Terrain', ...things]);
	const lent = new Set(Object.values(A.shelf).flat());
	for (const name of things) { try { castle.into(place, name); } catch (e) { if (!lent.has(name)) throw e; } } // (one of its places may be empty)
	const on = (at) => { const got = [at].flat().map((n) => { try { return place.find(n); } catch { return null; } }).find(Boolean); if (!got) throw new Error(`nothing at ${at}`); return got; };
	const ground = earth(castle, A.earth).under(place);
	if (A.build) { const [tool] = place.runFile(path.join(place.root, A.build)); for (const part of A.parts || ['earth', 'things']) place.call(tool, part); }
	place.luau(`
		local shelf = Instance.new("Folder")
		shelf.Name = "TLK_Bodies"
		for _, m in game:GetService("ServerStorage").Assets.Undead:GetChildren() do m:Clone().Parent = shelf end
		shelf.Parent = game:GetService("ReplicatedStorage")
		-- what the server lays out beside them (Server/World/FrightService); the lantern in its outline
		local more = Instance.new("Folder")
		more.Name = "TLK_Frights"
		for name, thing in ... do local copy = thing:Clone() copy.Name = name copy.Parent = more end
		local lantern = Instance.new("Model")
		lantern.Name = "Lantern"
		for _, r in { { "Hang", 0.2, 0.2, 0.2, 0, 1 }, { "Cap", 0.7, 0.2, 0.7, -0.84, 0 }, { "Rim", 0.6, 0.07, 0.6, -0.93, 0 }, { "Rim", 0.6, 0.07, 0.6, -1.5, 0 }, { "Glass", 0.46, 0.52, 0.46, -1.21, 0.6 }, { "Flame", 0.16, 0.16, 0.16, -1.13, 0 } } do
			local p = Instance.new("Part")
			p.Name, p.Size, p.CFrame, p.Transparency, p.Anchored = r[1], Vector3.new(r[2], r[3], r[4]), CFrame.new(0, r[5], 0), r[6], true
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			p.Color = if r[1] == "Flame" then Color3.fromRGB(255, 220, 150) elseif r[1] == "Glass" then Color3.fromRGB(200, 160, 100) else Color3.fromRGB(46, 41, 38)
			p.Parent = lantern
			if r[1] == "Flame" then
				local l = Instance.new("PointLight")
				l.Name, l.Color, l.Range, l.Brightness = "LanternLight", Color3.fromRGB(255, 214, 152), 9, 1.2
				l.Parent = p
				lantern.PrimaryPart = p
			end
		end
		lantern.Parent = more
		more.Parent = game:GetService("ReplicatedStorage")
		-- everything a fright says, dims and throws is written down
		_G.told = {}
		local V = require(game:GetService("ReplicatedStorage").Shared.Fear.Voice)
		local was = V.say
		V.say = function(name, where, share, speed)
			table.insert(_G.told, { "says", name, if typeof(where) == "Instance" then where.Name else where, share or 1 })
			return was(name, where, share, speed)
		end
	`, place.toLua(Object.fromEntries(Object.entries(A.shelf).map(([name, at]) => [name, on(at)]))));
	for (const at of Object.values(A.shelf)) place.luau('(...):Destroy()', on(at));
	remotes(place);
	bodiesFollow(place);
	place.boot();
	const [me] = place.luau('return game:GetService("Players").LocalPlayer');
	place.luau('game:GetService("Players").LocalPlayer:LoadCharacter()');
	const [root] = place.luau('return game:GetService("Players").LocalPlayer.Character.PrimaryPart');
	const [humanoid] = place.luau('return game:GetService("Players").LocalPlayer.Character:FindFirstChildOfClass("Humanoid")');
	const [camera] = place.luau('workspace.CurrentCamera.CameraType = Enum.CameraType.Custom; return workspace.CurrentCamera');
	const [Controller, Dark, Shades] = place.luau('local p = game:GetService("Players").LocalPlayer; local F = game:GetService("ReplicatedStorage").Shared.Fear; return require(p.PlayerScripts.Client.Controllers.FrightController), require(F.Dark), require(F.Shades)');
	const kit = shapes(place, A.kit, A.models), all = bodies(FOLDER);
	const base = X.partsOf(place.find(A.root)).filter((p) => area !== 'wood' || p.$name === 'Trunk' || !(X.isA(p, 'MeshPart') || X.isA(p, 'UnionOperation')) || Math.max(...V(X.prop(p, 'Size'))) < 9);
	kit.solid(base);
	const you = { at: [0, 0], y: A.floor, yaw: 0, pitch: 0, speed: 0, tall: 4.6, turn: null };
	let woken = false; // (the first seconds of a player are seen through the waking of ViewController: 52 degrees wide, not 80)
	const candles = [];
	(function walk(i) { for (const c of i.$children) { if (X.isA(c, 'PointLight') && c.$parent && X.isA(c.$parent, 'BasePart')) candles.push(c); walk(c); } })(place.find('Workspace.Gameplay'));

	const set = (o, k, v) => place.set(o, k, v);
	/* What a ray meets of the earth and of all that is solid: { d, p } or null. */
	const meets = (o, d) => { const r = place.world.hooks.raycast(new X.Vector3(...o), new X.Vector3(...d)); return r === undefined ? null : { d: r.Distance, p: V(r.Position) }; };
	/* One picture of the game: where they are, whither they look, then the clock goes on. */
	function step(dt = EACH) {
		if (you.turn) { const q = you.turn; q.t += dt; const k = Math.min(1, q.t / q.long), e = k * k * (3 - 2 * k); you.yaw = q.y0 + (q.y1 - q.y0) * e; you.pitch = q.p0 + (q.p1 - q.p0) * e; if (k >= 1) you.turn = null; }
		if (you.speed) { // nobody walks through the earth
			const d = [-Math.sin(you.yaw), 0, -Math.cos(you.yaw)], hit = meets([you.at[0], you.y + 2.4, you.at[1]], d.map((v) => v * 1.6));
			if (!hit) { you.at[0] += d[0] * you.speed * dt; you.at[1] += d[2] * you.speed * dt; }
		}
		const g = meets([you.at[0], you.y + 2.6, you.at[1]], [0, -12, 0]);
		if (g) you.y = g.p[1];
		const cs = Math.cos(you.yaw), sn = Math.sin(you.yaw), cp = Math.cos(you.pitch), sp = Math.sin(you.pitch);
		set(root, 'CFrame', new X.CFrame(you.at[0], you.y + 3, you.at[1], cs, 0, sn, 0, 1, 0, -sn, 0, cs));
		set(root, 'AssemblyLinearVelocity', new X.Vector3(-sn * you.speed, 0, -cs * you.speed));
		set(camera, 'CFrame', new X.CFrame(you.at[0], you.y + you.tall, you.at[1], cs, sn * sp, sn * cp, 0, cp, -sp, -sn, cs * sp, cs * cp));
		place.run(dt);
	}
	const angles = (to) => { const d = [to[0] - you.at[0], to[1] - you.y - you.tall, to[2] - you.at[1]]; return [Math.atan2(-d[0], -d[2]), Math.atan2(d[1], Math.hypot(d[0], d[2]))]; };
	function face(to, long = 0) {
		let [y, p] = Array.isArray(to) ? angles(to) : [-to * Math.PI / 180, 0];
		while (y - you.yaw > Math.PI) y -= 2 * Math.PI;
		while (y - you.yaw < -Math.PI) y += 2 * Math.PI;
		if (long) you.turn = { t: 0, long, y0: you.yaw, y1: y, p0: you.pitch, p1: p }; else { you.yaw = y; you.pitch = p; you.turn = null; }
	}
	const prompt = (name) => place.luau('local n = ... for _, p in workspace:GetDescendants() do if p:IsA("ProximityPrompt") and p.Name == n then return p end end', name)[0];
	const signal = (name, p) => place.fire(place.luau(`return game:GetService("ProximityPromptService").${name}`)[0], p, me);
	/* What the player does: "walk 12", "turn 90 0.4", "look x,y,z 0.3", "hold <prompt>"... */
	function act(text) {
		const [what, a, b] = text.trim().split(/\s+/);
		if (what === 'walk') you.speed = Number(a || 12);
		else if (what === 'stand') you.speed = 0;
		else if (what === 'turn') { const y = you.yaw - Number(a) * Math.PI / 180; you.turn = { t: 0, long: Number(b || 0.4), y0: you.yaw, y1: y, p0: you.pitch, p1: you.pitch }; } else if (what === 'look') face(a.includes(',') ? a.split(',').map(Number) : Number(a), Number(b || 0));
		else if (what === 'crouch' || what === 'up') { you.tall = what === 'up' ? 4.6 : 2.7; place.luau('local h, on = ... h:SetAttribute("Crouching", on)', humanoid, what === 'crouch'); } else if (what === 'go') { you.at = a.split(',').map(Number); } else if (['hold', 'let', 'done'].includes(what)) {
			const p = prompt(a);
			if (!p) throw new Error(`no prompt named ${a}`);
			signal({ hold: 'PromptButtonHoldBegan', let: 'PromptButtonHoldEnded', done: 'PromptTriggered' }[what], p);
		} else if (what === 'page' && a === 'shut') place.fire(place.luau('return game:GetService("Players").LocalPlayer.PlayerGui.DocumentUi.Veil.MouseButton1Click')[0]);
		else if (what === 'page') place.fire(place.luau('return game:GetService("ReplicatedStorage").Remotes.DocumentEvent.OnClientEvent')[0], place.toLua(a === 'map' ? { kind: 'picture', image: 'the map', aspect: 4 / 3 } : { kind: 'open', title: text.trim().slice(5) || 'A page', body: 'words' }));
		else if (what === 'lua') place.luau(text.trim().slice(4));
		else throw new Error(`what is "${what}"?`);
	}

	const inUse = (o) => { const c = X.cframeOf(o); return c.Y > A.floor - 60; };
	/* What they see just now: { width, height, rgb }. */
	function see({ wide = 420, high = 236, bright = 0 } = {}) {
		const c = X.prop(camera, 'CFrame'), from = [c.X, c.Y, c.Z], to = [c.X - c.$02, c.Y - c.$12, c.Z - c.$22], [share] = place.call(place.get(Dark, 'share'));
		const stage = place.find('Workspace.TLK_Shades'), parts = [], meshes = [], lamps = [], sheets = [];
		// (the frights' own, and whoever a scene has stood in the Workspace: "dead_huntsman" and the like)
		for (const o of [...(stage ? stage.$children : []), ...place.service('Workspace').$children.filter((q) => /^dead_/.test(q.$name))]) {
			if (X.isA(o, 'Model') && all.knows(o)) { const r = X.prop(o, 'PrimaryPart'); if (r && inUse(r)) meshes.push(...all.stand(o)); } else for (const p of X.isA(o, 'BasePart') ? [o, ...X.partsOf(o)] : X.partsOf(o)) if (inUse(p) && p.$name !== 'Mask' && X.prop(p, 'Transparency') < 0.9) parts.push(p); // (Mask: the wall's own earth laid over a face, Fear/WallFace; here it would be a pale slab)
		}
		for (const a of place.service('Workspace').$children.find((q) => X.isA(q, 'Terrain')).$children) {
			const l = X.isA(a, 'Attachment') && a.$children.find((q) => X.isA(q, 'PointLight'));
			if (l && X.prop(l, 'Enabled') && X.prop(l, 'Brightness') > 0.01) { const q = X.prop(l, 'Color'); lamps.push({ at: V(X.prop(a, 'WorldPosition')), range: X.prop(l, 'Range') * 1.4, power: X.prop(l, 'Brightness') * 0.8, color: [q.R, q.G, q.B] }); }
		}
		for (const l of candles) { // the candles and fires of the place
			if (!l.$parent || !X.prop(l, 'Enabled') || X.prop(l, 'Brightness') < 0.01) continue;
			const p = X.cframeOf(l.$parent), q = X.prop(l, 'Color');
			if (Math.hypot(p.X - from[0], p.Y - from[1], p.Z - from[2]) < A.fog[1] + X.prop(l, 'Range')) lamps.push({ at: [p.X, p.Y, p.Z], range: X.prop(l, 'Range') * 1.4, power: X.prop(l, 'Brightness') * 0.8, color: [q.R, q.G, q.B] });
		}
		const gui = place.find('Workspace.TLK_Frights.FarFace');
		if (gui && X.prop(gui, 'Enabled')) {
			const p = X.prop(gui, 'Adornee'), at = V(X.cframeOf(p)), own = X.prop(gui, 'Size'), size = [own.X.Scale, own.Y.Scale], off = X.prop(gui, 'StudsOffsetWorldSpace');
			sheets.push({ at: [at[0], at[1] + off.Y, at[2]], spots: gui.$children.filter((f) => X.isA(f, 'Frame') && X.prop(f, 'Visible')).sort((a, b) => X.prop(a, 'ZIndex') - X.prop(b, 'ZIndex')).map((f) => { const q = X.prop(f, 'Position'), s = X.prop(f, 'Size'), k = X.prop(f, 'BackgroundColor3'); return { x: (q.X.Scale - 0.5) * size[0], y: (0.5 - q.Y.Scale) * size[1], w: s.X.Scale * size[0], h: s.Y.Scale * size[1], turn: X.prop(f, 'Rotation'), color: [k.R * 255, k.G * 255, k.B * 255], show: 1 - X.prop(f, 'BackgroundTransparency'), round: f.$name !== 'tooth' }; }) });
		}
		const lantern = { ...A.lamp, power: A.lamp.power * share }, near = base.filter((p) => { const q = X.cframeOf(p); return Math.hypot(q.X - from[0], q.Z - from[2]) < (bright ? 60 : A.fog[1] + 6) && p.$parent !== null; });
		const picture = look({ ground, kit, parts: [...near, ...parts], meshes, sheets, from, to, lamp: bright ? { ...lantern, range: 40, power: 1.3 * bright } : lantern, lamps, even: bright ? 0.2 : A.even, fog: bright ? null : A.fog, far: bright ? 60 : A.fog[1] + 4, fov: X.prop(camera, 'FieldOfView'), width: wide, height: high });
		const pane = place.find(`Players.${me.$name}.PlayerGui`);
		points(picture, c, place.service('Workspace').$children.find((q) => q.$name === 'TLK_Glints'));
		for (const g of pane.$children.filter((q) => X.isA(q, 'ScreenGui') && FLAT.has(q.$name)).sort((a, b) => X.prop(a, 'DisplayOrder') - X.prop(b, 'DisplayOrder'))) flat(picture, g);
		return picture;
	}
	/* Flames and eyes far off, as Client/Controllers/GlintController draws them: a point, never smaller than one of the picture's. */
	function points(picture, c, folder) {
		const { width: w, height: h, rgb } = picture, k = h / 2 / Math.tan(X.prop(camera, 'FieldOfView') * Math.PI / 360);
		for (const g of folder ? folder.$children.filter((q) => X.isA(q, 'BillboardGui')) : []) {
			if (!X.prop(g, 'Enabled')) continue;
			const q = X.prop(g, 'Adornee'); if (!q || !q.$parent) continue;
			const d = X.pointToObject(c, X.prop(q, 'Position')); if (d.Z > -0.5) continue;
			const x = w / 2 + d.X / -d.Z * k, y = h / 2 - d.Y / -d.Z * k, core = g.$children.filter((f) => X.isA(f, 'Frame')).pop(), show = 1 - X.prop(core, 'BackgroundTransparency'), col = X.prop(core, 'BackgroundColor3'), size = Math.max(0.8, X.prop(g, 'Size').X.Offset * X.prop(core, 'Size').X.Scale / 2 * h / 1080);
			for (let j = Math.floor(y - size * 3); j <= y + size * 3; j++) for (let i = Math.floor(x - size * 3); i <= x + size * 3; i++) {
				if (i < 0 || j < 0 || i >= w || j >= h) continue;
				const far = Math.hypot(i + 0.5 - x, j + 0.5 - y), a = show * (far < size ? 1 : far < size * 3 ? 0.16 : 0), p = (j * w + i) * 3;
				[col.R, col.G, col.B].forEach((v, n) => { rgb[p + n] += (v * 255 - rgb[p + n]) * a; });
			}
		}
	}

	/* One film: see the head of this file. Answers { pictures, told }. */
	function film(scene) {
		const { play, at, look: whither = 0, seen = 0, calm = false, walk = 0, from = 0, to = 4, every = 0.25, cols = 5, wide = 420, high = 236, bright = 0, file, quiet } = scene;
		place.luau('local s, name, n = ... s.times[name] = n', place.call(place.get(Controller, 'state'))[0], play || '-', seen);
		Object.assign(you, { at: [...at], y: scene.y ?? A.floor + 1, yaw: 0, pitch: 0, speed: 0, tall: 4.6, turn: null });
		place.luau('local h = ... h:SetAttribute("Crouching", nil)', humanoid);
		step(); face(whither);
		if (scene.before) scene.before(api);
		for (let t = 0; t < (scene.warm ?? (woken ? 0.8 : 16)); t += EACH) step();
		woken = true;
		you.speed = walk;
		// (twice a second the controller asks the screen again whether less motion is wanted: so it is the screen that must say it)
		place.luau('local on = ...; _G.told = {}; require(game:GetService("ReplicatedStorage").Shared.Fear.Dark).calm = on; require(game:GetService("Players").LocalPlayer.PlayerScripts.Client.UI.ScreenEdges).still = function() return on end', Boolean(calm));
		const plan = (scene.do || []).map((d) => (typeof d === 'string' ? { t: Number(/@\s*([\d.]+)/.exec(d)[1]), what: d.replace(/@.*/, '') } : d)).sort((a, b) => a.t - b.t);
		const pictures = [], lines = [];
		if (play) place.luau('local p, name = ... p:SetAttribute("PlayFright", name)', me, play);
		let next = from, dark = 1;
		for (let t = 0; t <= to + 1e-6; t += EACH) {
			while (plan.length && plan[0].t <= t) { const d = plan.shift(); lines.push([t, `(they ${d.what})`]); act(d.what); }
			if (scene.each) scene.each(t, api);
			step();
			for (const line of place.toJS(place.luau('local t = _G.told; _G.told = {}; return t')[0]) || []) lines.push([t, `${line[1]} ${typeof line[2] === 'object' ? V(line[2]).map((v) => v.toFixed(1)) : line[2]}${line[3] !== 1 ? ` x${Number(line[3]).toFixed(2)}` : ''}`]);
			const [share] = place.call(place.get(Dark, 'share'));
			if ((share < 0.05) !== (dark < 0.05)) lines.push([t, share < 0.05 ? 'BLACK' : `light again (${share.toFixed(2)})`]);
			dark = share;
			if (t >= next - 1e-6) { next += every; pictures.push({ t, ...see({ wide, high, bright }) }); }
		}
		if (!quiet) for (const [t, text] of lines) console.log(`   ${t.toFixed(2).padStart(6)}  ${text}`);
		if (file) sheet(pictures, cols, file);
		return { pictures, told: lines };
	}
	function sheet(pictures, cols, file) {
		const { width: w, height: h } = pictures[0], rows = Math.ceil(pictures.length / cols), W = cols * (w + 4) + 4, H = rows * (h + 4) + 4, out = new Uint8ClampedArray(W * H * 3).fill(40);
		pictures.forEach((p, i) => {
			const x0 = 4 + (i % cols) * (w + 4), y0 = 4 + Math.floor(i / cols) * (h + 4);
			for (let y = 0; y < h; y++) out.set(p.rgb.subarray(y * w * 3, (y + 1) * w * 3), ((y0 + y) * W + x0) * 3);
			write(out, W, x0 + 5, y0 + 5, p.t.toFixed(2));
		});
		png(file, W, H, out);
		console.log(`${file}  ${pictures.length} pictures, ${W} x ${H}`);
	}
	const api = { place, you, step, face, act, see, film, sheet, ground, Controller, Dark, Shades, X, find: (name) => place.find(`${A.root}.${name}`), heard };
	return api;
}

module.exports = { theatre, remotes, bodiesFollow, turn, AREAS };

if (require.main === module) {
	const [play, file, ...rest] = process.argv.slice(2);
	if (!file) { console.log('node tools/luau/theatre.js <fright> <out.png> [at=x,z look=deg seen=0 from=0 to=4 every=0.25 do="walk 12 @1"]'); process.exit(1); }
	const o = Object.fromEntries(rest.map((a) => { const i = a.indexOf('='); return [a.slice(0, i), a.slice(i + 1)]; })), num = (k, v) => (o[k] === undefined ? v : Number(o[k]));
	const T = theatre({ area: o.area || 'tombs', say: o.say === '1' });
	T.film({ play: play === '-' ? undefined : play, file, at: (o.at || '35,-800').split(',').map(Number), look: (o.look || '0').includes(',') ? o.look.split(',').map(Number) : num('look', 0), seen: num('seen', 0), calm: o.calm === '1', walk: num('walk', 0), y: num('y', undefined), from: num('from', 0), to: num('to', 4), every: num('every', 0.25), cols: num('cols', 5), wide: num('wide', 420), high: num('high', 236), bright: num('bright', 0), do: (o.do || '').split(';').filter((s) => s.trim()) });
}

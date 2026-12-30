'use strict';
/*
	services.js - what the services and the more alive classes do: players, humanoids, tweens, sounds, remotes, data
	stores, input... All of it runs on the virtual clock of its world and in memory; nothing here reaches the network.
*/
const R = require('./runtime.js');
const X = require('./roblox.js');
const S = require('./strings.js');

const { EMPTY, LuaTable, Thread, raise, typeOf, tostring, checkNumber, checkInteger, checkString, checkFunction, optional, truthy, toText, fromText, running, call, first, table } = R;
const { Instance, describe, classInfo, isA, prop, store, write, changed, childNamed, descendants, isInside, fullName, destroy, clone, setParent, list, need, item, Enum, Vector3, Vector2, CFrame, Color3, IDENTITY, V0 } = X;

const quiet = (names) => Object.fromEntries(names.split(' ').map((name) => [name, () => EMPTY])); // has no effect that could be seen here
const by = (world, seconds, f) => world.scheduler.after(seconds, new Thread(() => { f(); return EMPTY; }), []);
function* pause(world, seconds) { world.scheduler.after(seconds, running(), null); yield EMPTY; }
/* a method that asks the servers of Roblox: it takes `latency` seconds */
const later = (f) => function* (self, ...args) {
	const { latency } = self.$world;
	if (latency > 0) yield* pause(self.$world, latency);
	return f(self, ...args);
};
const both = (methods) => { // the ...Async name and the old one
	const out = {};
	for (const k of Object.keys(methods)) { out[k] = methods[k]; out[`${k}Async`] = methods[k]; }
	return out;
};
const offline = (what) => () => raise(`${what}: the web is out of reach of tools/luau`);

/* A copy of a value as it comes out of a remote: tables anew and without metatables, no functions, only strings as names. */
function carry(v, functions = false) {
	if (typeof v === 'function') return functions ? v : undefined;
	if (!(v instanceof LuaTable)) return v instanceof Thread ? undefined : v;
	if (v.arr.length > 0) return new LuaTable(v.arr.map((x) => carry(x, functions)), null); // what else a list holds is lost
	const out = new LuaTable([], null);
	for (const [k, x] of v.rec !== null ? Object.entries(v.rec) : v.map || EMPTY) R.rawset(out, tostring(k), carry(x, functions));
	return out;
}

//==========================================================================
// The game itself
//==========================================================================
describe('ServiceProvider', {
	methods: {
		GetService(self, name) {
			checkString(name, 1, 'GetService');
			const info = classInfo(name);
			if (self !== self.$world.game) return self.$children.find((c) => c.$class.name === name) || self.$world.create(name, self);
			if (info !== null && !info.service && !self.$world.services.has(name)) raise(`'${name}' is not a valid Service name`);
			return self.$world.service(name);
		},
		FindService: (self, name) => self.$world.services.get(name),
	},
});
describe('DataModel', {
	props: { Workspace: { get: (self) => self.$world.workspace } },
	methods: {
		BindToClose(self, f) { (self.$closing || (self.$closing = [])).push(checkFunction(f, 1, 'BindToClose')); return EMPTY; },
		IsLoaded: () => true,
		GetFastFlag: () => false,
		...quiet('Shutdown'),
	},
});

const onlyClient = (name) => ({
	type: '!Any',
	get: (self) => (self.$world.side === 'client' ? self.$signal(name) : raise(`${name} event can only be used from local scripts`)),
});
describe('RunService', {
	props: { RenderStepped: onlyClient('RenderStepped'), PreRender: onlyClient('PreRender'), ClientGitHash: { get: () => '' } },
	methods: {
		IsServer: (self) => self.$world.side === 'server',
		IsClient: (self) => self.$world.side === 'client',
		IsStudio: (self) => self.$world.studio,
		IsRunning: () => true,
		IsRunMode: () => false,
		IsEdit: () => false,
		BindToRenderStep(self, name, priority, fn) {
			if (self.$world.side !== 'client') raise('BindToRenderStep can only be called from local scripts');
			const bound = self.$bound || (self.$bound = []);
			bound.push({ name: checkString(name, 1, 'BindToRenderStep'), priority: checkNumber(priority, 2, 'BindToRenderStep'), fn: checkFunction(fn, 3, 'BindToRenderStep') });
			bound.sort((a, b) => a.priority - b.priority);
			return EMPTY;
		},
		UnbindFromRenderStep(self, name) {
			self.$bound = (self.$bound || []).filter((b) => b.name !== name); // a name that is not bound is no error
			return EMPTY;
		},
	},
});

//==========================================================================
// Tweens
//==========================================================================
const bounce = (t) => { // the Out form
	if (t < 1 / 2.75) return 7.5625 * t * t;
	if (t < 2 / 2.75) return 7.5625 * (t - 1.5 / 2.75) ** 2 + 0.75;
	return t < 2.5 / 2.75 ? 7.5625 * (t - 2.25 / 2.75) ** 2 + 0.9375 : 7.5625 * (t - 2.625 / 2.75) ** 2 + 0.984375;
};
const EASE_IN = { // the usual curves; Roblox does not publish its own
	Linear: (t) => t, Sine: (t) => 1 - Math.cos(t * Math.PI / 2), Quad: (t) => t * t, Cubic: (t) => t ** 3, Quart: (t) => t ** 4, Quint: (t) => t ** 5,
	Exponential: (t) => (t === 0 ? 0 : t === 1 ? 1 : 2 ** (10 * (t - 1)) - 0.001 * (1 - t)), Circular: (t) => 1 - Math.sqrt(Math.max(0, 1 - t * t)),
	Back: (t) => t * t * (2.70158 * t - 1.70158), Bounce: (t) => 1 - bounce(1 - t),
	Elastic: (t) => (t === 0 || t === 1 ? t : -(2 ** (10 * (t - 1))) * Math.sin((t - 1 - 0.075) * 2 * Math.PI / 0.3)),
};
function ease(t, style, direction) {
	const f = EASE_IN[style];
	if (direction === 'In') return f(t);
	if (direction === 'Out') return 1 - f(1 - t);
	return t < 0.5 ? f(2 * t) / 2 : 1 - f(2 - 2 * t) / 2;
}
const mixNumber = (a, b, t) => a + (b - a) * t;
const MIX = {
	number: mixNumber, boolean: (a, b, t) => (t >= 1 ? b : a), EnumItem: (a, b, t) => (t >= 1 ? b : a), CFrame: X.lerp, UDim: X.lerpUDim,
	Vector3: (a, b, t) => Vector3.prototype.Lerp(a, b, t), Vector2: (a, b, t) => Vector2.prototype.Lerp(a, b, t),
	Color3: (a, b, t) => Color3.prototype.Lerp(a, b, t), UDim2: (a, b, t) => X.UDim2.prototype.Lerp(a, b, t),
	Rect: (a, b, t) => new X.Rect(MIX.Vector2(a.Min, b.Min, t), MIX.Vector2(a.Max, b.Max, t)),
	NumberRange: (a, b, t) => new X.NumberRange(mixNumber(a.Min, b.Min, t), mixNumber(a.Max, b.Max, t)),
};
const playback = (name) => item('PlaybackState', name);
describe('TweenService', {
	methods: {
		Create(self, target, info, goals) {
			need(Instance, target, 1, 'Create');
			need(X.TweenInfo, info, 2, 'Create');
			if (!(goals instanceof LuaTable)) raise('TweenService:Create: argument 3 must be a table of properties');
			const world = self.$world;
			const parts = [];
			for (const [k, v] of goals.rec === null ? EMPTY : Object.entries(goals.rec)) {
				const m = target.$class.members[k];
				if (m === undefined || m.type === undefined) raise(`TweenService:Create no property named '${k}' for object '${target.$name}'`);
				const now = prop(target, k);
				if (typeOf(now) !== typeOf(v)) raise(`TweenService:Create property named '${k}' cannot be tweened due to type mismatch (property is a '${typeOf(now)}', but given type is '${typeOf(v)}')`);
				if (MIX[typeOf(v)] === undefined || m.readOnly) raise(`TweenService:Create property named '${k}' on object '${target.$name}' is not a data type that can be tweened`);
				parts.push({ m, to: v, from: undefined });
			}
			const tween = world.create('Tween');
			Object.assign(tween.$values, { Instance: target, TweenInfo: info, PlaybackState: playback('Begin') });
			tween.$tween = { target, info, parts, elapsed: 0, started: false };
			return tween;
		},
		GetValue: (self, t, style, direction) => ease(Math.max(0, Math.min(1, checkNumber(t, 1, 'GetValue'))), X.toEnumItem('EasingStyle', style).Name, X.toEnumItem('EasingDirection', direction).Name),
		SmoothDamp(self, now, target, velocity, time, maxSpeed, dt) { // [the new value, the new velocity], for numbers and vectors
			const w = 2 / Math.max(0.0001, checkNumber(time, 4, 'SmoothDamp')), step = optional(dt, 1 / 60, checkNumber, 6, 'SmoothDamp');
			const x = w * step, e = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x);
			const one = (c, t, v) => { const d = c - t, k = (v + w * d) * step; return [t + (d + k) * e, (v - w * k) * e]; };
			if (typeof now === 'number') return one(now, target, velocity);
			const keys = now instanceof Vector3 ? ['X', 'Y', 'Z'] : ['X', 'Y'];
			const all = keys.map((k) => one(now[k], target[k], velocity[k]));
			const Class = now instanceof Vector3 ? Vector3 : Vector2;
			return [new Class(...all.map((v) => v[0])), new Class(...all.map((v) => v[1]))];
		},
	},
});
function stopTween(tween, state) {
	const world = tween.$world;
	world.tweens.delete(tween);
	for (const { m } of tween.$tween.parts) {
		const owners = world.tweened.get(tween.$tween.target);
		if (owners !== undefined && owners.get(m.name) === tween) owners.delete(m.name);
	}
	store(tween, 'PlaybackState', playback(state));
	if (state !== 'Paused') { tween.$tween.elapsed = 0; tween.$tween.started = false; tween.$fire('Completed', playback(state)); }
}
function stepTween(tween, dt) {
	const { target, info, parts } = tween.$tween;
	tween.$tween.elapsed += dt;
	const time = tween.$tween.elapsed - info.DelayTime;
	if (time < 0) return;
	if (!tween.$tween.started) {
		tween.$tween.started = true;
		store(tween, 'PlaybackState', playback('Playing'));
		for (const part of parts) part.from = X.prop(target, part.m.name);
	}
	const one = info.Reverses ? info.Time * 2 : info.Time;
	const rounds = info.RepeatCount < 0 ? Infinity : info.RepeatCount + 1;
	const round = one > 0 ? Math.floor(time / one + 1e-9) : Infinity;
	let t = info.Reverses ? 0 : 1;
	if (round < rounds) {
		t = (time - round * one) / info.Time;
		t = Math.max(0, t > 1 ? 2 - t : t);
	} else if (round === Infinity && rounds === Infinity) t = 1;
	const eased = ease(t, info.EasingStyle.Name, info.EasingDirection.Name);
	for (const { m, from, to } of parts) write(target, m, t === 1 ? to : t === 0 ? from : MIX[typeOf(to)](from, to, eased));
	if (round >= rounds) stopTween(tween, 'Completed');
}
describe('TweenBase', {
	methods: {
		Play(self) {
			const world = self.$world;
			if (world.tweens.has(self)) return EMPTY;
			const { target, parts, info } = self.$tween;
			let owners = world.tweened.get(target);
			if (owners === undefined) world.tweened.set(target, owners = new Map());
			for (const { m } of parts) { // the newest tween of a property wins
				const other = owners.get(m.name);
				if (other !== undefined && other !== self) stopTween(other, 'Cancelled');
				owners.set(m.name, self);
			}
			world.tweens.add(self);
			store(self, 'PlaybackState', playback(info.DelayTime > 0 && !self.$tween.started ? 'Delayed' : 'Playing'));
			return EMPTY;
		},
		Pause(self) { if (self.$world.tweens.has(self)) stopTween(self, 'Paused'); return EMPTY; },
		Cancel(self) { if (self.$world.tweens.has(self) || prop(self, 'PlaybackState').Name === 'Paused') stopTween(self, 'Cancelled'); return EMPTY; },
	},
});

//==========================================================================
// Sounds and animations: they only keep the time
//==========================================================================
/* Something that plays: { at, speed, length, looped } are functions of `self`; `over` is called at the end. */
const lengthOf = (self) => (self.$values.$length === undefined ? self.$world.seconds : self.$values.$length);
function startPlaying(self, speed, looped, ended, went) {
	self.$world.playing.set(self, (dt) => {
		const length = lengthOf(self);
		self.$at = (self.$at || 0) + dt * speed();
		if (self.$at < length) return;
		if (looped()) { self.$at %= length || 1; went(); return; }
		stopPlaying(self);
		ended();
	});
}
const stopPlaying = (self) => { self.$world.playing.delete(self); self.$at = 0; };
const isPlaying = (self) => self.$world.playing.has(self);
const at = { get: (self) => self.$at || 0, set: (self, v) => { self.$at = v; } };

const soundId = (self) => (self.$class.members.SoundId === undefined ? '' : prop(self, 'SoundId'));
function playSound(self) {
	const fresh = !isPlaying(self);
	if (!fresh) self.$at = 0;
	const id = soundId(self);
	self.$paused = false;
	startPlaying(self, () => prop(self, 'PlaybackSpeed'), () => (self.$class.members.Looped !== undefined ? prop(self, 'Looped') : prop(self, 'Looping')),
		() => { changed(self, 'Playing'); changed(self, 'IsPlaying'); self.$fire('Ended', id); }, () => self.$fire('DidLoop', id, 1));
	if (fresh) { changed(self, 'Playing'); changed(self, 'IsPlaying'); self.$fire('Played', id); }
	return EMPTY;
}
function stopSound(self, paused) {
	if (!isPlaying(self) && !self.$paused) return EMPTY;
	const where = self.$at;
	stopPlaying(self);
	self.$paused = paused;
	if (paused) self.$at = where;
	changed(self, 'Playing');
	changed(self, 'IsPlaying');
	self.$fire(paused ? 'Paused' : 'Stopped', soundId(self));
	return EMPTY;
}
describe('Sound AudioPlayer AudioTextToSpeech VideoFrame VideoPlayer', {
	props: {
		IsLoaded: { type: '!Bool', get: () => true },
		IsReady: { type: '!Bool', get: () => true },
		IsPaused: { type: '!Bool', get: (self) => !isPlaying(self) },
		IsPlaying: { type: '!Bool', get: isPlaying },
		Playing: { type: 'Bool', get: isPlaying, set: (self, v) => (v ? playSound(self) : stopSound(self, true)) },
		TimePosition: { type: 'Float64', ...at },
		TimeLength: { type: '!Float64', get: lengthOf },
		PlaybackLoudness: { type: '!Float64', get: (self) => (isPlaying(self) ? 100 * prop(self, 'Volume') : 0) },
	},
	methods: {
		Play: playSound,
		Resume: playSound,
		Stop: (self) => stopSound(self, false),
		Pause: (self) => stopSound(self, true),
		LoadAsync: later(() => item('AssetFetchStatus', 'Success')),
	},
});
describe('SoundService', {
	methods: {
		PlayLocalSound(self, sound) { return playSound(need(Instance, sound, 1, 'PlayLocalSound')); },
		SetListener(self, type, ...what) { self.$listener = [type, ...what]; return EMPTY; },
		GetListener: (self) => self.$listener || [item('ListenerType', 'Camera')],
	},
});

function loadAnimation(animator, animation) {
	if (!isA(animation, 'Animation')) raise('Argument 1 missing or nil');
	const track = animator.$world.create('AnimationTrack');
	Object.assign(track.$values, { Animation: animation, Speed: 1, WeightTarget: 1, WeightCurrent: 1 });
	track.$name = animation.$name;
	track.$animator = animator;
	(animator.$tracks || (animator.$tracks = [])).push(track);
	return track;
}
const tracksOf = (animator) => list((animator.$tracks || []).filter(isPlaying));
const animatorOf = (self) => self.$children.find((c) => c.$class.name === 'Animator') || self.$world.create('Animator', self);
describe('Animator', { methods: { LoadAnimation: loadAnimation, GetPlayingAnimationTracks: tracksOf, ...quiet('StepAnimations ApplyJointVelocities') } });
describe('Humanoid AnimationController', {
	methods: { LoadAnimation: (self, animation) => loadAnimation(animatorOf(self), animation), GetPlayingAnimationTracks: (self) => tracksOf(animatorOf(self)) },
});
describe('AnimationTrack', {
	props: { IsPlaying: { get: isPlaying }, Length: { get: lengthOf }, TimePosition: at },
	methods: {
		Play(self, fade, weight, speed) {
			Object.assign(self.$values, { WeightTarget: optional(weight, 1, checkNumber, 2, 'Play'), WeightCurrent: optional(weight, 1, checkNumber, 2, 'Play'), Speed: optional(speed, 1, checkNumber, 3, 'Play') });
			self.$at = 0;
			startPlaying(self, () => prop(self, 'Speed'), () => prop(self, 'Looped'), () => { self.$fire('Stopped'); self.$fire('Ended'); }, () => self.$fire('DidLoop'));
			self.$animator.$fire('AnimationPlayed', self);
			return EMPTY;
		},
		Stop(self) { if (isPlaying(self)) { stopPlaying(self); self.$fire('Stopped'); self.$fire('Ended'); } return EMPTY; },
		AdjustSpeed(self, speed) { self.$values.Speed = optional(speed, 1, checkNumber, 1, 'AdjustSpeed'); return EMPTY; },
		AdjustWeight(self, weight) { self.$values.WeightTarget = self.$values.WeightCurrent = optional(weight, 1, checkNumber, 1, 'AdjustWeight'); return EMPTY; },
		GetMarkerReachedSignal: (self, name) => self.$signal(`Marker ${name}`),
		GetTimeOfKeyframe: () => 0,
	},
});

//==========================================================================
// Players, characters, humanoids
//==========================================================================
// part: size, joined to, by, the joint in that part, the joint in this one (the attachments of Roblox's own block figure)
const FIGURE = {
	LowerTorso: [[2, 0.4, 1], 'HumanoidRootPart', 'Root', [0, -1, 0], [0, -0.2, 0]],
	UpperTorso: [[2, 1.6, 1], 'LowerTorso', 'Waist', [0, 0.2, 0], [0, -0.8, 0]],
	Head: [[1.2, 1.2, 1.2], 'UpperTorso', 'Neck', [0, 0.8, 0], [0, -0.6, 0]],
};
for (const [side, x] of [['Left', -1], ['Right', 1]]) {
	Object.assign(FIGURE, {
		[`${side}UpperArm`]: [[1, 1.169, 1], 'UpperTorso', `${side}Shoulder`, [x, 0.563, 0], [-0.5 * x, 0.394, 0]],
		[`${side}LowerArm`]: [[1, 1.052, 1], `${side}UpperArm`, `${side}Elbow`, [0, -0.334, 0], [0, 0.259, 0]],
		[`${side}Hand`]: [[1, 0.3, 1], `${side}LowerArm`, `${side}Wrist`, [0, -0.501, 0], [0, 0.125, 0]],
		[`${side}UpperLeg`]: [[1, 1.217, 1], 'LowerTorso', `${side}Hip`, [0.5 * x, -0.2, 0], [0, 0.421, 0]],
		[`${side}LowerLeg`]: [[1, 1.193, 1], `${side}UpperLeg`, `${side}Knee`, [0, -0.401, 0], [0, 0.379, 0]],
		[`${side}Foot`]: [[1, 0.3, 1], `${side}LowerLeg`, `${side}Ankle`, [0, -0.547, 0], [0, 0.1, 0]],
	});
}
/* A block figure with fifteen parts, its joints and a Humanoid, standing with its root at `where`. */
function figure(world, name, where = new CFrame(0, 3, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)) {
	const model = world.create('Model');
	model.$name = name;
	const root = world.create('Part', model, { Size: new Vector3(2, 2, 1), CFrame: where, Transparency: 1, CanCollide: false });
	root.$name = 'HumanoidRootPart';
	const point = (p) => new CFrame(...p, 1, 0, 0, 0, 1, 0, 0, 0, 1);
	for (const [part, [size, parent, joint, c0, c1]] of Object.entries(FIGURE)) {
		const from = childNamed(model, parent);
		const made = world.create(part === 'Head' ? 'Part' : 'MeshPart', model, { Size: new Vector3(...size), CFrame: X.multiply(X.multiply(X.cframeOf(from), point(c0)), X.inverse(point(c1))) });
		made.$name = part;
		world.create('Motor6D', made, { Part0: from, Part1: made, C0: point(c0), C1: point(c1) }).$name = joint;
		for (const [inside, p] of [[from, c0], [made, c1]]) world.create('Attachment', inside, { CFrame: point(p) }).$name = `${joint}RigAttachment`;
	}
	for (const side of ['Left', 'Right']) world.create('Attachment', childNamed(model, `${side}Hand`), { CFrame: point([0, -0.15, 0]) }).$name = `${side}GripAttachment`;
	const humanoid = world.create('Humanoid', model, { RigType: item('HumanoidRigType', 'R15'), HipHeight: 2 });
	world.create('Animator', humanoid);
	model.$values.PrimaryPart = root;
	return model;
}
function setCharacter(player, model) {
	const old = player.$values.Character;
	if (old === model) return;
	if (old !== undefined) player.$fire('CharacterRemoving', old);
	store(player, 'Character', model);
	if (model === undefined) return;
	/* A body that is given sweeps the PlayerGui: only a gui with ResetOnSpawn = false stays. A Folder goes, with all that is in it (that is how the
	   far lights were lost in the real game for a day). What StarterGui put there comes again: here it simply stays. */
	const gui = childNamed(player, 'PlayerGui'), starter = player.$world.service('StarterGui').$children.map((c) => c.$name);
	for (const child of gui === undefined ? [] : [...gui.$children]) if (!(isA(child, 'LayerCollector') && prop(child, 'ResetOnSpawn') === false) && !starter.includes(child.$name)) destroy(child);
	player.$fire('CharacterAdded', model);
}
function loadCharacter(player, description) {
	const world = player.$world;
	const old = player.$values.Character;
	const spot = descendants(world.workspace).find((d) => isA(d, 'SpawnLocation') && prop(d, 'Enabled'));
	const p = spot === undefined ? new Vector3(0, 3, 0) : X.cframeOf(spot).Position;
	const model = figure(world, player.$name, new CFrame(p.X, spot === undefined ? p.Y : p.Y + prop(spot, 'Size').Y / 2 + 3, p.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1));
	const humanoid = childNamed(model, 'Humanoid');
	humanoid.$values.DisplayName = prop(player, 'DisplayName');
	if (description !== undefined) humanoid.$description = clone(description);
	if (old !== undefined) { setCharacter(player, undefined); destroy(old); }
	setParent(model, world.workspace);
	setCharacter(player, model);
	player.$fire('CharacterAppearanceLoaded', model);
	return EMPTY;
}
/*
	Somebody joins. options: name, userId, displayName, join (what GetJoinData gives), character (false: none yet).
	On the client's side the first one is the LocalPlayer.
*/
function addPlayer(world, options = {}) {
	const { userId = 1000 + ++world.serial, name = `Player${userId}` } = options;
	const players = world.service('Players');
	const player = world.create('Player');
	player.$name = fromText(name);
	Object.assign(player.$values, { UserId: userId, DisplayName: fromText(options.displayName || name), AccountAge: 100, UserIdString: String(userId) });
	player.$join = options.join === undefined ? undefined : R.toLua(options.join);
	for (const className of world.side === 'client' ? ['Backpack', 'PlayerGui', 'StarterGear', 'PlayerScripts'] : ['Backpack', 'PlayerGui', 'StarterGear']) world.create(className, player);
	if (world.side === 'client' && world.localPlayer === undefined) world.localPlayer = player;
	setParent(player, players);
	players.$fire('PlayerAdded', player);
	if (options.character !== false && prop(players, 'CharacterAutoLoads')) loadCharacter(player);
	world.scheduler.flush();
	return player;
}
function removePlayer(player) {
	const world = player.$world;
	world.service('Players').$fire('PlayerRemoving', player, item('PlayerExitReason', 'Unknown'));
	const model = player.$values.Character;
	if (model !== undefined) { setCharacter(player, undefined); destroy(model); }
	destroy(player);
	world.scheduler.flush();
}
const playersOf = (world) => world.service('Players').$children.filter((c) => c.$class.name === 'Player');
const description = later((self) => self.$world.create('HumanoidDescription'));
const modelFrom = (nth) => later((self, ...args) => { // Players:CreateHumanoidModelFrom...
	const model = figure(self.$world, 'Player');
	if (nth !== undefined && args[nth] !== undefined) childNamed(model, 'Humanoid').$description = clone(need(Instance, args[nth], 1, 'CreateHumanoidModelFromDescription'));
	return model;
});
describe('Players', {
	props: { LocalPlayer: { get: (self) => self.$world.localPlayer }, NumPlayers: { get: (self) => playersOf(self.$world).length } },
	methods: {
		GetPlayers: (self) => list(playersOf(self.$world)),
		GetPlayerByUserId: (self, id) => playersOf(self.$world).find((p) => p.$values.UserId === id),
		GetPlayerFromCharacter: (self, model) => (model === undefined ? undefined : playersOf(self.$world).find((p) => p.$values.Character === model)),
		GetNameFromUserIdAsync: later((self, id) => { const player = playersOf(self.$world).find((p) => p.$values.UserId === id); return player ? player.$name : `Player${id}`; }),
		GetUserIdFromNameAsync: later((self, name) => { const player = playersOf(self.$world).find((p) => p.$name === name); return player ? player.$values.UserId : raise('Players:GetUserIdFromNameAsync() failed: Unknown user'); }),
		GetUserThumbnailAsync: later((self, id, kind, size) => [`rbxthumb://type=Avatar${kind.Name}&id=${id}&w=${/\d+/.exec(size.Name)}&h=${/\d+/.exec(size.Name)}`, true]),
		...both({ GetHumanoidDescriptionFromUserId: description, GetHumanoidDescriptionFromOutfitId: description, CreateHumanoidModelFromDescription: modelFrom(0), CreateHumanoidModelFromUserId: modelFrom() }),
	},
});
describe('Player', {
	props: { Character: { set: setCharacter } },
	methods: {
		LoadCharacter: (self) => loadCharacter(self),
		LoadCharacterAsync: later((self) => loadCharacter(self)),
		LoadCharacterWithHumanoidDescription: (self, d) => loadCharacter(self, d),
		LoadCharacterWithHumanoidDescriptionAsync: later((self, d) => loadCharacter(self, d)),
		HasAppearanceLoaded: (self) => self.$values.Character !== undefined,
		GetJoinData: (self) => self.$join || table({}),
		GetNetworkPing: () => 0.05,
		GetMouse: (self) => self.$mouse || (self.$mouse = self.$world.create('PlayerMouse')),
		Kick(self, message) { self.$world.sent.push({ remote: fullName(self), method: 'Kick', to: self, args: [message] }); removePlayer(self); return EMPTY; },
		DistanceFromCharacter: (self, p) => { const head = self.$values.Character && childNamed(self.$values.Character, 'Head'); return head ? p.$sub(p, X.cframeOf(head).Position).Magnitude : 0; },
		RequestStreamAroundAsync: later(() => EMPTY),
		GetRoleInGroupAsync: later(() => 'Guest'),
		...quiet('Move ClearCharacterAppearance AddReplicationFocus RemoveReplicationFocus'),
	},
});

const stateItem = (name) => item('HumanoidStateType', name);
function changeState(self, state) {
	const old = self.$state || stateItem('Running');
	if (old === state) return;
	self.$state = state;
	self.$fire('StateChanged', old, state);
}
describe('Humanoid', {
	props: {
		Health: {
			get: (self) => (self.$values.Health === undefined ? prop(self, 'MaxHealth') : self.$values.Health),
			set(self, v) {
				const old = prop(self, 'Health');
				const now = Math.max(0, Math.min(prop(self, 'MaxHealth'), v));
				if (now === old || self.$gone) return; // the dead stay dead
				self.$values.Health = now;
				if (now === 0) self.$gone = true;
				changed(self, 'Health');
				self.$fire('HealthChanged', now);
				if (now === 0) { changeState(self, stateItem('Dead')); self.$fire('Died'); }
			},
		},
		MaxHealth: { set(self, v) { const health = prop(self, 'Health'); if (store(self, 'MaxHealth', Math.max(0, v))) self.$values.Health = Math.min(health, prop(self, 'MaxHealth')); } },
		RootPart: { get: (self) => (self.$parent === null ? undefined : childNamed(self.$parent, 'HumanoidRootPart')) },
		SeatPart: { get: () => undefined },
	},
	methods: {
		TakeDamage(self, amount) {
			amount = checkNumber(amount, 1, 'TakeDamage');
			const safe = self.$parent !== null && self.$parent.$children.some((c) => c.$class.name === 'ForceField');
			if (!safe) write(self, self.$class.members.Health, prop(self, 'Health') - amount);
			return EMPTY;
		},
		GetState: (self) => self.$state || stateItem('Running'),
		ChangeState(self, state) { changeState(self, X.toEnumItem('HumanoidStateType', state) || stateItem('None')); return EMPTY; },
		SetStateEnabled(self, state, on) { (self.$states || (self.$states = new Map())).set(state, on); return EMPTY; },
		GetStateEnabled: (self, state) => !(self.$states && self.$states.get(state) === false),
		Move(self, direction) { store(self, 'MoveDirection', need(Vector3, direction, 1, 'Move')); return EMPTY; },
		MoveTo(self, p) { store(self, 'WalkToPoint', need(Vector3, p, 1, 'MoveTo')); return EMPTY; }, // nobody walks here: there is no physics
		...both({
			GetAppliedDescription: (self) => (self.$description === undefined ? self.$world.create('HumanoidDescription') : clone(self.$description)),
			ApplyDescription: later((self, d) => { self.$description = clone(need(Instance, d, 1, 'ApplyDescription')); return EMPTY; }),
		}),
		AddAccessory(self, accessory) { if (self.$parent !== null) setParent(accessory, self.$parent); return EMPTY; },
		GetAccessories: (self) => list(self.$parent === null ? [] : self.$parent.$children.filter((c) => isA(c, 'Accoutrement'))),
		EquipTool(self, tool) { if (self.$parent !== null) setParent(tool, self.$parent); return EMPTY; },
	},
});

//==========================================================================
// Remotes and bindables: what is sent comes back inside the same place, and is noted in world.sent
//==========================================================================
const onlyFrom = (self, side, name) => { if (self.$world.side !== side) raise(`${name} can only be called from the ${side}`); };
const note = (self, method, to, args) => self.$world.sent.push({ remote: fullName(self), method, to, args, time: self.$world.scheduler.now });
const aPlayer = (p, name) => (isA(p, 'Player') ? p : raise(`${name}: player argument must be a Player object`));
describe('RemoteEvent UnreliableRemoteEvent', {
	methods: {
		FireServer(self, ...args) {
			onlyFrom(self, 'client', 'FireServer');
			args = args.map((v) => carry(v));
			note(self, 'FireServer', 'server', args);
			self.$fire('OnServerEvent', self.$world.localPlayer, ...args);
			return EMPTY;
		},
		FireClient(self, player, ...args) {
			onlyFrom(self, 'server', 'FireClient');
			args = args.map((v) => carry(v));
			note(self, 'FireClient', aPlayer(player, 'FireClient'), args);
			self.$fire('OnClientEvent', ...args);
			return EMPTY;
		},
		FireAllClients(self, ...args) {
			onlyFrom(self, 'server', 'FireAllClients');
			args = args.map((v) => carry(v));
			note(self, 'FireAllClients', 'all', args);
			self.$fire('OnClientEvent', ...args);
			return EMPTY;
		},
	},
});
/* calls the callback, waiting for somebody to set it, as the engine does */
function* invoke(self, key, args, functions) {
	while (self.$values[key] === undefined) yield* pause(self.$world, 0);
	const f = self.$values[key];
	const r = f(...args);
	return R.spread(f.$g ? yield* r : r).map((v) => carry(v, functions));
}
describe('RemoteFunction', {
	methods: {
		* InvokeServer(self, ...args) {
			onlyFrom(self, 'client', 'InvokeServer');
			args = args.map((v) => carry(v));
			note(self, 'InvokeServer', 'server', args);
			return yield* invoke(self, 'OnServerInvoke', [self.$world.localPlayer, ...args], false);
		},
		* InvokeClient(self, player, ...args) {
			onlyFrom(self, 'server', 'InvokeClient');
			args = args.map((v) => carry(v));
			note(self, 'InvokeClient', aPlayer(player, 'InvokeClient'), args);
			return yield* invoke(self, 'OnClientInvoke', args, false);
		},
	},
});
describe('BindableEvent', { methods: { Fire(self, ...args) { self.$fire('Event', ...args.map((v) => carry(v, true))); return EMPTY; } } });
describe('BindableFunction', { methods: { * Invoke(self, ...args) { return yield* invoke(self, 'OnInvoke', args.map((v) => carry(v, true)), true); } } });

//==========================================================================
// Data stores, in memory: world.stores holds what was saved
//==========================================================================
function storable(v, seen = []) {
	if (v === undefined || typeof v === 'boolean' || typeof v === 'string') return v;
	if (typeof v === 'number') return v === v && Math.abs(v) !== Infinity ? v : raise('104: Cannot store Infinity or NaN in data store.');
	if (!(v instanceof LuaTable)) return raise(`104: Cannot store ${typeOf(v)} in data store. Data stores can only accept valid UTF-8 characters.`);
	if (seen.includes(v)) raise('104: Cannot store Dictionary in data store. tables cannot be cyclic.');
	const inside = [...seen, v];
	const others = v.rec !== null ? Object.entries(v.rec) : [...(v.map || EMPTY)];
	if (v.arr.length > 0 && others.length === 0) return new LuaTable(v.arr.map((x) => storable(x, inside)), null);
	const out = new LuaTable([], null);
	v.arr.forEach((x, k) => R.rawset(out, String(k + 1), storable(x, inside)));
	for (const [k, x] of others) R.rawset(out, typeof k === 'string' || typeof k === 'number' ? tostring(k) : raise(`104: Cannot store ${typeOf(k)} in data store.`), storable(x, inside));
	return out;
}
function keyIn(self, key) {
	key = checkString(key, 1, 'key');
	if (key === '') raise("101: Key name can't be empty.");
	return key.length <= 50 ? key : raise('102: Key name exceeds the 50 character limit.');
}
function openStore(self, className, name, scope) {
	checkString(name, 1, 'GetDataStore');
	if (name === '') raise("DataStore name can't be empty string");
	const id = `${className}/${toText(name)}/${toText(optional(scope, 'global', checkString, 2, 'GetDataStore'))}`;
	const world = self.$world;
	if (!world.stores.has(id)) world.stores.set(id, new Map());
	const made = world.create(className);
	made.$name = name;
	made.$store = world.stores.get(id);
	return made;
}
function keep(self, key, value, userIds) {
	const { scheduler, epoch } = self.$world;
	const now = Math.floor((epoch + scheduler.now) * 1000);
	const old = self.$store.get(key);
	const entry = { value, version: `${String((old ? old.serial : 0) + 1).padStart(16, '0')}.0000000001`, serial: (old ? old.serial : 0) + 1, created: old ? old.created : now, updated: now, userIds };
	self.$store.set(key, entry);
	return entry;
}
function keyInfo(self, entry) {
	const info = self.$world.create('DataStoreKeyInfo');
	Object.assign(info.$values, { CreatedTime: entry.created, UpdatedTime: entry.updated, Version: entry.version });
	info.$userIds = entry.userIds;
	return info;
}
const ordered = (self, v) => (self.$class.name === 'OrderedDataStore' && !(Number.isInteger(v)) ? raise(`104: Cannot store ${typeOf(v)} in data store. Data stores can only accept valid integers.`) : v);
describe('DataStoreService', {
	methods: {
		GetDataStore: (self, name, scope) => openStore(self, 'DataStore', name, scope),
		GetGlobalDataStore: (self) => openStore(self, 'DataStore', 'global'),
		GetOrderedDataStore: (self, name, scope) => openStore(self, 'OrderedDataStore', name, scope),
		GetRequestBudgetForRequestType: () => 100,
	},
});
describe('GlobalDataStore', {
	methods: {
		GetAsync: later((self, key) => {
			const entry = self.$store.get(keyIn(self, key));
			return entry === undefined ? [undefined, undefined] : [storable(entry.value), keyInfo(self, entry)];
		}),
		SetAsync: later((self, key, value, userIds) => keep(self, keyIn(self, key), ordered(self, storable(value === undefined ? raise('103: Cannot store nil in data store.') : value)), userIds).version),
		UpdateAsync: later((self, key, change) => {
			const entry = self.$store.get(keyIn(self, key));
			const [value, userIds] = R.spread(call(checkFunction(change, 2, 'UpdateAsync'), entry && storable(entry.value), entry && keyInfo(self, entry)));
			if (value === undefined) return [undefined, undefined]; // the function said no
			const kept = keep(self, key, ordered(self, storable(value)), userIds);
			return [storable(kept.value), keyInfo(self, kept)];
		}),
		IncrementAsync: later((self, key, delta, userIds) => {
			const entry = self.$store.get(keyIn(self, key));
			const sum = (entry === undefined ? 0 : entry.value) + optional(delta, 1, checkInteger, 2, 'IncrementAsync');
			return keep(self, key, sum, userIds).value;
		}),
		RemoveAsync: later((self, key) => {
			const entry = self.$store.get(keyIn(self, key));
			self.$store.delete(key);
			return entry === undefined ? [undefined, undefined] : [entry.value, keyInfo(self, entry)];
		}),
	},
});
describe('OrderedDataStore', {
	methods: {
		GetSortedAsync: later((self, ascending, size, low, high) => {
			size = checkInteger(size, 2, 'GetSortedAsync');
			if (size < 1 || size > 100) raise('PageSize must be within a predefined range');
			const rows = [...self.$store].map(([key, entry]) => ({ key, value: entry.value })).filter((r) => (low === undefined || r.value >= low) && (high === undefined || r.value <= high));
			rows.sort((a, b) => (truthy(ascending) ? a.value - b.value : b.value - a.value));
			const pages = self.$world.create('DataStorePages');
			pages.$rows = rows;
			pages.$size = size;
			pages.$page = 0;
			return pages;
		}),
	},
});
describe('Pages', {
	props: { IsFinished: { get: (self) => (self.$page + 1) * self.$size >= self.$rows.length } },
	methods: {
		GetCurrentPage: (self) => list(self.$rows.slice(self.$page * self.$size, (self.$page + 1) * self.$size).map((r) => table(r))),
		AdvanceToNextPageAsync: later((self) => { if (prop(self, 'IsFinished')) raise('No pages to advance to'); self.$page++; return EMPTY; }),
	},
});
describe('DataStoreKeyInfo', { methods: { GetUserIds: (self) => self.$userIds || table([]), GetMetadata: () => table({}) } });

//==========================================================================
// Tags, time limits, JSON
//==========================================================================
const tagName = (v, fname) => checkString(v, 1, fname);
describe('CollectionService', {
	methods: {
		GetTagged: (self, tag) => list([...self.$world.tag(tagName(tag, 'GetTagged')).all].filter((d) => isInside(d, self.$world.game))),
		AddTag: (self, d, tag) => d.$index('AddTag')(d, tag),
		RemoveTag: (self, d, tag) => d.$index('RemoveTag')(d, tag),
		HasTag: (self, d, tag) => d.$index('HasTag')(d, tag),
		GetTags: (self, d) => d.$index('GetTags')(d),
		GetAllTags: (self) => list([...self.$world.tags].filter(([, of]) => of.all.size > 0).map(([tag]) => tag)),
		GetInstanceAddedSignal: (self, tag) => self.$world.tag(tagName(tag, 'GetInstanceAddedSignal')).added,
		GetInstanceRemovedSignal: (self, tag) => self.$world.tag(tagName(tag, 'GetInstanceRemovedSignal')).removed,
	},
});
describe('Debris', {
	methods: { AddItem(self, d, seconds) { if (d !== undefined) by(self.$world, optional(seconds, 10, checkNumber, 2, 'AddItem'), () => destroy(d)); return EMPTY; } },
});

function toJSON(v, seen = []) { // Luau to what JSON.stringify takes
	if (typeof v === 'string') return toText(v);
	if (v === undefined || typeof v === 'number' || typeof v === 'boolean') return v === undefined ? null : v;
	if (!(v instanceof LuaTable)) return null;
	if (seen.includes(v)) raise("Can't convert to JSON: tables cannot be cyclic");
	const others = v.rec !== null ? Object.entries(v.rec).filter(([, x]) => x !== undefined) : [...(v.map || EMPTY)];
	if (v.arr.length > 0 || others.length === 0) return v.arr.map((x) => toJSON(x, [...seen, v]));
	const out = {};
	for (const [k, x] of others) out[toText(tostring(k))] = toJSON(x, [...seen, v]);
	return out;
}
describe('HttpService', {
	methods: {
		JSONEncode: (self, v) => fromText(JSON.stringify(toJSON(v))),
		JSONDecode(self, text) {
			let v;
			try { v = JSON.parse(toText(checkString(text, 1, 'JSONDecode'))); } catch { raise("Can't parse JSON"); }
			return R.toLua(v);
		},
		GenerateGUID(self, wrap) {
			const hex = [0, 0, 0, 0].map(() => self.$world.random.next().toString(16).padStart(8, '0')).join('').toUpperCase();
			const id = `${hex.slice(0, 8)}-${hex.slice(8, 12)}-4${hex.slice(13, 16)}-A${hex.slice(17, 20)}-${hex.slice(20)}`;
			return wrap === undefined || truthy(wrap) ? `{${id}}` : id;
		},
		UrlEncode: (self, text) => fromText(encodeURIComponent(toText(checkString(text, 1, 'UrlEncode'))).replace(/[!'()*]/g, (c) => `%${c.charCodeAt(0).toString(16).toUpperCase()}`)),
		GetAsync: offline('HttpService:GetAsync'), PostAsync: offline('HttpService:PostAsync'), RequestAsync: offline('HttpService:RequestAsync'),
	},
});
describe('GroupService', { methods: { GetGroupInfoAsync: offline('GroupService:GetGroupInfoAsync'), GetGroupsAsync: later(() => table([])) } });
describe('MarketplaceService', { methods: { GetProductInfo: offline('MarketplaceService:GetProductInfo'), GetProductInfoAsync: offline('MarketplaceService:GetProductInfoAsync') } });

//==========================================================================
// The keyboard, the mouse and the screen
//==========================================================================
const inputItem = (v) => (typeof v === 'string' ? item('KeyCode', v) || item('UserInputType', v) || raise(`no key or button is called ${v}`) : v);
/*
	A key, a button or the mouse as the player would use it: state 'Begin', 'Change' or 'End', what 'W', 'MouseButton1'...
	The bound actions come first, the one of the highest priority before the others; what one of them takes is "processed".
*/
function input(world, state, what, { position = V0, delta = V0, processed = false } = {}) {
	const key = inputItem(what), service = world.service('UserInputService'), isKey = key.EnumType.$name === 'KeyCode';
	const object = world.create('InputObject');
	const type = !isKey ? key : item('UserInputType', /^(Button|DPad|Thumb)/.test(key.Name) ? 'Gamepad1' : 'Keyboard');
	Object.assign(object.$values, { KeyCode: isKey ? key : item('KeyCode', 'Unknown'), UserInputType: type, UserInputState: item('UserInputState', state), Position: position, Delta: delta });
	if (state === 'Begin') world.keys.add(key); else if (state === 'End') world.keys.delete(key);
	if (world.lastInput !== type) { world.lastInput = type; service.$fire('LastInputTypeChanged', type); }
	const actions = (world.service('ContextActionService').$actions || []).filter((a) => a.inputs.includes(key) || a.inputs.includes(type));
	for (const action of processed ? EMPTY : actions) {
		let answer;
		world.scheduler.resume(new Thread(function* act() {
			const r = action.fn(action.name, prop(object, 'UserInputState'), object);
			answer = first(action.fn.$g ? yield* r : r);
			return EMPTY;
		}), []);
		if (answer === undefined || answer.Name !== 'Pass') { processed = true; break; }
	}
	service.$fire({ Begin: 'InputBegan', Change: 'InputChanged', End: 'InputEnded' }[state], object, processed);
	world.scheduler.flush();
	return object;
}
describe('UserInputService', {
	props: {
		KeyboardEnabled: { get: () => true }, MouseEnabled: { get: () => true }, TouchEnabled: { get: () => false }, GamepadEnabled: { get: () => false },
	},
	methods: {
		IsKeyDown: (self, key) => self.$world.keys.has(X.toEnumItem('KeyCode', key)),
		IsMouseButtonPressed: (self, button) => self.$world.keys.has(X.toEnumItem('UserInputType', button)),
		GetKeysPressed: (self) => list([...self.$world.keys].filter((k) => k.EnumType.$name === 'KeyCode').map((k) => { const o = self.$world.create('InputObject'); o.$values.KeyCode = k; return o; })),
		GetFocusedTextBox: (self) => self.$world.focus,
		GetLastInputType: (self) => self.$world.lastInput || item('UserInputType', 'Keyboard'),
		GetMouseLocation: (self) => self.$world.mouse || new Vector2(self.$world.viewport.X / 2, self.$world.viewport.Y / 2),
		GetMouseDelta: () => new Vector2(0, 0),
		GetConnectedGamepads: () => list([]),
		GetNavigationGamepads: () => list([]),
		GetImageForKeyCode: () => '',
		GetStringForKeyCode(self, key) { const k = X.toEnumItem('KeyCode', key); return k !== undefined && k.Value > 32 && k.Value < 127 ? String.fromCharCode(k.Value).toUpperCase() : ''; },
		GamepadSupports: () => false,
		IsGamepadButtonDown: () => false,
	},
});
function bind(self, name, fn, priority, inputs) {
	const actions = (self.$actions || []).filter((a) => a.name !== name);
	actions.push({ name: checkString(name, 1, 'BindAction'), fn: checkFunction(fn, 2, 'BindAction'), priority, serial: ++self.$world.serial, inputs });
	self.$actions = actions.sort((a, b) => b.priority - a.priority || b.serial - a.serial);
	return EMPTY;
}
const actionInfo = (a) => table({ inputTypes: list(a.inputs), priorityLevel: a.priority, stackOrder: a.serial, createTouchButton: false });
describe('ContextActionService', {
	methods: {
		BindAction: (self, name, fn, touch, ...inputs) => bind(self, name, fn, 2000, inputs),
		BindActionAtPriority: (self, name, fn, touch, priority, ...inputs) => bind(self, name, fn, checkNumber(priority, 4, 'BindActionAtPriority'), inputs),
		UnbindAction(self, name) { self.$actions = (self.$actions || []).filter((a) => a.name !== name); return EMPTY; },
		UnbindAllActions(self) { self.$actions = []; return EMPTY; },
		GetBoundActionInfo(self, name) { const a = (self.$actions || []).find((one) => one.name === name); return a === undefined ? table({}) : actionInfo(a); },
		GetAllBoundActionInfo: (self) => table(new Map((self.$actions || []).map((a) => [a.name, actionInfo(a)]))),
		...quiet('SetTitle SetImage SetDescription SetPosition'),
	},
});
/* A click on a button, whether it could be seen or not. */
function click(button) {
	const object = input(button.$world, 'Begin', 'MouseButton1', { processed: true });
	const [x, y] = X.onPage(button);
	button.$fire('MouseButton1Down', x, y);
	button.$fire('MouseButton1Up', x, y);
	button.$fire('MouseButton1Click');
	button.$fire('Activated', object, 1);
	input(button.$world, 'End', 'MouseButton1', { processed: true });
}
describe('TextBox', {
	methods: {
		CaptureFocus(self) { const world = self.$world; if (world.focus !== self) { world.focus = self; self.$fire('Focused'); world.service('UserInputService').$fire('TextBoxFocused', self); } return EMPTY; },
		ReleaseFocus(self, entered) { const world = self.$world; if (world.focus === self) { world.focus = undefined; self.$fire('FocusLost', truthy(entered)); world.service('UserInputService').$fire('TextBoxFocusReleased', self); } return EMPTY; },
		IsFocused: (self) => self.$world.focus === self,
	},
});
describe('GuiService', { methods: { GetGuiInset: () => [new Vector2(0, 58), new Vector2(0, 0)], IsTenFootInterface: () => false } });
describe('StarterGui', {
	methods: {
		SetCoreGuiEnabled(self, type, on) {
			const of = self.$core || (self.$core = new Map());
			type = X.toEnumItem('CoreGuiType', type) || raise('Argument 1 missing or nil');
			for (const one of type.Name === 'All' ? type.EnumType.$items : [type]) of.set(one, truthy(on));
			return EMPTY;
		},
		GetCoreGuiEnabled: (self, type) => !(self.$core && self.$core.get(X.toEnumItem('CoreGuiType', type)) === false),
		SetCore(self, name, v) { (self.$set || (self.$set = new Map())).set(name, v); return EMPTY; },
		GetCore: (self, name) => self.$set && self.$set.get(name),
	},
});

/* How wide and high a text is, more or less: half its size for every letter, and lines broken at spaces. */
function textSize(text, size, width = Infinity) {
	const wide = (s) => [...toText(s)].reduce((sum, c) => sum + (c === ' ' || 'il.,;:\'!|'.includes(c) ? 0.27 : 'mwMW'.includes(c) ? 0.8 : 0.5), 0) * size;
	let most = 0, lines = 0;
	for (const line of text.split('\n')) {
		let now = 0;
		lines++;
		for (const word of line.split(/(?<= )/)) {
			const w = wide(word);
			if (now > 0 && now + w > width) { lines++; now = 0; }
			now += w;
			most = Math.max(most, now);
		}
	}
	return new Vector2(Math.ceil(most), Math.ceil(lines * size));
}
describe('TextService', {
	methods: {
		GetTextSize: (self, text, size, font, frame) => textSize(checkString(text, 1, 'GetTextSize'), checkNumber(size, 2, 'GetTextSize'), need(Vector2, frame, 4, 'GetTextSize').X),
		GetTextBoundsAsync: later((self, ask) => textSize(prop(ask, 'Text'), prop(ask, 'Size'), prop(ask, 'Width') || Infinity)),
	},
});
describe('TextLabel TextButton TextBox', {
	props: {
		TextBounds: { get: (self) => textSize(prop(self, 'Text'), prop(self, 'TextSize'), prop(self, 'TextWrapped') ? X.onPage(self)[2] : Infinity) },
		TextFits: { get: () => true },
		ContentText: { get: (self) => (prop(self, 'RichText') ? prop(self, 'Text').replace(/<[^>]*>/g, '') : prop(self, 'Text')) },
	},
});

//==========================================================================
// The ground, ways, groups that pass through each other
//==========================================================================
const castWith = (name, shape) => (self, origin, direction, params) => {
	const { raycast } = self.$world.hooks;
	need(Vector3, origin, 1, name);
	need(Vector3, direction, 2, name);
	return raycast === null ? undefined : raycast(origin, direction, params, shape);
};
const overlap = (kind, name) => (self, where, size, params) => {
	const f = self.$world.hooks.overlap;
	return list(f === null ? [] : f(kind, where, size, params));
};
describe('WorldRoot', {
	methods: {
		Raycast: castWith('Raycast'),
		Spherecast: (self, origin, radius, direction, params) => castWith('Spherecast', { radius: checkNumber(radius, 2, 'Spherecast') })(self, origin, direction, params),
		Blockcast: (self, cframe, size, direction, params) => castWith('Blockcast', { cframe, size })(self, need(CFrame, cframe, 1, 'Blockcast').Position, direction, params),
		Shapecast: (self, part, direction, params) => castWith('Shapecast', { cframe: X.cframeOf(part), size: prop(part, 'Size'), part })(self, X.cframeOf(part).Position, direction, params),
		GetPartBoundsInBox: overlap('box', 'GetPartBoundsInBox'),
		GetPartBoundsInRadius: overlap('ball', 'GetPartBoundsInRadius'),
		GetPartsInPart: (self, part, params) => overlap('part')(self, part, undefined, params),
		BulkMoveTo(self, parts, places) { parts.arr.forEach((part, k) => X.putAt(part, need(CFrame, places.arr[k], 2, 'BulkMoveTo'))); return EMPTY; },
		ArePartsTouchingOthers: () => false,
	},
});
describe('Workspace', {
	props: {
		CurrentCamera: { get: (self) => self.$camera, set: (self, v) => { self.$camera = v; changed(self, 'CurrentCamera'); } },
		Terrain: { get: (self) => self.$terrain },
		DistributedGameTime: { get: (self) => self.$world.scheduler.now },
	},
	methods: { GetServerTimeNow: (self) => self.$world.epoch + self.$world.scheduler.now, GetRealPhysicsFPS: () => 60 },
	init(self) {
		self.$camera = self.$world.create('Camera', self, { CFrame: new CFrame(0, 20, 20, 1, 0, 0, 0, 1, 0, 0, 0, 1) });
		self.$terrain = self.$world.create('Terrain', self);
	},
});
describe('Terrain', {
	methods: {
		SetMaterialColor(self, material, color) { (self.$colors || (self.$colors = new Map())).set(material, color); return EMPTY; },
		GetMaterialColor: (self, material) => (self.$colors && self.$colors.get(material)) || new Color3(0.5, 0.5, 0.5),
		ReadVoxels(self, region, resolution) { // air everywhere
			const { Size: s } = region;
			const grid = (v) => { const [x, y, z] = [s.X, s.Y, s.Z].map((k) => Math.max(1, Math.round(k / resolution))); const t = list(Array.from({ length: x }, () => list(Array.from({ length: y }, () => list(new Array(z).fill(v)))))); R.rawset(t, 'Size', new Vector3(x, y, z)); return t; };
			return [grid(item('Material', 'Air')), grid(0)];
		},
		...quiet('FillBall FillBlock FillCylinder FillRegion FillWedge WriteVoxels ReplaceMaterial Clear'),
	},
});
describe('PathfindingService', {
	methods: {
		CreatePath(self, params) { const path = self.$world.create('Path'); path.$params = params; return path; },
	},
});
describe('Path', {
	methods: {
		ComputeAsync: later((self, from, to) => {
			const { path } = self.$world.hooks;
			const points = path === null ? [need(Vector3, from, 1, 'ComputeAsync'), need(Vector3, to, 2, 'ComputeAsync')] : path(from, to, self.$params); // straight on, through everything
			self.$points = points || [];
			store(self, 'Status', item('PathStatus', points ? 'Success' : 'NoPath'));
			return EMPTY;
		}),
		GetWaypoints: (self) => list((self.$points || []).map((p) => new X.PathWaypoint(p, item('PathWaypointAction', 'Walk'), ''))),
		CheckOcclusionAsync: later(() => -1),
	},
});
const pair = (a, b) => [a, b].sort().join('\0');
const groups = {
	RegisterCollisionGroup(self, name) { self.$world.groups.add(checkString(name, 1, 'RegisterCollisionGroup')); return EMPTY; },
	UnregisterCollisionGroup(self, name) { self.$world.groups.delete(name); return EMPTY; },
	IsCollisionGroupRegistered: (self, name) => self.$world.groups.has(name),
	GetRegisteredCollisionGroups: (self) => list([...self.$world.groups].map((name) => table({ name, mask: -1 }))),
	CollisionGroupSetCollidable(self, a, b, on) {
		for (const name of [a, b]) if (!self.$world.groups.has(name)) raise(`Collision group "${name}" is not registered`);
		if (truthy(on)) self.$world.apart.delete(pair(a, b)); else self.$world.apart.add(pair(a, b));
		return EMPTY;
	},
	CollisionGroupsAreCollidable: (self, a, b) => !self.$world.apart.has(pair(a, b)),
	GetMaxCollisionGroups: () => 32,
};
describe('PhysicsService', { methods: groups });

const twoDigits = (v) => String(Math.floor(v)).padStart(2, '0');
describe('Lighting', {
	props: {
		TimeOfDay: {
			get(self) { const t = prop(self, 'ClockTime'); return [t, (t * 60) % 60, Math.round((t * 3600) % 60) % 60].map(twoDigits).join(':'); },
			set(self, v) { const [h, m, s] = v.split(':').map(Number); write(self, self.$class.members.ClockTime, (h + (m || 0) / 60 + (s || 0) / 3600) % 24); changed(self, 'TimeOfDay'); },
		},
	},
	methods: {
		GetMinutesAfterMidnight: (self) => prop(self, 'ClockTime') * 60,
		SetMinutesAfterMidnight(self, minutes) { write(self, self.$class.members.ClockTime, (((checkNumber(minutes, 1, 'SetMinutesAfterMidnight') / 60) % 24) + 24) % 24); return EMPTY; },
		GetSunDirection(self) { const a = (prop(self, 'ClockTime') / 24) * 2 * Math.PI; return new Vector3(Math.sin(a), -Math.cos(a), 0); }, // of a sky without a latitude
	},
});

//==========================================================================
// The rest
//==========================================================================
describe('ProximityPrompt', {
	methods: {
		InputHoldBegin(self) { holdPrompt(self, self.$world.localPlayer); return EMPTY; },
		InputHoldEnd(self) { releasePrompt(self, self.$world.localPlayer); return EMPTY; },
	},
});
function firePrompt(prompt, name, player) {
	prompt.$fire(name, player);
	prompt.$world.service('ProximityPromptService').$fire(name.startsWith('Trigger') ? name.replace('Trigger', 'PromptTrigger') : name, prompt, player);
}
function holdPrompt(prompt, player) { // a finger on the button of a prompt; after its HoldDuration it goes off
	if (prompt.$held || !prop(prompt, 'Enabled')) return;
	prompt.$held = {};
	const { $held: held } = prompt;
	const seconds = prop(prompt, 'HoldDuration');
	if (seconds > 0) {
		firePrompt(prompt, 'PromptButtonHoldBegan', player);
		by(prompt.$world, seconds, () => { if (prompt.$held === held) { held.done = true; firePrompt(prompt, 'Triggered', player); } });
	} else { held.done = true; firePrompt(prompt, 'Triggered', player); }
}
function releasePrompt(prompt, player) {
	if (!prompt.$held) return;
	const { done } = prompt.$held;
	prompt.$held = null;
	if (prop(prompt, 'HoldDuration') > 0) firePrompt(prompt, 'PromptButtonHoldEnded', player);
	if (done) firePrompt(prompt, 'TriggerEnded', player);
}

const contentOf = (v) => {
	if (typeof v === 'string') return v;
	const m = isA(v, 'Instance') && ['SoundId', 'Image', 'MeshId', 'Texture', 'TextureId', 'AnimationId', 'ColorMap'].find((k) => v.$class.members[k] !== undefined);
	return m ? prop(v, m) : '';
};
describe('ContentProvider', {
	methods: {
		PreloadAsync: later((self, what, callback) => {
			for (const v of R.checkTable(what, 1, 'PreloadAsync').arr) if (callback !== undefined) self.$world.scheduler.spawn(callback, [contentOf(v), item('AssetFetchStatus', 'Success')]);
			return EMPTY;
		}),
		GetAssetFetchStatus: () => item('AssetFetchStatus', 'Success'),
	},
});
const meshPart = later((self, mesh) => { const part = self.$world.create('MeshPart'); part.$values.MeshId = typeof mesh === 'string' ? mesh : tostring(mesh); return part; });
describe('AssetService InsertService', { methods: { CreateMeshPartAsync: meshPart } });
describe('InsertService', { methods: Object.fromEntries(['LoadAsset', 'LoadAssetVersion', 'GetLatestAssetVersionAsync', 'GetFreeModelsAsync', 'GetFreeDecalsAsync'].map((name) => [name, offline(`InsertService:${name}`)])) });
describe('AssetService', { methods: { LoadAssetAsync: offline('AssetService:LoadAssetAsync') } });
describe('TeleportService', {
	methods: {
		TeleportAsync: later((self, placeId, players, options) => {
			onlyFrom(self, 'server', 'TeleportAsync');
			self.$world.sent.push({ remote: 'TeleportService', method: 'TeleportAsync', to: players.arr.slice(), args: [placeId, options], time: self.$world.scheduler.now });
			return self.$world.create('TeleportAsyncResult');
		}),
		GetArrivingTeleportGui: (self) => self.$world.arrivingGui,
		GetLocalPlayerTeleportData: (self) => { const player = self.$world.localPlayer; return player && player.$join && R.get(player.$join, 'TeleportData'); },
		SetTeleportGui(self, gui) { self.$gui = gui; return EMPTY; },
	},
});
describe('TeleportOptions', { methods: { SetTeleportData(self, v) { self.$data = carry(v); return EMPTY; }, GetTeleportData: (self) => self.$data } });
describe('Selection', { methods: { Get: (self) => list(self.$chosen || []), Set(self, v) { self.$chosen = v.arr.slice(); self.$fire('SelectionChanged'); return EMPTY; } } });

// these only show or sound: there is nothing to see here
describe('ParticleEmitter', { methods: quiet('Emit Clear FastForward') });
describe('Trail', { methods: quiet('Clear') });
describe('HapticEffect', { methods: quiet('Play Stop SetWaveformKeys') });
describe('ReplicatedFirst', { methods: quiet('RemoveDefaultLoadingScreen') });
describe('ChangeHistoryService', { methods: { TryBeginRecording: () => 'recording', IsRecordingInProgress: () => false, ...quiet('SetWaypoint ResetWaypoints SetEnabled FinishRecording') } });
describe('ViewportFrame', { methods: {} });

/* What one world needs of all this; roblox.js calls it. */
function prepare(world) {
	Object.assign(world, { tweens: new Set(), tweened: new Map(), playing: new Map(), stores: new Map(), keys: new Set(), groups: new Set(['Default']), apart: new Set(), focus: undefined, localPlayer: undefined });
	world.steppers.push((dt) => { for (const tween of [...world.tweens]) if (world.tweens.has(tween)) stepTween(tween, dt); });
	world.steppers.push((dt) => { for (const [self, go] of [...world.playing]) if (world.playing.get(self) === go) go(dt); });
}

module.exports = { prepare, addPlayer, removePlayer, figure, setCharacter, loadCharacter, input, click, holdPrompt, releasePrompt, carry, ease, textSize };

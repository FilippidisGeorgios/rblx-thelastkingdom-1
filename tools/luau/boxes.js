'use strict';
/*
	boxes.js - something for rays to meet, for whoever wants it: open('world', { boxes: true }).

	Every part is its box, a ball is a ball; meshes, wedges, cylinders and unions are boxes too, and the terrain is not there.
	As in the engine, a part that a cast begins inside of is not met, and what only touches does not overlap.
*/
const X = require('./roblox.js');
const { prop, cframeOf, vectorToObject, pointToObject, pointToWorld, vectorToWorld, Vector3 } = X;

const axes = (v) => [v.X, v.Y, v.Z];
const half = (size) => axes(size).map((v) => v / 2);
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const clamp = (p, h) => p.map((v, k) => Math.max(-h[k], Math.min(h[k], v)));
const ballOf = (part) => (part.$class.members.Shape !== undefined && prop(part, 'Shape').Name === 'Ball' ? Math.min(...half(prop(part, 'Size'))) : 0); // its radius
const AXES = [[1, 0, 0], [0, 1, 0], [0, 0, 1]], STILL = [0, 0, 0];

/*
	The middle and the reach of every part of the workspace, side by side in one array of numbers. Every question runs down all
	of it first, which costs less than a tenth of a millisecond for the 11,000 parts of the lobby.
*/
class Places {
	constructor(world) {
		this.world = world;
		this.list = [];
		this.index = new Map();
		this.numbers = new Float64Array(4096); // four for a part: x, y, z, reach
	}

	add(part) {
		if (part.$class.name === 'Terrain') return;
		const i = this.list.push(part) - 1;
		this.index.set(part, i);
		if (4 * i === this.numbers.length) { const more = new Float64Array(8 * i); more.set(this.numbers); this.numbers = more; }
		this.note(part, i);
	}

	remove(part) { // the last one takes its place
		const i = this.index.get(part);
		if (i === undefined) return;
		const last = this.list.pop(), end = 4 * this.list.length;
		this.index.delete(part);
		if (last === part) return;
		this.list[i] = last;
		this.index.set(last, i);
		this.numbers.copyWithin(4 * i, end, end + 4);
	}

	moved(part) { const i = this.index.get(part); if (i !== undefined) this.note(part, i); }

	note(part, i) {
		const at = cframeOf(part), size = prop(part, 'Size');
		this.numbers.set([at.X, at.Y, at.Z, Math.hypot(size.X, size.Y, size.Z) / 2 + 0.001], 4 * i);
	}

	/* every part that may come within `width` of the way from o */
	near([ox, oy, oz], [wx, wy, wz], width) {
		if (this.world.hooks.partCFrame !== null) this.list.forEach(this.note, this); // then only a test knows where they are
		const { list, numbers } = this, found = [], long = wx * wx + wy * wy + wz * wz;
		for (let i = 0, k = 0; i < list.length; i++, k += 4) {
			const x = numbers[k] - ox, y = numbers[k + 1] - oy, z = numbers[k + 2] - oz, reach = numbers[k + 3] + width;
			const t = long === 0 ? 0 : Math.max(0, Math.min(1, (x * wx + y * wy + z * wz) / long));
			const a = x - wx * t, b = y - wy * t, c = z - wz * t;
			if (a * a + b * b + c * c <= reach * reach) found.push(list[i]);
		}
		return found;
	}
}

/* Calls f for every part within `width` of the way from o that these RaycastParams or OverlapParams let through. */
function each(world, params, o, way, width, f) {
	const only = params !== undefined && params.FilterType.Name === 'Include';
	const chosen = params === undefined ? null : new Set(params.FilterDescendantsInstances.arr);
	const group = params === undefined ? 'Default' : params.CollisionGroup;
	const physics = world.service('PhysicsService');
	const isChosen = (part) => { for (let p = part; p !== null; p = p.$parent) if (chosen.has(p)) return true; return false; };
	for (const part of world.parts.near(o, way, width)) {
		if (chosen !== null && isChosen(part) !== only) continue;
		const solid = prop(part, 'CanCollide');
		if (!(solid || (prop(part, 'CanQuery') && !(params !== undefined && params.RespectCanCollide)))) continue;
		if (physics.$index('CollisionGroupsAreCollidable')(physics, group, prop(part, 'CollisionGroup'))) f(part, cframeOf(part), half(prop(part, 'Size')));
	}
}

/*
	The four meetings. Each says how far along `way` (0..1) it happens and which way the side that is met looks, in the axes
	that `from` and `way` are given in; null when it does not happen, or when the two are in each other from the start.
*/
function pointMeetsBox(from, way, h) {
	let first = -Infinity, last = Infinity, side = 0;
	for (let k = 0; k < 3; k++) {
		if (Math.abs(way[k]) < 1e-12) { if (Math.abs(from[k]) >= h[k]) return null; continue; }
		const a = (-h[k] - from[k]) / way[k], b = (h[k] - from[k]) / way[k];
		if (Math.min(a, b) > first) { first = Math.min(a, b); side = k; }
		last = Math.min(last, Math.max(a, b));
	}
	if (first > last || first < 0 || first > 1) return null;
	return { t: first, normal: AXES[side].map((v) => (way[side] > 0 ? -v : v) + 0) };
}
function pointMeetsBall(from, way, radius) {
	const a = dot(way, way), b = dot(from, way), c = dot(from, from) - radius * radius, d = b * b - a * c;
	if (c < 0 || d < 0 || a === 0) return null;
	const t = (-b - Math.sqrt(d)) / a;
	return t < 0 || t > 1 ? null : { t, normal: from.map((v, k) => (v + way[k] * t) / radius) };
}
function ballMeetsBox(from, way, radius, h) { // the distance to a box has no bumps along a line: Newton's steps never pass the place
	for (let t = 0, n = 0; t <= 1 && n < 60; n++) {
		const p = from.map((v, k) => v + way[k] * t), near = clamp(p, h);
		const off = p.map((v, k) => v - near[k]), gap = Math.hypot(...off);
		if (gap <= radius && n === 0) return null;
		const normal = off.map((v) => v / gap);
		if (gap - radius < 1e-6) return { t, normal };
		const closing = -dot(normal, way);
		if (closing < 1e-9) return null; // it only goes by
		t += (gap - radius) / closing;
	}
	return null;
}
/* Box a goes along `way` without turning, box b stands; the axes are those of a. With no way: do they overlap now? */
function boxMeetsBox(aFrame, a, way, bFrame, b) {
	const c = X.multiply(X.inverse(aFrame), bFrame), to = axes(c.Position);
	const theirs = [[c.$00, c.$10, c.$20], [c.$01, c.$11, c.$21], [c.$02, c.$12, c.$22]];
	let first = -Infinity, last = Infinity, normal = null;
	for (const line of [...AXES, ...theirs, ...AXES.flatMap((u) => theirs.map((v) => cross(u, v)))]) { // whatever parts two boxes, parts them along one of these
		const length = Math.hypot(...line);
		if (length < 1e-6) continue;
		const l = line.map((v) => v / length);
		const reach = a.reduce((sum, v, k) => sum + v * Math.abs(l[k]), 0) + b.reduce((sum, v, k) => sum + v * Math.abs(dot(theirs[k], l)), 0);
		const apart = dot(to, l), speed = dot(way, l);
		if (Math.abs(speed) < 1e-9) { if (Math.abs(apart) >= reach - 1e-4) return null; continue; }
		const from = (apart - Math.sign(speed) * reach) / speed;
		if (from > first) { first = from; normal = l.map((v) => -Math.sign(speed) * v); }
		last = Math.min(last, (apart + Math.sign(speed) * reach) / speed);
	}
	if (normal === null) return { t: 0, normal: STILL };
	return first > last || first < 0 || first > 1 ? null : { t: first, normal };
}

module.exports = (world) => {
	world.parts = new Places(world);
	for (const part of X.partsOf(world.workspace)) world.parts.add(part); // (from here on roblox.js tells of what comes and moves)
	return { raycast, overlap };

	/* shape: nothing for a ray, { radius } for a ball, { cframe, size } for a block, and { part } with it for a part */
	function raycast(origin, direction, params, shape = {}) {
		const own = shape.part === undefined ? 0 : ballOf(shape.part);
		const { radius, size, cframe } = own > 0 ? { radius: own } : { radius: 0, ...shape };
		const o = axes(origin), way = axes(direction), width = size === undefined ? radius : Math.hypot(...half(size));
		let best = null;
		each(world, params, o, way, width, (part, frame, h) => {
			const ball = ballOf(part);
			let hit, turn = frame;
			if (size !== undefined) {
				const start = new X.CFrame(...o, cframe.$00, cframe.$01, cframe.$02, cframe.$10, cframe.$11, cframe.$12, cframe.$20, cframe.$21, cframe.$22);
				const along = axes(vectorToObject(start, direction));
				turn = start;
				if (ball > 0) { // as if the block stood and the ball came
					hit = ballMeetsBox(axes(pointToObject(start, frame.Position)), along.map((v) => -v), ball, half(size));
					if (hit !== null) hit.normal = hit.normal.map((v) => -v);
				} else hit = boxMeetsBox(start, half(size), along, frame, h);
			} else {
				const from = axes(pointToObject(frame, origin)), along = axes(vectorToObject(frame, direction));
				hit = ball > 0 ? pointMeetsBall(from, along, ball + radius) : radius > 0 ? ballMeetsBox(from, along, radius, h) : pointMeetsBox(from, along, h);
			}
			if (hit !== null && (best === null || hit.t < best.t)) best = { t: hit.t, normal: vectorToWorld(turn, new Vector3(...hit.normal)), part, frame, h, ball };
		});
		if (best === null) return undefined;
		const { t, normal, part, frame, h, ball } = best;
		const middle = o.map((v, k) => v + way[k] * t), n = axes(normal);
		let place = new Vector3(...middle.map((v, k) => v - n[k] * radius)); // where it touches
		// (a block touches in more than one place: the one of the part that is nearest to its middle)
		if (size !== undefined) place = ball > 0 ? new Vector3(...axes(frame.Position).map((v, k) => v + n[k] * ball)) : pointToWorld(frame, new Vector3(...clamp(axes(pointToObject(frame, new Vector3(...middle))), h)));
		return world.hit({ Instance: part, Position: place, Normal: normal, Distance: Math.hypot(...way) * t, Material: prop(part, 'Material') });
	}

	/* kind: 'box' (where: a CFrame, size: a Vector3), 'ball' (a Vector3, a radius), 'part' (the part) */
	function overlap(kind, where, size, params) {
		const found = [];
		const own = kind === 'part' ? ballOf(where) : kind === 'ball' ? size : 0;
		const [frame, h] = kind === 'box' ? [where, half(size)] : kind === 'part' ? [cframeOf(where), half(prop(where, 'Size'))] : [null, null];
		const middle = kind === 'ball' ? where : frame.Position, centre = axes(middle), width = kind === 'ball' ? size : Math.hypot(...h);
		const reaches = (p, r, f, box) => { const v = axes(pointToObject(f, p)), near = clamp(v, box); return Math.hypot(...v.map((x, k) => x - near[k])) < r - 1e-4; };
		each(world, params, centre, STILL, width, (part, theirs, box) => {
			if (part === where) return;
			const ball = ballOf(part);
			const meets = own > 0
				? ball > 0 ? Math.hypot(theirs.X - centre[0], theirs.Y - centre[1], theirs.Z - centre[2]) < own + ball - 1e-4 : reaches(middle, own, theirs, box)
				: ball > 0 ? reaches(theirs.Position, ball, frame, h) : boxMeetsBox(frame, h, STILL, theirs, box) !== null;
			if (meets) found.push(part);
		});
		return params !== undefined && params.MaxParts > 0 ? found.slice(0, params.MaxParts) : found;
	}
};

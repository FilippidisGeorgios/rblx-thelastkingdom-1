'use strict';
/*
	datatypes.js - Vector3, CFrame, Color3, UDim2, sequences, Random, Enum...: the values of the engine.

	The members Luau sees are JavaScript fields, getters and methods of the same name; a method takes the value first, as
	Luau hands it over. Names that begin with `$` are not seen by Luau. Numbers are kept as 32-bit floats, as the engine
	keeps them: Vector3.new(0.1, 0, 0).X is 0.10000000149011612 here and there. The steps in between are worked out in
	64 bits, so the last digit of a long calculation may differ from Roblox's.

	From Node:  new Vector3(1, 2, 3).X,  cf.Position,  CFrame.prototype.Inverse(cf)
*/
const R = require('./runtime.js');
const S = require('./strings.js');

const { Datatype, Host, LuaTable, Pcg, raise, argError, typeError, typeOf, checkNumber, checkInteger, checkString, optional, table, EMPTY } = R;
const f32 = Math.fround;
const g9 = S.float9; // a float as print shows it
const list9 = (...v) => v.map(g9).join(', ');

const need = (Class, v, n, fname) => (v instanceof Class ? v : typeError(n, fname, Class.prototype.$typeof, v));
const num = (v, n, fname) => (typeof v === 'number' ? v : v === undefined ? 0 : checkNumber(v, n, fname));

/* Puts functions on a class as members Luau can call (they take the value itself first). */
function methods(Class, type, functions) {
	Object.defineProperty(Class.prototype, '$typeof', { value: type });
	delete Class.prototype.constructor;
	for (const k of Object.keys(functions)) Object.defineProperty(Class.prototype, k, { value: functions[k], writable: true, configurable: true });
}

//==========================================================================
// Enum
//==========================================================================
class EnumItem extends Datatype {
	constructor(type, name, value) {
		super();
		this.Name = name;
		this.Value = value;
		this.EnumType = type;
	}

	$text() { return `Enum.${this.EnumType.$name}.${this.Name}`; }
}
methods(EnumItem, 'EnumItem', {
	IsA: (self, name) => self.EnumType.$name === name,
});

class EnumType extends Host {
	constructor(name, items) {
		super();
		this.$name = name;
		this.$items = Object.entries(items).map(([k, v]) => new EnumItem(this, k, v));
		this.$byName = new Map(this.$items.map((item) => [item.Name, item]));
		this.$byValue = new Map(this.$items.map((item) => [item.Value, item]).reverse());
	}

	$index(k) {
		const item = this.$byName.get(k);
		if (item !== undefined) return item;
		if (Object.hasOwn(enumMethods, k)) return enumMethods[k];
		return raise(`${R.tostring(k)} is not a valid member of "Enum.${this.$name}"`);
	}

	$text() { return this.$name; }
}
Object.defineProperty(EnumType.prototype, '$typeof', { value: 'Enum' });
const enumMethods = {
	GetEnumItems: (self) => new LuaTable(self.$items.slice(), null),
	FromName: (self, name) => self.$byName.get(name),
	FromValue: (self, value) => self.$byValue.get(value),
};

class Enums extends Host {
	constructor(data) {
		super();
		this.$types = new Map(Object.entries(data).map(([k, items]) => [k, new EnumType(k, items)]));
	}

	$index(k) {
		if (k === 'GetEnums') return (self) => new LuaTable([...self.$types.values()], null);
		return this.$types.get(k) || raise(`${R.tostring(k)} is not a valid member of "Enum"`);
	}

	$text() { return 'Enum'; }
}
Object.defineProperty(Enums.prototype, '$typeof', { value: 'Enums' });

const Enum = new Enums(require('./api.json').enums); // they never change: all places share them
const item = (type, name) => Enum.$types.get(type).$byName.get(name);
/* An item given as itself, as its name or as its number. */
function toEnumItem(typeName, v) {
	if (v instanceof EnumItem) return v.EnumType.$name === typeName ? v : undefined;
	const type = Enum.$types.get(typeName);
	return typeof v === 'string' ? type.$byName.get(v) : typeof v === 'number' ? type.$byValue.get(v) : undefined;
}
function checkEnum(typeName, v, n, fname, fallback) {
	if (v === undefined && fallback) return item(typeName, fallback);
	return toEnumItem(typeName, v) || argError(n, fname, `Enum.${typeName} expected, got ${typeOf(v)}`);
}

//==========================================================================
// Vector3
//==========================================================================
class Vector3 extends Datatype {
	constructor(x, y, z) {
		super();
		this.X = f32(x);
		this.Y = f32(y);
		this.Z = f32(z);
	}

	get Magnitude() { return f32(Math.sqrt(this.X * this.X + this.Y * this.Y + this.Z * this.Z)); }

	get Unit() { // (of the squares of a vector as short as 1e-20 nothing is left in 32 bits, and its direction is none; so in Studio)
		const q = this.X * this.X + this.Y * this.Y + this.Z * this.Z;
		const m = q < 1.17549435e-38 ? 0 : Math.sqrt(q);
		return new Vector3(this.X / m, this.Y / m, this.Z / m);
	}

	$text() { return list9(this.X, this.Y, this.Z); }

	$eq(b) { return b instanceof Vector3 && this.X === b.X && this.Y === b.Y && this.Z === b.Z; }

	$add(a, b) { return a instanceof Vector3 && b instanceof Vector3 ? new Vector3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) : undefined; }

	$sub(a, b) { return a instanceof Vector3 && b instanceof Vector3 ? new Vector3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) : undefined; }

	$mul(a, b) {
		if (typeof b === 'number') return new Vector3(a.X * b, a.Y * b, a.Z * b);
		if (typeof a === 'number') return new Vector3(a * b.X, a * b.Y, a * b.Z);
		return a instanceof Vector3 && b instanceof Vector3 ? new Vector3(a.X * b.X, a.Y * b.Y, a.Z * b.Z) : undefined;
	}

	$div(a, b) {
		if (typeof b === 'number') return new Vector3(a.X / b, a.Y / b, a.Z / b);
		if (typeof a === 'number') return new Vector3(a / b.X, a / b.Y, a / b.Z);
		return a instanceof Vector3 && b instanceof Vector3 ? new Vector3(a.X / b.X, a.Y / b.Y, a.Z / b.Z) : undefined;
	}

	$idiv(a, b) { const q = this.$div(a, b); return q && new Vector3(Math.floor(q.X), Math.floor(q.Y), Math.floor(q.Z)); }

	$unm(a) { return new Vector3(-a.X, -a.Y, -a.Z); }

	$key() { // two equal vectors are one key of a table
		const id = `${this.X},${this.Y},${this.Z}`;
		let v = keys.get(id);
		if (v === undefined) keys.set(id, v = this);
		return v;
	}
}
const keys = new Map();
const each3 = (f) => (a) => new Vector3(f(a.X), f(a.Y), f(a.Z));
const sign = (x) => (x > 0 ? 1 : x < 0 ? -1 : 0);
const cross = (a, b) => new Vector3(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X);
const near = (a, b, epsilon) => Math.abs(a - b) <= epsilon;
methods(Vector3, 'Vector3', {
	Dot(a, b) { need(Vector3, b, 1, 'Dot'); return f32(a.X * b.X + a.Y * b.Y + a.Z * b.Z); },
	Cross: (a, b) => cross(a, need(Vector3, b, 1, 'Cross')),
	Lerp(a, b, t) {
		need(Vector3, b, 1, 'Lerp');
		t = checkNumber(t, 2, 'Lerp');
		return new Vector3(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, a.Z + (b.Z - a.Z) * t);
	},
	FuzzyEq(a, b, epsilon) {
		need(Vector3, b, 1, 'FuzzyEq');
		epsilon = optional(epsilon, 1e-5, checkNumber, 2, 'FuzzyEq');
		return near(a.X, b.X, epsilon) && near(a.Y, b.Y, epsilon) && near(a.Z, b.Z, epsilon);
	},
	Angle(a, b, axis) {
		const c = cross(a, need(Vector3, b, 1, 'Angle'));
		const angle = Math.atan2(c.Magnitude, a.X * b.X + a.Y * b.Y + a.Z * b.Z);
		return f32(axis !== undefined && Vector3.prototype.Dot(need(Vector3, axis, 2, 'Angle'), c) < 0 ? -angle : angle);
	},
	Abs: each3(Math.abs),
	Ceil: each3(Math.ceil),
	Floor: each3(Math.floor),
	Sign: each3(sign),
	Max: (a, ...others) => others.reduce((m, b) => new Vector3(Math.max(m.X, b.X), Math.max(m.Y, b.Y), Math.max(m.Z, b.Z)), a),
	Min: (a, ...others) => others.reduce((m, b) => new Vector3(Math.min(m.X, b.X), Math.min(m.Y, b.Y), Math.min(m.Z, b.Z)), a),
});
const V0 = new Vector3(0, 0, 0), VX = new Vector3(1, 0, 0), VY = new Vector3(0, 1, 0), VZ = new Vector3(0, 0, 1);
const NORMALS = { Right: VX, Top: VY, Back: VZ, Left: new Vector3(-1, 0, 0), Bottom: new Vector3(0, -1, 0), Front: new Vector3(0, 0, -1) };
const fromNormalId = (v) => NORMALS[checkEnum('NormalId', v, 1, 'FromNormalId').Name];
const fromAxis = (v) => ({ X: VX, Y: VY, Z: VZ })[checkEnum('Axis', v, 1, 'FromAxis').Name];

//==========================================================================
// Vector2 and the whole-number vectors
//==========================================================================
class Vector2 extends Datatype {
	constructor(x, y) {
		super();
		this.X = f32(x);
		this.Y = f32(y);
	}

	get Magnitude() { return f32(Math.hypot(this.X, this.Y)); }

	get Unit() { const m = Math.hypot(this.X, this.Y); return new Vector2(this.X / m, this.Y / m); }

	$text() { return list9(this.X, this.Y); }

	$eq(b) { return b instanceof Vector2 && this.X === b.X && this.Y === b.Y; }

	$add(a, b) { return a instanceof Vector2 && b instanceof Vector2 ? new Vector2(a.X + b.X, a.Y + b.Y) : undefined; }

	$sub(a, b) { return a instanceof Vector2 && b instanceof Vector2 ? new Vector2(a.X - b.X, a.Y - b.Y) : undefined; }

	$mul(a, b) {
		if (typeof b === 'number') return new Vector2(a.X * b, a.Y * b);
		if (typeof a === 'number') return new Vector2(a * b.X, a * b.Y);
		return a instanceof Vector2 && b instanceof Vector2 ? new Vector2(a.X * b.X, a.Y * b.Y) : undefined;
	}

	$div(a, b) {
		if (typeof b === 'number') return new Vector2(a.X / b, a.Y / b);
		if (typeof a === 'number') return new Vector2(a / b.X, a / b.Y);
		return a instanceof Vector2 && b instanceof Vector2 ? new Vector2(a.X / b.X, a.Y / b.Y) : undefined;
	}

	$idiv(a, b) { const q = this.$div(a, b); return q && new Vector2(Math.floor(q.X), Math.floor(q.Y)); }

	$unm(a) { return new Vector2(-a.X, -a.Y); }
}
const each2 = (f) => (a) => new Vector2(f(a.X), f(a.Y));
methods(Vector2, 'Vector2', {
	Dot(a, b) { need(Vector2, b, 1, 'Dot'); return f32(a.X * b.X + a.Y * b.Y); },
	Cross(a, b) { need(Vector2, b, 1, 'Cross'); return f32(a.X * b.Y - a.Y * b.X); },
	Lerp(a, b, t) {
		need(Vector2, b, 1, 'Lerp');
		t = checkNumber(t, 2, 'Lerp');
		return new Vector2(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t);
	},
	FuzzyEq(a, b, epsilon) {
		need(Vector2, b, 1, 'FuzzyEq');
		epsilon = optional(epsilon, 1e-5, checkNumber, 2, 'FuzzyEq');
		return near(a.X, b.X, epsilon) && near(a.Y, b.Y, epsilon);
	},
	Angle(a, b, signed) {
		need(Vector2, b, 1, 'Angle');
		const angle = Math.atan2(a.X * b.Y - a.Y * b.X, a.X * b.X + a.Y * b.Y);
		return f32(signed === true ? angle : Math.abs(angle));
	},
	Abs: each2(Math.abs),
	Ceil: each2(Math.ceil),
	Floor: each2(Math.floor),
	Sign: each2(sign),
	Max: (a, ...others) => others.reduce((m, b) => new Vector2(Math.max(m.X, b.X), Math.max(m.Y, b.Y)), a),
	Min: (a, ...others) => others.reduce((m, b) => new Vector2(Math.min(m.X, b.X), Math.min(m.Y, b.Y)), a),
});

const int16 = (x) => (Math.trunc(x) << 16) >> 16;
class Vector3int16 extends Datatype {
	constructor(x, y, z) {
		super();
		this.X = int16(x);
		this.Y = int16(y);
		this.Z = int16(z);
	}

	$text() { return `${this.X}, ${this.Y}, ${this.Z}`; }

	$eq(b) { return b instanceof Vector3int16 && this.X === b.X && this.Y === b.Y && this.Z === b.Z; }

	$add(a, b) { return a instanceof Vector3int16 && b instanceof Vector3int16 ? new Vector3int16(a.X + b.X, a.Y + b.Y, a.Z + b.Z) : undefined; }

	$sub(a, b) { return a instanceof Vector3int16 && b instanceof Vector3int16 ? new Vector3int16(a.X - b.X, a.Y - b.Y, a.Z - b.Z) : undefined; }

	$unm(a) { return new Vector3int16(-a.X, -a.Y, -a.Z); }
}
methods(Vector3int16, 'Vector3int16', {});
class Vector2int16 extends Datatype {
	constructor(x, y) {
		super();
		this.X = int16(x);
		this.Y = int16(y);
	}

	$text() { return `${this.X}, ${this.Y}`; }

	$eq(b) { return b instanceof Vector2int16 && this.X === b.X && this.Y === b.Y; }
}
methods(Vector2int16, 'Vector2int16', {});

//==========================================================================
// CFrame: a place and three axes. $00..$22 is the matrix by row and column; the columns are right, up and back.
//==========================================================================
class CFrame extends Datatype {
	constructor(x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22) {
		super();
		this.X = f32(x);
		this.Y = f32(y);
		this.Z = f32(z);
		this.$00 = f32(r00); this.$01 = f32(r01); this.$02 = f32(r02);
		this.$10 = f32(r10); this.$11 = f32(r11); this.$12 = f32(r12);
		this.$20 = f32(r20); this.$21 = f32(r21); this.$22 = f32(r22);
	}

	get Position() { return new Vector3(this.X, this.Y, this.Z); }

	get Rotation() { return withPosition(this, 0, 0, 0); }

	get RightVector() { return new Vector3(this.$00, this.$10, this.$20); }

	get UpVector() { return new Vector3(this.$01, this.$11, this.$21); }

	get LookVector() { return new Vector3(-this.$02, -this.$12, -this.$22); }

	get XVector() { return new Vector3(this.$00, this.$10, this.$20); }

	get YVector() { return new Vector3(this.$01, this.$11, this.$21); }

	get ZVector() { return new Vector3(this.$02, this.$12, this.$22); }

	$text() { return list9(...components(this)); }

	$eq(b) {
		return b instanceof CFrame && this.X === b.X && this.Y === b.Y && this.Z === b.Z &&
			this.$00 === b.$00 && this.$01 === b.$01 && this.$02 === b.$02 && this.$10 === b.$10 && this.$11 === b.$11 && this.$12 === b.$12 &&
			this.$20 === b.$20 && this.$21 === b.$21 && this.$22 === b.$22;
	}

	$mul(a, b) {
		if (!(a instanceof CFrame)) return undefined;
		if (b instanceof CFrame) return multiply(a, b);
		return b instanceof Vector3 ? pointToWorld(a, b) : undefined;
	}

	$add(a, b) { return a instanceof CFrame && b instanceof Vector3 ? withPosition(a, a.X + b.X, a.Y + b.Y, a.Z + b.Z) : undefined; }

	$sub(a, b) { return a instanceof CFrame && b instanceof Vector3 ? withPosition(a, a.X - b.X, a.Y - b.Y, a.Z - b.Z) : undefined; }
}
const components = (c) => [c.X, c.Y, c.Z, c.$00, c.$01, c.$02, c.$10, c.$11, c.$12, c.$20, c.$21, c.$22];
const withPosition = (c, x, y, z) => new CFrame(x, y, z, c.$00, c.$01, c.$02, c.$10, c.$11, c.$12, c.$20, c.$21, c.$22);
function multiply(a, b) {
	return new CFrame(
		a.$00 * b.X + a.$01 * b.Y + a.$02 * b.Z + a.X, a.$10 * b.X + a.$11 * b.Y + a.$12 * b.Z + a.Y, a.$20 * b.X + a.$21 * b.Y + a.$22 * b.Z + a.Z,
		a.$00 * b.$00 + a.$01 * b.$10 + a.$02 * b.$20, a.$00 * b.$01 + a.$01 * b.$11 + a.$02 * b.$21, a.$00 * b.$02 + a.$01 * b.$12 + a.$02 * b.$22,
		a.$10 * b.$00 + a.$11 * b.$10 + a.$12 * b.$20, a.$10 * b.$01 + a.$11 * b.$11 + a.$12 * b.$21, a.$10 * b.$02 + a.$11 * b.$12 + a.$12 * b.$22,
		a.$20 * b.$00 + a.$21 * b.$10 + a.$22 * b.$20, a.$20 * b.$01 + a.$21 * b.$11 + a.$22 * b.$21, a.$20 * b.$02 + a.$21 * b.$12 + a.$22 * b.$22,
	);
}
function inverse(a) { // of a rotation and a move: the matrix turned over
	return new CFrame(
		-(a.$00 * a.X + a.$10 * a.Y + a.$20 * a.Z), -(a.$01 * a.X + a.$11 * a.Y + a.$21 * a.Z), -(a.$02 * a.X + a.$12 * a.Y + a.$22 * a.Z),
		a.$00, a.$10, a.$20, a.$01, a.$11, a.$21, a.$02, a.$12, a.$22,
	);
}
const vectorToWorld = (a, v) => new Vector3(a.$00 * v.X + a.$01 * v.Y + a.$02 * v.Z, a.$10 * v.X + a.$11 * v.Y + a.$12 * v.Z, a.$20 * v.X + a.$21 * v.Y + a.$22 * v.Z);
const pointToWorld = (a, v) => new Vector3(a.$00 * v.X + a.$01 * v.Y + a.$02 * v.Z + a.X, a.$10 * v.X + a.$11 * v.Y + a.$12 * v.Z + a.Y, a.$20 * v.X + a.$21 * v.Y + a.$22 * v.Z + a.Z);
const vectorToObject = (a, v) => new Vector3(a.$00 * v.X + a.$10 * v.Y + a.$20 * v.Z, a.$01 * v.X + a.$11 * v.Y + a.$21 * v.Z, a.$02 * v.X + a.$12 * v.Y + a.$22 * v.Z);
const pointToObject = (a, v) => vectorToObject(a, { X: v.X - a.X, Y: v.Y - a.Y, Z: v.Z - a.Z });

const IDENTITY = new CFrame(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1);

// a turn about one axis, as nine numbers
function turn(axis, angle) {
	const c = Math.cos(angle), s = Math.sin(angle);
	if (axis === 0) return [1, 0, 0, 0, c, -s, 0, s, c];
	return axis === 1 ? [c, 0, s, 0, 1, 0, -s, 0, c] : [c, -s, 0, s, c, 0, 0, 0, 1];
}
function times(a, b) { // 3x3
	const out = [];
	for (let i = 0; i < 9; i += 3) for (let j = 0; j < 3; j++) out.push(a[i] * b[j] + a[i + 1] * b[j + 3] + a[i + 2] * b[j + 6]);
	return out;
}
const AXES = { XYZ: [0, 1, 2], XZY: [0, 2, 1], YZX: [1, 2, 0], YXZ: [1, 0, 2], ZXY: [2, 0, 1], ZYX: [2, 1, 0] };
/* CFrame.Angles is order XYZ: the matrix of X, times that of Y, times that of Z. fromOrientation is YXZ. */
function fromEuler(order, rx, ry, rz) {
	const angles = [rx, ry, rz], [i, j, k] = AXES[order];
	return new CFrame(0, 0, 0, ...times(times(turn(i, angles[i]), turn(j, angles[j])), turn(k, angles[k])));
}
function toEuler(c, order) {
	const m = [[c.$00, c.$01, c.$02], [c.$10, c.$11, c.$12], [c.$20, c.$21, c.$22]];
	const [i, j, k] = AXES[order];
	const s = (j - i + 3) % 3 === 1 ? 1 : -1;
	const out = [0, 0, 0];
	const middle = s * m[i][k];
	if (Math.abs(middle) < 1) {
		out[j] = Math.asin(middle);
		out[i] = Math.atan2(-s * m[j][k], m[k][k]);
		out[k] = Math.atan2(-s * m[i][j], m[i][i]);
	} else { // the first and the last axis have fallen together: the last one is taken as 0
		out[j] = middle > 0 ? Math.PI / 2 : -Math.PI / 2;
		out[i] = Math.atan2(middle > 0 ? m[j][i] : -m[j][i], m[j][j]);
	}
	return out.map(f32);
}
function fromAxisAngle(axis, angle) {
	const l = Math.hypot(axis.X, axis.Y, axis.Z);
	if (l === 0) return nowhere(0, 0, 0);
	const x = axis.X / l, y = axis.Y / l, z = axis.Z / l;
	const c = Math.cos(angle), s = Math.sin(angle), t = 1 - c;
	return new CFrame(0, 0, 0, t * x * x + c, t * x * y - s * z, t * x * z + s * y, t * x * y + s * z, t * y * y + c, t * y * z - s * x, t * x * z - s * y, t * y * z + s * x, t * z * z + c);
}
function toAxisAngle(c) {
	const x = c.$21 - c.$12, y = c.$02 - c.$20, z = c.$10 - c.$01;
	const l = Math.hypot(x, y, z), trace = c.$00 + c.$11 + c.$22;
	const angle = Math.atan2(l, trace - 1);
	if (l > 1e-6) return [new Vector3(x / l, y / l, z / l), f32(angle)];
	if (trace > 0) return [VX, 0]; // no turn: any axis will do
	// half a turn: the axis is in the diagonal
	const q = toQuaternion(c);
	return [new Vector3(q[0], q[1], q[2]).Unit, f32(angle)];
}
function toQuaternion(c) { // [x, y, z, w]
	const trace = c.$00 + c.$11 + c.$22;
	let q;
	if (trace > 0) {
		const s = Math.sqrt(trace + 1) * 2;
		q = [(c.$21 - c.$12) / s, (c.$02 - c.$20) / s, (c.$10 - c.$01) / s, s / 4];
	} else if (c.$00 > c.$11 && c.$00 > c.$22) {
		const s = Math.sqrt(1 + c.$00 - c.$11 - c.$22) * 2;
		q = [s / 4, (c.$01 + c.$10) / s, (c.$02 + c.$20) / s, (c.$21 - c.$12) / s];
	} else if (c.$11 > c.$22) {
		const s = Math.sqrt(1 + c.$11 - c.$00 - c.$22) * 2;
		q = [(c.$01 + c.$10) / s, s / 4, (c.$12 + c.$21) / s, (c.$02 - c.$20) / s];
	} else {
		const s = Math.sqrt(1 + c.$22 - c.$00 - c.$11) * 2;
		q = [(c.$02 + c.$20) / s, (c.$12 + c.$21) / s, s / 4, (c.$10 - c.$01) / s];
	}
	return q;
}
function fromQuaternion(px, py, pz, x, y, z, w) {
	const l = Math.hypot(x, y, z, w);
	if (l === 0) return new CFrame(px, py, pz, 1, 0, 0, 0, 1, 0, 0, 0, 1);
	x /= l; y /= l; z /= l; w /= l;
	return new CFrame(px, py, pz, 1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y), 2 * (x * y + w * z), 1 - 2 * (x * x + z * z),
		2 * (y * z - w * x), 2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y));
}
function lerp(a, b, t) { // the place in a straight line, the turn the short way round at an even pace
	const x = a.X + (b.X - a.X) * t, y = a.Y + (b.Y - a.Y) * t, z = a.Z + (b.Z - a.Z) * t;
	if (t === 0) return a;
	if (t === 1) return b;
	const p = toQuaternion(a);
	let q = toQuaternion(b);
	let dot = p[0] * q[0] + p[1] * q[1] + p[2] * q[2] + p[3] * q[3];
	if (dot < 0) { q = q.map((v) => -v); dot = -dot; }
	let u = 1 - t, v = t;
	if (dot < 0.99999) {
		const angle = Math.acos(dot), s = Math.sin(angle);
		u = Math.sin((1 - t) * angle) / s;
		v = Math.sin(t * angle) / s;
	}
	return fromQuaternion(x, y, z, p[0] * u + q[0] * v, p[1] * u + q[1] * v, p[2] * u + q[2] * v, p[3] * u + q[3] * v);
}
/* Looks along `d` from `at`. Straight along `up`, the X axis takes its place (see README). */
/* Who looks nowhere, or turns round no axis, gets a frame without numbers, as in Studio (tried there on 30 Dec 2026; kinder answers here had
   hidden for a day that the hand out of the ground was never drawn in the game). */
function nowhere(x, y, z) { return new CFrame(x, y, z, NaN, NaN, NaN, NaN, NaN, NaN, NaN, NaN, NaN); }
function lookAlong(at, dx, dy, dz, up) {
	const l = Math.hypot(dx, dy, dz);
	if (!(l > 0)) return nowhere(at.X, at.Y, at.Z);
	const bx = -dx / l, by = -dy / l, bz = -dz / l;
	const lu = Math.hypot(up.X, up.Y, up.Z) || 1;
	for (const u of [{ X: up.X / lu, Y: up.Y / lu, Z: up.Z / lu }, VX, VZ]) {
		const rx = u.Y * bz - u.Z * by, ry = u.Z * bx - u.X * bz, rz = u.X * by - u.Y * bx; // up x back
		const r = Math.hypot(rx, ry, rz);
		if (r > 1e-5) {
			const x = rx / r, y = ry / r, z = rz / r;
			return new CFrame(at.X, at.Y, at.Z, x, by * z - bz * y, bx, y, bz * x - bx * z, by, z, bx * y - by * x, bz);
		}
	}
	return new CFrame(at.X, at.Y, at.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1);
}
function orthonormal(c) { // the X axis stays, the others are set straight against it
	const x = [c.$00, c.$10, c.$20], y = [c.$01, c.$11, c.$21], z = [c.$02, c.$12, c.$22];
	const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
	const less = (a, b, k) => a.map((v, i) => v - b[i] * k);
	const unit = (a) => { const l = Math.sqrt(dot(a, a)); return a.map((v) => v / l); };
	const u = unit(x), v = unit(less(y, u, dot(y, u)));
	const w = unit(less(less(z, u, dot(z, u)), v, dot(z, v)));
	return new CFrame(c.X, c.Y, c.Z, u[0], v[0], w[0], u[1], v[1], w[1], u[2], v[2], w[2]);
}
const many = (Class, fname, f) => (a, ...others) => { // one result for each argument
	if (others.length === 1) return f(a, need(Class, others[0], 1, fname));
	return others.map((b, k) => f(a, need(Class, b, k + 1, fname)));
};
methods(CFrame, 'CFrame', {
	Inverse: inverse,
	Lerp: (a, b, t) => lerp(a, need(CFrame, b, 1, 'Lerp'), checkNumber(t, 2, 'Lerp')),
	Orthonormalize: orthonormal,
	ToWorldSpace: many(CFrame, 'ToWorldSpace', multiply),
	ToObjectSpace: many(CFrame, 'ToObjectSpace', (a, b) => multiply(inverse(a), b)),
	PointToWorldSpace: many(Vector3, 'PointToWorldSpace', pointToWorld),
	PointToObjectSpace: many(Vector3, 'PointToObjectSpace', pointToObject),
	VectorToWorldSpace: many(Vector3, 'VectorToWorldSpace', vectorToWorld),
	VectorToObjectSpace: many(Vector3, 'VectorToObjectSpace', vectorToObject),
	GetComponents: components,
	components,
	ToEulerAngles: (a, order) => toEuler(a, checkEnum('RotationOrder', order, 1, 'ToEulerAngles', 'XYZ').Name),
	ToEulerAnglesXYZ: (a) => toEuler(a, 'XYZ'),
	ToEulerAnglesYXZ: (a) => toEuler(a, 'YXZ'),
	ToOrientation: (a) => toEuler(a, 'YXZ'),
	ToAxisAngle: toAxisAngle,
	FuzzyEq(a, b, epsilon) {
		need(CFrame, b, 1, 'FuzzyEq');
		epsilon = optional(epsilon, 1e-5, checkNumber, 2, 'FuzzyEq');
		const other = components(b);
		return components(a).every((v, k) => near(v, other[k], epsilon));
	},
});
const cframeFunctions = {
	new(x, y, z, ...rest) {
		if (x === undefined) return IDENTITY;
		if (x instanceof Vector3) {
			if (y === undefined) return new CFrame(x.X, x.Y, x.Z, 1, 0, 0, 0, 1, 0, 0, 0, 1);
			need(Vector3, y, 2, 'new');
			return lookAlong(x, y.X - x.X, y.Y - x.Y, y.Z - x.Z, VY);
		}
		x = checkNumber(x, 1, 'new'); y = checkNumber(y, 2, 'new'); z = checkNumber(z, 3, 'new');
		if (rest.length === 0) return new CFrame(x, y, z, 1, 0, 0, 0, 1, 0, 0, 0, 1);
		rest = rest.map((v, k) => checkNumber(v, k + 4, 'new'));
		if (rest.length === 4) return fromQuaternion(x, y, z, ...rest);
		return rest.length === 9 ? new CFrame(x, y, z, ...rest) : raise('Invalid number of arguments: ' + (rest.length + 3));
	},
	identity: IDENTITY,
	Angles: (x, y, z) => fromEuler('XYZ', num(x, 1, 'Angles'), num(y, 2, 'Angles'), num(z, 3, 'Angles')),
	fromEulerAnglesXYZ: (x, y, z) => fromEuler('XYZ', num(x, 1, 'fromEulerAnglesXYZ'), num(y, 2, 'fromEulerAnglesXYZ'), num(z, 3, 'fromEulerAnglesXYZ')),
	fromEulerAnglesYXZ: (x, y, z) => fromEuler('YXZ', num(x, 1, 'fromEulerAnglesYXZ'), num(y, 2, 'fromEulerAnglesYXZ'), num(z, 3, 'fromEulerAnglesYXZ')),
	fromOrientation: (x, y, z) => fromEuler('YXZ', num(x, 1, 'fromOrientation'), num(y, 2, 'fromOrientation'), num(z, 3, 'fromOrientation')),
	fromEulerAngles: (x, y, z, order) => fromEuler(checkEnum('RotationOrder', order, 4, 'fromEulerAngles', 'XYZ').Name, num(x, 1, 'fromEulerAngles'), num(y, 2, 'fromEulerAngles'), num(z, 3, 'fromEulerAngles')),
	fromAxisAngle: (axis, angle) => fromAxisAngle(need(Vector3, axis, 1, 'fromAxisAngle'), checkNumber(angle, 2, 'fromAxisAngle')),
	fromMatrix(p, x, y, z) {
		need(Vector3, p, 1, 'fromMatrix'); need(Vector3, x, 2, 'fromMatrix'); need(Vector3, y, 3, 'fromMatrix');
		if (z === undefined) { z = cross(x, y); if (z.Magnitude > 0) z = z.Unit; } // (of two that go the same way: nothing, as in Studio)
		else need(Vector3, z, 4, 'fromMatrix');
		return new CFrame(p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z);
	},
	lookAt(at, target, up) {
		need(Vector3, at, 1, 'lookAt'); need(Vector3, target, 2, 'lookAt');
		return lookAlong(at, target.X - at.X, target.Y - at.Y, target.Z - at.Z, up === undefined ? VY : need(Vector3, up, 3, 'lookAt'));
	},
	lookAlong(at, d, up) {
		need(Vector3, at, 1, 'lookAlong'); need(Vector3, d, 2, 'lookAlong');
		return lookAlong(at, d.X, d.Y, d.Z, up === undefined ? VY : need(Vector3, up, 3, 'lookAlong'));
	},
	fromRotationBetweenVectors(from, to) {
		need(Vector3, from, 1, 'fromRotationBetweenVectors'); need(Vector3, to, 2, 'fromRotationBetweenVectors');
		const axis = cross(from, to);
		const angle = Math.atan2(axis.Magnitude, Vector3.prototype.Dot(from, to));
		if (axis.Magnitude > 1e-9) return fromAxisAngle(axis, angle);
		return angle < 1 ? IDENTITY : fromAxisAngle(cross(from, Math.abs(from.X) < 0.9 * from.Magnitude ? VX : VY), Math.PI);
	},
};

//==========================================================================
// Color3 and BrickColor
//==========================================================================
class Color3 extends Datatype {
	constructor(r, g, b) {
		super();
		this.R = f32(r);
		this.G = f32(g);
		this.B = f32(b);
	}

	$text() { return [this.R, this.G, this.B].map((v) => String(Number(v.toPrecision(6)))).join(', '); }

	$eq(b) { return b instanceof Color3 && this.R === b.R && this.G === b.G && this.B === b.B; }
}
const byte = (v) => Math.max(0, Math.min(255, Math.round(v * 255)));
function toHSV(c) {
	const max = Math.max(c.R, c.G, c.B), min = Math.min(c.R, c.G, c.B), d = max - min;
	let h = 0;
	if (d > 0) {
		if (max === c.R) h = ((c.G - c.B) / d + 6) % 6;
		else if (max === c.G) h = (c.B - c.R) / d + 2;
		else h = (c.R - c.G) / d + 4;
	}
	return [f32(h / 6), f32(max > 0 ? d / max : 0), f32(max)];
}
methods(Color3, 'Color3', {
	Lerp(a, b, t) {
		need(Color3, b, 1, 'Lerp');
		t = checkNumber(t, 2, 'Lerp');
		return new Color3(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t);
	},
	ToHSV: toHSV,
	ToHex: (c) => [c.R, c.G, c.B].map((v) => byte(v).toString(16).padStart(2, '0')).join(''),
});
const color3Functions = {
	new: (r, g, b) => new Color3(num(r, 1, 'new'), num(g, 2, 'new'), num(b, 3, 'new')),
	fromRGB: (r, g, b) => new Color3(num(r, 1, 'fromRGB') / 255, num(g, 2, 'fromRGB') / 255, num(b, 3, 'fromRGB') / 255),
	fromHSV(h, s, v) {
		h = checkNumber(h, 1, 'fromHSV'); s = checkNumber(s, 2, 'fromHSV'); v = checkNumber(v, 3, 'fromHSV');
		const i = Math.floor(h * 6), f = h * 6 - i;
		const p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s);
		const [r, g, b] = [[v, t, p], [q, v, p], [p, v, t], [p, q, v], [t, p, v], [v, p, q]][((i % 6) + 6) % 6];
		return new Color3(r, g, b);
	},
	fromHex(hex) {
		const m = /^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$/.exec(checkString(hex, 1, 'fromHex'));
		if (!m) raise('Unable to convert characters to hex value');
		const s = m[1].length === 3 ? [...m[1]].map((c) => c + c).join('') : m[1];
		return new Color3(parseInt(s.slice(0, 2), 16) / 255, parseInt(s.slice(2, 4), 16) / 255, parseInt(s.slice(4), 16) / 255);
	},
	toHSV: (c) => toHSV(need(Color3, c, 1, 'toHSV')),
};

// the common ones of the palette; any other name gives Medium stone grey, as an unknown name does in Roblox
const PALETTE = {
	1: ['White', 242, 243, 243], 5: ['Brick yellow', 215, 197, 154], 18: ['Nougat', 204, 142, 105], 21: ['Bright red', 196, 40, 28],
	23: ['Bright blue', 13, 105, 172], 24: ['Bright yellow', 245, 205, 48], 26: ['Black', 27, 42, 53], 28: ['Dark green', 40, 127, 71],
	37: ['Bright green', 75, 151, 75], 38: ['Dark orange', 160, 95, 53], 45: ['Light blue', 180, 210, 228], 102: ['Medium blue', 110, 153, 202],
	106: ['Bright orange', 218, 133, 65], 141: ['Earth green', 39, 70, 45], 192: ['Reddish brown', 105, 64, 40],
	194: ['Medium stone grey', 163, 162, 165], 199: ['Dark stone grey', 99, 95, 98], 208: ['Light stone grey', 229, 228, 223], 217: ['Brown', 124, 92, 70],
	1001: ['Institutional white', 248, 248, 248], 1003: ['Really black', 17, 17, 17], 1004: ['Really red', 255, 0, 0], 1009: ['New Yeller', 255, 255, 0],
	1010: ['Really blue', 0, 0, 255], 1020: ['Lime green', 0, 255, 0],
};
class BrickColor extends Datatype {
	constructor(number) {
		super();
		const [name, r, g, b] = PALETTE[number];
		this.Number = Number(number);
		this.Name = name;
		this.Color = new Color3(r / 255, g / 255, b / 255);
	}

	get r() { return this.Color.R; }

	get g() { return this.Color.G; }

	get b() { return this.Color.B; }

	$text() { return this.Name; }

	$eq(b) { return b instanceof BrickColor && this.Number === b.Number; }
}
methods(BrickColor, 'BrickColor', {});
function nearestBrick(c) {
	const away = ([, r, g, b]) => (r / 255 - c.R) ** 2 + (g / 255 - c.G) ** 2 + (b / 255 - c.B) ** 2;
	return new BrickColor(Object.keys(PALETTE).reduce((a, b) => (away(PALETTE[b]) < away(PALETTE[a]) ? b : a)));
}
const brickByName = (name) => new BrickColor(Object.keys(PALETTE).find((k) => PALETTE[k][0] === name) || 194);
const brickFunctions = {
	new(a, g, b) {
		if (a instanceof Color3) return nearestBrick(a);
		if (typeof a === 'string') return brickByName(a);
		return b === undefined ? new BrickColor(a in PALETTE ? a : 194) : nearestBrick(new Color3(a, g, b));
	},
	White: () => new BrickColor(1), Black: () => new BrickColor(26), Red: () => new BrickColor(21), Blue: () => new BrickColor(23),
	Green: () => new BrickColor(28), Yellow: () => new BrickColor(24), Gray: () => new BrickColor(194), DarkGray: () => new BrickColor(199),
};

//==========================================================================
// UDim, UDim2, Rect, ranges and sequences
//==========================================================================
class UDim extends Datatype {
	constructor(scale, offset) {
		super();
		this.Scale = f32(scale);
		this.Offset = Math.trunc(offset) + 0;
	}

	$text() { return `${g9(this.Scale)}, ${this.Offset}`; }

	$eq(b) { return b instanceof UDim && this.Scale === b.Scale && this.Offset === b.Offset; }

	$add(a, b) { return a instanceof UDim && b instanceof UDim ? new UDim(a.Scale + b.Scale, a.Offset + b.Offset) : undefined; }

	$sub(a, b) { return a instanceof UDim && b instanceof UDim ? new UDim(a.Scale - b.Scale, a.Offset - b.Offset) : undefined; }

	$unm(a) { return new UDim(-a.Scale, -a.Offset); }
}
methods(UDim, 'UDim', {});
class UDim2 extends Datatype {
	constructor(x, y) {
		super();
		this.X = x;
		this.Y = y;
	}

	get Width() { return this.X; }

	get Height() { return this.Y; }

	$text() { return `{${this.X.$text()}}, {${this.Y.$text()}}`; }

	$eq(b) { return b instanceof UDim2 && this.X.$eq(b.X) && this.Y.$eq(b.Y); }

	$add(a, b) { return a instanceof UDim2 && b instanceof UDim2 ? new UDim2(a.X.$add(a.X, b.X), a.Y.$add(a.Y, b.Y)) : undefined; }

	$sub(a, b) { return a instanceof UDim2 && b instanceof UDim2 ? new UDim2(a.X.$sub(a.X, b.X), a.Y.$sub(a.Y, b.Y)) : undefined; }

	$unm(a) { return new UDim2(a.X.$unm(a.X), a.Y.$unm(a.Y)); }
}
const lerpUDim = (a, b, t) => new UDim(a.Scale + (b.Scale - a.Scale) * t, Math.round(a.Offset + (b.Offset - a.Offset) * t));
methods(UDim2, 'UDim2', {
	Lerp: (a, b, t) => { need(UDim2, b, 1, 'Lerp'); t = checkNumber(t, 2, 'Lerp'); return new UDim2(lerpUDim(a.X, b.X, t), lerpUDim(a.Y, b.Y, t)); },
});
const udim2 = (xs, xo, ys, yo) => new UDim2(new UDim(xs, xo), new UDim(ys, yo));

class Rect extends Datatype {
	constructor(min, max) {
		super();
		this.Min = min;
		this.Max = max;
	}

	get Width() { return f32(this.Max.X - this.Min.X); }

	get Height() { return f32(this.Max.Y - this.Min.Y); }

	$text() { return list9(this.Min.X, this.Min.Y, this.Max.X, this.Max.Y); }

	$eq(b) { return b instanceof Rect && this.Min.$eq(b.Min) && this.Max.$eq(b.Max); }
}
methods(Rect, 'Rect', {});

class NumberRange extends Datatype {
	constructor(min, max) {
		super();
		this.Min = f32(min);
		this.Max = f32(max);
	}

	$text() { return `${g9(this.Min)} ${g9(this.Max)} `; }

	$eq(b) { return b instanceof NumberRange && this.Min === b.Min && this.Max === b.Max; }
}
methods(NumberRange, 'NumberRange', {});

class NumberSequenceKeypoint extends Datatype {
	constructor(time, value, envelope) {
		super();
		this.Time = f32(time);
		this.Value = f32(value);
		this.Envelope = f32(envelope);
	}

	$text() { return `${g9(this.Time)} ${g9(this.Value)} ${g9(this.Envelope)} `; }

	$eq(b) { return b instanceof NumberSequenceKeypoint && this.Time === b.Time && this.Value === b.Value && this.Envelope === b.Envelope; }
}
methods(NumberSequenceKeypoint, 'NumberSequenceKeypoint', {});
class ColorSequenceKeypoint extends Datatype {
	constructor(time, value) {
		super();
		this.Time = f32(time);
		this.Value = value;
	}

	$text() { return `${g9(this.Time)} ${g9(this.Value.R)} ${g9(this.Value.G)} ${g9(this.Value.B)} 0 `; }

	$eq(b) { return b instanceof ColorSequenceKeypoint && this.Time === b.Time && this.Value.$eq(b.Value); }
}
methods(ColorSequenceKeypoint, 'ColorSequenceKeypoint', {});

class Sequence extends Datatype {
	constructor(points) {
		super();
		this.$points = points;
	}

	get Keypoints() { return new LuaTable(this.$points.slice(), null); }

	$text() { return this.$points.map((p) => p.$text()).join(''); }

	$eq(b) { return b instanceof Sequence && this.$typeof === b.$typeof && this.$points.length === b.$points.length && this.$points.every((p, k) => p.$eq(b.$points[k])); }
}
delete Sequence.prototype.constructor;
class NumberSequence extends Sequence {}
class ColorSequence extends Sequence {}
methods(NumberSequence, 'NumberSequence', {});
methods(ColorSequence, 'ColorSequence', {});
/* The rules the engine holds a sequence to: 2 to 20 points, from 0 to 1, in order of time. */
function checkPoints(points, Point, name) {
	for (const p of points) if (!(p instanceof Point)) raise(`${name}.new(): table must be an array of ${name}Keypoints`);
	if (points.length < 2) raise(`${name}: requires at least 2 keypoints`);
	if (points.length > 20) raise(`${name}: too many keypoints (max 20)`);
	if (points[0].Time !== 0) raise(`${name} must start at time=0.0`);
	if (points[points.length - 1].Time !== 1) raise(`${name} must end at time=1.0`);
	for (let k = 1; k < points.length; k++) if (points[k].Time < points[k - 1].Time) raise(`${name}: keypoints must be ordered by time`);
	return points;
}
const numberSequence = (...points) => new NumberSequence(points.map(([t, v, e]) => new NumberSequenceKeypoint(t, v, e || 0)));

//==========================================================================
// Ray, regions, material, waypoint, font, tween info
//==========================================================================
class Ray extends Datatype {
	constructor(origin, direction) {
		super();
		this.Origin = origin;
		this.Direction = direction;
	}

	get Unit() { return new Ray(this.Origin, this.Direction.Unit); }

	$text() { return `{${this.Origin.$text()}}, {${this.Direction.$text()}}`; }

	$eq(b) { return b instanceof Ray && this.Origin.$eq(b.Origin) && this.Direction.$eq(b.Direction); }
}
function closestOnRay(ray, p) {
	const d = ray.Direction.Unit, o = ray.Origin;
	const t = Math.max(0, (p.X - o.X) * d.X + (p.Y - o.Y) * d.Y + (p.Z - o.Z) * d.Z);
	return new Vector3(o.X + d.X * t, o.Y + d.Y * t, o.Z + d.Z * t);
}
methods(Ray, 'Ray', {
	ClosestPoint: (ray, p) => closestOnRay(ray, need(Vector3, p, 1, 'ClosestPoint')),
	Distance(ray, p) { const c = closestOnRay(ray, need(Vector3, p, 1, 'Distance')); return c.$sub(c, p).Magnitude; },
});
class Region3 extends Datatype {
	constructor(min, max) {
		super();
		this.$min = min;
		this.$max = max;
		this.CFrame = new CFrame((min.X + max.X) / 2, (min.Y + max.Y) / 2, (min.Z + max.Z) / 2, 1, 0, 0, 0, 1, 0, 0, 0, 1);
		this.Size = new Vector3(max.X - min.X, max.Y - min.Y, max.Z - min.Z);
	}

	$text() { return `${this.CFrame.$text()}; ${this.Size.$text()}`; }

	$eq(b) { return b instanceof Region3 && this.$min.$eq(b.$min) && this.$max.$eq(b.$max); }
}
methods(Region3, 'Region3', {
	ExpandToGrid(r, grid) {
		grid = checkNumber(grid, 1, 'ExpandToGrid');
		const down = (v) => Math.floor(v / grid) * grid, up = (v) => Math.ceil(v / grid) * grid;
		return new Region3(new Vector3(down(r.$min.X), down(r.$min.Y), down(r.$min.Z)), new Vector3(up(r.$max.X), up(r.$max.Y), up(r.$max.Z)));
	},
});
class Region3int16 extends Datatype {
	constructor(min, max) {
		super();
		this.Min = min;
		this.Max = max;
	}

	$text() { return `${this.Min.$text()}; ${this.Max.$text()}`; }

	$eq(b) { return b instanceof Region3int16 && this.Min.$eq(b.Min) && this.Max.$eq(b.Max); }
}
methods(Region3int16, 'Region3int16', {});

class PhysicalProperties extends Datatype {
	constructor(density, friction, elasticity, frictionWeight, elasticityWeight) {
		super();
		this.Density = f32(density);
		this.Friction = f32(friction);
		this.Elasticity = f32(elasticity);
		this.FrictionWeight = f32(frictionWeight);
		this.ElasticityWeight = f32(elasticityWeight);
		this.AcousticAbsorption = 1;
	}

	$text() { return list9(this.Density, this.Friction, this.Elasticity, this.FrictionWeight, this.ElasticityWeight); }

	$eq(b) { return b instanceof PhysicalProperties && this.$text() === b.$text(); }
}
methods(PhysicalProperties, 'PhysicalProperties', {});
class PathWaypoint extends Datatype {
	constructor(position, action, label) {
		super();
		this.Position = position;
		this.Action = action;
		this.Label = label;
	}

	$text() { return `{${this.Position.$text()}}, ${this.Action.Name}, ${this.Label}`; }
}
methods(PathWaypoint, 'PathWaypoint', {});

class Font extends Datatype {
	constructor(family, weight, style) {
		super();
		this.Family = family;
		this.Weight = weight;
		this.Style = style;
	}

	get Bold() { return this.Weight.Value >= 600; }

	$text() { return `Font { Family = ${this.Family}, Weight = ${this.Weight.Name}, Style = ${this.Style.Name} }`; }

	$eq(b) { return b instanceof Font && this.Family === b.Family && this.Weight === b.Weight && this.Style === b.Style; }
}
methods(Font, 'Font', {});
const FONT_FILES = { // where the name of an Enum.Font is not that of its family file; then the weight and the style
	Legacy: ['LegacyArial'], ArialBold: ['Arial', 'Bold'], SourceSans: ['SourceSansPro'], SourceSansBold: ['SourceSansPro', 'Bold'],
	SourceSansSemibold: ['SourceSansPro', 'SemiBold'], SourceSansLight: ['SourceSansPro', 'Light'], SourceSansItalic: ['SourceSansPro', 'Regular', 'Italic'],
	Bodoni: ['AccanthisADFStd'], Garamond: ['Guru'], Cartoon: ['ComicNeueAngular'], Code: ['Inconsolata'], Highway: ['HighwayGothic'], SciFi: ['Zekton'],
	Arcade: ['PressStart2P'], Fantasy: ['Balthazar'], Antique: ['RomanAntique'], Gotham: ['GothamSSm'], GothamMedium: ['GothamSSm', 'Medium'],
	GothamSemibold: ['GothamSSm', 'Medium'], GothamBold: ['GothamSSm', 'Bold'], GothamBlack: ['GothamSSm', 'Heavy'], ArimoBold: ['Arimo', 'Bold'],
	BuilderSansMedium: ['BuilderSans', 'Medium'], BuilderSansBold: ['BuilderSans', 'Bold'], BuilderSansExtraBold: ['BuilderSans', 'ExtraBold'],
};
const family = (name) => `rbxasset://fonts/families/${name}.json`;
function fontOf(fontItem) {
	const [file, weight = 'Regular', style = 'Normal'] = FONT_FILES[fontItem.Name] || [fontItem.Name];
	return new Font(family(file), item('FontWeight', weight), item('FontStyle', style));
}

class TweenInfo extends Datatype {
	constructor(time, style, direction, count, reverses, delay) {
		super();
		this.Time = f32(time);
		this.EasingStyle = style;
		this.EasingDirection = direction;
		this.RepeatCount = count;
		this.Reverses = reverses;
		this.DelayTime = f32(delay);
	}

	$text() {
		return `Time:${g9(this.Time)} DelayTime:${g9(this.DelayTime)} RepeatCount:${this.RepeatCount} Reverses:${this.Reverses ? 'True' : 'False'} ` +
			`EasingDirection:${this.EasingDirection.Name} EasingStyle:${this.EasingStyle.Name}`;
	}
}
methods(TweenInfo, 'TweenInfo', {});

//==========================================================================
// Values that can be written to: the parameters of a ray cast and of an overlap test
//==========================================================================
class Params extends Datatype {
	constructor(type, fields) {
		super();
		Object.defineProperty(this, '$typeof', { value: type });
		Object.assign(this, fields);
	}

	$newindex(k, v) {
		if (typeof k !== 'string' || !Object.hasOwn(this, k)) raise(`${R.tostring(k)} is not a valid member of ${this.$typeof}`);
		if (k === 'FilterType') v = checkEnum('RaycastFilterType', v, 3, 'newindex');
		else if (typeof v !== typeof this[k]) raise(`invalid argument #3 (${typeOf(this[k])} expected, got ${typeOf(v)})`);
		this[k] = v;
	}
}
methods(Params, 'Params', {
	AddToFilter(self, what) {
		const more = what instanceof LuaTable ? what.arr : [what];
		self.FilterDescendantsInstances = new LuaTable([...self.FilterDescendantsInstances.arr, ...more], null);
		return EMPTY;
	},
});
const filter = () => ({
	FilterDescendantsInstances: table([]), FilterType: item('RaycastFilterType', 'Exclude'), CollisionGroup: 'Default', RespectCanCollide: false, BruteForceAllSlow: false,
});

/* What Workspace:Raycast gives; a test makes one with `place.hit({ Instance, Position, Normal, Distance })`. */
class RaycastResult extends Datatype {
	constructor({ Instance, Position = V0, Normal = VY, Material = item('Material', 'Plastic'), Distance = 0 }) {
		super();
		this.Instance = Instance;
		this.Position = Position;
		this.Normal = Normal;
		this.Material = Material;
		this.Distance = f32(Distance);
	}
}
methods(RaycastResult, 'RaycastResult', {});

//==========================================================================
// Random and DateTime
//==========================================================================
class RandomValue extends Datatype {
	constructor(pcg) {
		super();
		this.$pcg = pcg;
	}
}
methods(RandomValue, 'Random', {
	NextNumber(self, min, max) {
		const x = self.$pcg.float();
		if (min === undefined) return x;
		min = checkNumber(min, 1, 'NextNumber');
		return min + x * (checkNumber(max, 2, 'NextNumber') - min);
	},
	NextInteger(self, min, max) {
		min = checkInteger(min, 1, 'NextInteger');
		max = checkInteger(max, 2, 'NextInteger');
		return min <= max ? self.$pcg.integer(min, max) : self.$pcg.integer(max, min);
	},
	NextUnitVector(self) { // evenly over the sphere; Roblox does not say which numbers it uses for it
		const z = self.$pcg.float() * 2 - 1, a = self.$pcg.float() * 2 * Math.PI, r = Math.sqrt(1 - z * z);
		return new Vector3(r * Math.cos(a), r * Math.sin(a), z);
	},
	Shuffle(self, t) {
		const { arr } = R.checkTable(t, 1, 'Shuffle');
		if (t.frozen) raise('attempt to modify a readonly table');
		if (arr.includes(undefined)) raise('Table contains holes');
		for (let i = arr.length - 1; i > 0; i--) {
			const j = self.$pcg.integer(0, i);
			[arr[i], arr[j]] = [arr[j], arr[i]];
		}
		return EMPTY;
	},
	Clone: (self) => new RandomValue(self.$pcg.clone()),
});
function randomSeed(seed) {
	seed = Math.floor(checkNumber(seed, 1, 'new'));
	return Math.abs(seed) <= 2 ** 53 ? seed : 0;
}

class DateTime extends Datatype {
	constructor(ms) {
		super();
		this.UnixTimestampMillis = Math.trunc(ms);
		this.UnixTimestamp = Math.floor(ms / 1000);
	}

	$text() { return new Date(this.UnixTimestampMillis).toISOString().replace(/\.\d+Z$/, 'Z'); }

	$eq(b) { return b instanceof DateTime && this.UnixTimestampMillis === b.UnixTimestampMillis; }
}
const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const DAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
function dateParts(self) {
	const d = new Date(self.UnixTimestampMillis);
	return table({ Year: d.getUTCFullYear(), Month: d.getUTCMonth() + 1, Day: d.getUTCDate(), Hour: d.getUTCHours(), Minute: d.getUTCMinutes(), Second: d.getUTCSeconds(), Millisecond: d.getUTCMilliseconds() });
}
function formatDate(self, format) { // in English and in UTC, whatever place is asked for
	const d = new Date(self.UnixTimestampMillis);
	const two = (v) => String(v).padStart(2, '0');
	const h = d.getUTCHours(), h12 = h % 12 || 12;
	const parts = {
		YYYY: d.getUTCFullYear(), YY: two(d.getUTCFullYear() % 100), MMMM: MONTHS[d.getUTCMonth()], MMM: MONTHS[d.getUTCMonth()].slice(0, 3), MM: two(d.getUTCMonth() + 1), M: d.getUTCMonth() + 1,
		DD: two(d.getUTCDate()), D: d.getUTCDate(), dddd: DAYS[d.getUTCDay()], ddd: DAYS[d.getUTCDay()].slice(0, 3), HH: two(h), H: h, hh: two(h12), h: h12,
		mm: two(d.getUTCMinutes()), m: d.getUTCMinutes(), ss: two(d.getUTCSeconds()), s: d.getUTCSeconds(), SSS: String(d.getUTCMilliseconds()).padStart(3, '0'), A: h < 12 ? 'AM' : 'PM', a: h < 12 ? 'am' : 'pm',
		LT: `${h12}:${two(d.getUTCMinutes())} ${h < 12 ? 'AM' : 'PM'}`, L: `${two(d.getUTCMonth() + 1)}/${two(d.getUTCDate())}/${d.getUTCFullYear()}`, LL: `${MONTHS[d.getUTCMonth()]} ${d.getUTCDate()}, ${d.getUTCFullYear()}`,
	};
	return checkString(format, 1, 'FormatUniversalTime').replace(/YYYY|YY|M{1,4}|DD?|d{3,4}|HH?|hh?|mm?|ss?|SSS|LT|LL?|A|a/g, (k) => String(parts[k]));
}
methods(DateTime, 'DateTime', {
	ToUniversalTime: dateParts,
	ToLocalTime: dateParts,
	ToIsoDate: (self) => self.$text(),
	FormatUniversalTime: formatDate,
	FormatLocalTime: formatDate,
});
const fromParts = (year, month, day, hour, minute, second, ms) => new DateTime(Date.UTC(year === undefined ? 1970 : year, (month || 1) - 1, day || 1, hour || 0, minute || 0, second || 0, ms || 0));

//==========================================================================
// The tables of constructors
//==========================================================================
/* `host` belongs to one place: random (a Pcg, for the seeds of Random.new()) and now() in seconds since 1970. */
function datatypeGlobals(host) {
	const vector2 = (v, n, fname) => need(Vector2, v, n, fname);
	const all = {
		Vector3: {
			new: (x, y, z) => new Vector3(num(x, 1, 'new'), num(y, 2, 'new'), num(z, 3, 'new')),
			zero: V0, one: new Vector3(1, 1, 1), xAxis: VX, yAxis: VY, zAxis: VZ,
			FromNormalId: fromNormalId, fromNormalId, FromAxis: fromAxis, fromAxis,
			max: (...v) => Vector3.prototype.Max(...v), min: (...v) => Vector3.prototype.Min(...v),
		},
		Vector2: {
			new: (x, y) => new Vector2(num(x, 1, 'new'), num(y, 2, 'new')),
			zero: new Vector2(0, 0), one: new Vector2(1, 1), xAxis: new Vector2(1, 0), yAxis: new Vector2(0, 1),
			max: (...v) => Vector2.prototype.Max(...v), min: (...v) => Vector2.prototype.Min(...v),
		},
		Vector3int16: { new: (x, y, z) => new Vector3int16(num(x, 1, 'new'), num(y, 2, 'new'), num(z, 3, 'new')) },
		Vector2int16: { new: (x, y) => new Vector2int16(num(x, 1, 'new'), num(y, 2, 'new')) },
		CFrame: cframeFunctions,
		Color3: color3Functions,
		BrickColor: {
			...brickFunctions,
			random: () => new BrickColor(Object.keys(PALETTE)[host.random.integer(0, Object.keys(PALETTE).length - 1)]),
		},
		UDim: { new: (scale, offset) => new UDim(num(scale, 1, 'new'), num(offset, 2, 'new')) },
		UDim2: {
			new(a, b, c, d) {
				if (a instanceof UDim || b instanceof UDim) return new UDim2(need(UDim, a, 1, 'new'), need(UDim, b, 2, 'new'));
				return udim2(num(a, 1, 'new'), num(b, 2, 'new'), num(c, 3, 'new'), num(d, 4, 'new'));
			},
			fromScale: (x, y) => udim2(num(x, 1, 'fromScale'), 0, num(y, 2, 'fromScale'), 0),
			fromOffset: (x, y) => udim2(0, num(x, 1, 'fromOffset'), 0, num(y, 2, 'fromOffset')),
		},
		Rect: {
			new(a, b, c, d) {
				if (a instanceof Vector2) return new Rect(a, vector2(b, 2, 'new'));
				return new Rect(new Vector2(num(a, 1, 'new'), num(b, 2, 'new')), new Vector2(num(c, 3, 'new'), num(d, 4, 'new')));
			},
		},
		NumberRange: {
			new(min, max) {
				min = checkNumber(min, 1, 'new');
				max = optional(max, min, checkNumber, 2, 'new');
				return min > max ? raise('NumberRange: invalid range') : new NumberRange(min, max);
			},
		},
		NumberSequenceKeypoint: { new: (t, v, e) => new NumberSequenceKeypoint(checkNumber(t, 1, 'new'), checkNumber(v, 2, 'new'), num(e, 3, 'new')) },
		NumberSequence: {
			new(a, b) {
				if (a instanceof LuaTable) return new NumberSequence(checkPoints(a.arr.slice(), NumberSequenceKeypoint, 'NumberSequence'));
				a = checkNumber(a, 1, 'new');
				return numberSequence([0, a], [1, optional(b, a, checkNumber, 2, 'new')]);
			},
		},
		ColorSequenceKeypoint: { new: (t, v) => new ColorSequenceKeypoint(checkNumber(t, 1, 'new'), need(Color3, v, 2, 'new')) },
		ColorSequence: {
			new(a, b) {
				if (a instanceof LuaTable) return new ColorSequence(checkPoints(a.arr.slice(), ColorSequenceKeypoint, 'ColorSequence'));
				need(Color3, a, 1, 'new');
				return new ColorSequence([new ColorSequenceKeypoint(0, a), new ColorSequenceKeypoint(1, b === undefined ? a : need(Color3, b, 2, 'new'))]);
			},
		},
		Ray: { new: (o, d) => new Ray(need(Vector3, o, 1, 'new'), need(Vector3, d, 2, 'new')) },
		Region3: { new: (a, b) => new Region3(need(Vector3, a, 1, 'new'), need(Vector3, b, 2, 'new')) },
		Region3int16: { new: (a, b) => new Region3int16(need(Vector3int16, a, 1, 'new'), need(Vector3int16, b, 2, 'new')) },
		PhysicalProperties: {
			new(density, friction, elasticity, fw, ew) {
				if (density instanceof EnumItem) return new PhysicalProperties(0.7, 0.3, 0.5, 1, 1);
				return new PhysicalProperties(checkNumber(density, 1, 'new'), checkNumber(friction, 2, 'new'), checkNumber(elasticity, 3, 'new'), optional(fw, 1, checkNumber, 4, 'new'), optional(ew, 1, checkNumber, 5, 'new'));
			},
		},
		PathWaypoint: { new: (p, action, label) => new PathWaypoint(p === undefined ? V0 : need(Vector3, p, 1, 'new'), checkEnum('PathWaypointAction', action, 2, 'new', 'Walk'), optional(label, '', checkString, 3, 'new')) },
		Font: {
			new: (f, weight, style) => new Font(checkString(f, 1, 'new'), checkEnum('FontWeight', weight, 2, 'new', 'Regular'), checkEnum('FontStyle', style, 3, 'new', 'Normal')),
			fromEnum: (f) => fontOf(checkEnum('Font', f, 1, 'fromEnum')),
			fromName: (name, weight, style) => new Font(family(checkString(name, 1, 'fromName')), checkEnum('FontWeight', weight, 2, 'fromName', 'Regular'), checkEnum('FontStyle', style, 3, 'fromName', 'Normal')),
			fromId: (id, weight, style) => new Font(`rbxassetid://${checkInteger(id, 1, 'fromId')}`, checkEnum('FontWeight', weight, 2, 'fromId', 'Regular'), checkEnum('FontStyle', style, 3, 'fromId', 'Normal')),
		},
		TweenInfo: {
			new: (time, style, direction, count, reverses, delay) => new TweenInfo(optional(time, 1, checkNumber, 1, 'new'), checkEnum('EasingStyle', style, 2, 'new', 'Quad'),
				checkEnum('EasingDirection', direction, 3, 'new', 'Out'), optional(count, 0, checkInteger, 4, 'new'), R.truthy(reverses), optional(delay, 0, checkNumber, 6, 'new')),
		},
		RaycastParams: { new: () => new Params('RaycastParams', { ...filter(), IgnoreWater: false }) },
		OverlapParams: { new: () => new Params('OverlapParams', { ...filter(), MaxParts: 0, Tolerance: 0 }) },
		Random: { new: (seed) => new RandomValue(new Pcg(seed === undefined ? host.random.next() : randomSeed(seed))) },
		DateTime: {
			now: () => new DateTime(host.now() * 1000),
			fromUnixTimestamp: (s) => new DateTime(checkNumber(s, 1, 'fromUnixTimestamp') * 1000),
			fromUnixTimestampMillis: (ms) => new DateTime(checkNumber(ms, 1, 'fromUnixTimestampMillis')),
			fromUniversalTime: fromParts,
			fromLocalTime: fromParts,
			fromIsoDate(s) { const ms = Date.parse(checkString(s, 1, 'fromIsoDate')); return ms !== ms ? undefined : new DateTime(ms); },
		},
	};
	const out = { Enum };
	for (const k of Object.keys(all)) out[k] = R.libraryTable(all[k]);
	return out;
}

/* The value a property has when nobody has set it, from its short form in api.json. */
const ZERO_TIME = numberSequence([0, 0], [1, 0]);
function fromShort(type, v) {
	switch (type) {
		case 'Vector3': return v ? new Vector3(...v) : V0;
		case 'Vector2': return new Vector2(...(v || [0, 0]));
		case 'Vector3int16': return new Vector3int16(...(v || [0, 0, 0]));
		case 'CFrame': return v ? new CFrame(...v) : IDENTITY;
		case 'OptionalCFrame': return IDENTITY;
		case 'Color3': return new Color3(...(v || [0, 0, 0]));
		case 'UDim': return new UDim(...(v || [0, 0]));
		case 'UDim2': return udim2(...(v || [0, 0, 0, 0]));
		case 'Rect': { const r = v || [0, 0, 0, 0]; return new Rect(new Vector2(r[0], r[1]), new Vector2(r[2], r[3])); }
		case 'NumberRange': return new NumberRange(...(v || [0, 0]));
		case 'NumberSequence': return v ? numberSequence(...v) : ZERO_TIME;
		case 'ColorSequence': return new ColorSequence((v || [[0, 1, 1, 1], [1, 1, 1, 1]]).map(([t, r, g, b]) => new ColorSequenceKeypoint(t, new Color3(r, g, b))));
		case 'Font': return v ? new Font(v[0], item('FontWeight', v[1]), item('FontStyle', v[2])) : fontOf(item('Font', 'SourceSans'));
		case 'BrickColor': return new BrickColor(194);
		case 'Region3': return new Region3(V0, V0);
	}
	return undefined;
}

module.exports = {
	Enum, EnumItem, EnumType, item, toEnumItem, Vector3, Vector2, Vector3int16, Vector2int16, CFrame, Color3, BrickColor, UDim, UDim2, Rect, NumberRange,
	NumberSequence, NumberSequenceKeypoint, ColorSequence, ColorSequenceKeypoint, Ray, Region3, Region3int16, PhysicalProperties, PathWaypoint, Font,
	TweenInfo, Params, RaycastResult, RandomValue, DateTime, IDENTITY, V0, VX, VY, VZ, multiply, inverse, pointToWorld, pointToObject, vectorToWorld, vectorToObject,
	orthonormal, fromEuler, toEuler, lerp, lerpUDim, nearestBrick, datatypeGlobals, fromShort, need,
};

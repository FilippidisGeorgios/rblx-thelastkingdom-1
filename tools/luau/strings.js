'use strict';
/*
	strings.js - what the `string` and `utf8` libraries need: Lua patterns, string.format, numbers to text and back.

	A Luau string is a JavaScript string whose characters are bytes (0 to 255). `toText` and `fromText` go between that and
	ordinary JavaScript text.
*/

const isAscii = (s) => !/[^\x00-\x7f]/.test(s); // eslint-disable-line no-control-regex
const toText = (s) => (isAscii(s) ? s : Buffer.from(s, 'latin1').toString('utf8'));
const fromText = (s) => (isAscii(s) ? s : Buffer.from(s, 'utf8').toString('latin1'));

// Thrown here, turned into a Luau error by whoever called (runtime.js).
class PatternError extends Error {}
const fail = (message) => { throw new PatternError(message); };

//==========================================================================
// Patterns (after lstrlib.c)
//==========================================================================
const PERCENT = 37, OPEN = 91, CLOSE = 93, CARET = 94, DOLLAR = 36, DASH = 45;
const UNFINISHED = -1, POSITION = -2;
const MAX_CAPTURES = 32, MAX_DEPTH = 200;

function isClass(c, cl) { // `cl` is the letter after a %
	const lower = cl | 32;
	let is;
	switch (lower) {
		case 97: is = (c >= 97 && c <= 122) || (c >= 65 && c <= 90); break; // a
		case 99: is = c < 32 || c === 127; break; // c
		case 100: is = c >= 48 && c <= 57; break; // d
		case 103: is = c > 32 && c < 127; break; // g
		case 108: is = c >= 97 && c <= 122; break; // l
		case 112: is = (c >= 33 && c <= 47) || (c >= 58 && c <= 64) || (c >= 91 && c <= 96) || (c >= 123 && c <= 126); break; // p
		case 115: is = c === 32 || (c >= 9 && c <= 13); break; // s
		case 117: is = c >= 65 && c <= 90; break; // u
		case 119: is = (c >= 97 && c <= 122) || (c >= 65 && c <= 90) || (c >= 48 && c <= 57); break; // w
		case 120: is = (c >= 48 && c <= 57) || (c >= 97 && c <= 102) || (c >= 65 && c <= 70); break; // x
		case 122: is = c === 0; break; // z
		default: return cl === c;
	}
	return cl === lower ? is : !is; // a capital letter means "not"
}

class Matcher {
	constructor(src, pat) {
		this.src = src;
		this.pat = pat;
		this.depth = 0;
		this.level = 0;
		this.start = [];
		this.len = [];
	}

	// where the single class that begins at p ends
	classEnd(p) {
		const { pat } = this;
		const c = pat.charCodeAt(p++);
		if (c === PERCENT) {
			if (p >= pat.length) fail("malformed pattern (ends with '%')");
			return p + 1;
		}
		if (c === OPEN) {
			if (pat.charCodeAt(p) === CARET) p++;
			do {
				if (p >= pat.length) fail("malformed pattern (missing ']')");
				if (pat.charCodeAt(p++) === PERCENT && p < pat.length) p++;
			} while (pat.charCodeAt(p) !== CLOSE);
			return p + 1;
		}
		return p;
	}

	inSet(c, p, end) { // p at the '[', end at the ']'
		const { pat } = this;
		let yes = true;
		if (pat.charCodeAt(p + 1) === CARET) { yes = false; p++; }
		while (++p < end) {
			const one = pat.charCodeAt(p);
			if (one === PERCENT) {
				p++;
				if (isClass(c, pat.charCodeAt(p))) return yes;
			} else if (pat.charCodeAt(p + 1) === DASH && p + 2 < end) {
				p += 2;
				if (one <= c && c <= pat.charCodeAt(p)) return yes;
			} else if (one === c) return yes;
		}
		return !yes;
	}

	single(s, p, end) {
		if (s >= this.src.length) return false;
		const c = this.src.charCodeAt(s);
		switch (this.pat.charCodeAt(p)) {
			case 46: return true; // .
			case PERCENT: return isClass(c, this.pat.charCodeAt(p + 1));
			case OPEN: return this.inSet(c, p, end - 1);
			default: return this.pat.charCodeAt(p) === c;
		}
	}

	// where the match of the pattern from p, at s, ends; -1 when there is none
	match(s, p) {
		if (++this.depth > MAX_DEPTH) fail('pattern too complex');
		const e = this.go(s, p);
		this.depth--;
		return e;
	}

	go(s, p) {
		const { src, pat } = this;
		for (;;) {
			if (p >= pat.length) return s;
			switch (pat.charCodeAt(p)) {
				case 40: // (
					return pat.charCodeAt(p + 1) === 41 ? this.open(s, p + 2, POSITION) : this.open(s, p + 1, UNFINISHED);
				case 41: return this.close(s, p + 1); // )
				case DOLLAR:
					if (p + 1 === pat.length) return s === src.length ? s : -1;
					break;
				case PERCENT: {
					const next = pat.charCodeAt(p + 1);
					if (next === 98) { // %bxy
						s = this.balance(s, p + 2);
						if (s === -1) return -1;
						p += 4;
						continue;
					}
					if (next === 102) { // %f[set]
						p += 2;
						if (pat.charCodeAt(p) !== OPEN) fail("missing '[' after '%f' in pattern");
						const end = this.classEnd(p);
						const before = s === 0 ? 0 : src.charCodeAt(s - 1);
						const here = s < src.length ? src.charCodeAt(s) : 0;
						if (this.inSet(before, p, end - 1) || !this.inSet(here, p, end - 1)) return -1;
						p = end;
						continue;
					}
					if (next >= 48 && next <= 57) { // %1: the same text again
						const l = this.checkCapture(next);
						const len = this.len[l];
						if (src.length - s < len || src.substr(this.start[l], len) !== src.substr(s, len)) return -1;
						s += len;
						p += 2;
						continue;
					}
				}
			}
			const end = this.classEnd(p);
			switch (pat.charCodeAt(end)) {
				case 63: { // ?
					if (this.single(s, p, end)) {
						const e = this.match(s + 1, end + 1);
						if (e !== -1) return e;
					}
					p = end + 1;
					continue;
				}
				case 43: return this.single(s, p, end) ? this.most(s + 1, p, end) : -1; // +
				case 42: return this.most(s, p, end); // *
				case DASH: return this.least(s, p, end);
				default:
					if (!this.single(s, p, end)) return -1;
					s++;
					p = end;
			}
		}
	}

	most(s, p, end) {
		let i = 0;
		while (this.single(s + i, p, end)) i++;
		for (; i >= 0; i--) {
			const e = this.match(s + i, end + 1);
			if (e !== -1) return e;
		}
		return -1;
	}

	least(s, p, end) {
		for (;;) {
			const e = this.match(s, end + 1);
			if (e !== -1) return e;
			if (!this.single(s, p, end)) return -1;
			s++;
		}
	}

	open(s, p, what) {
		if (this.level >= MAX_CAPTURES) fail('too many captures');
		this.start[this.level] = s;
		this.len[this.level] = what;
		this.level++;
		const e = this.match(s, p);
		if (e === -1) this.level--;
		return e;
	}

	close(s, p) {
		let l = this.level - 1;
		while (l >= 0 && this.len[l] !== UNFINISHED) l--;
		if (l < 0) fail('invalid pattern capture');
		this.len[l] = s - this.start[l];
		const e = this.match(s, p);
		if (e === -1) this.len[l] = UNFINISHED;
		return e;
	}

	balance(s, p) {
		const { src, pat } = this;
		if (p + 1 >= pat.length) fail("malformed pattern (missing arguments to '%b')");
		if (s >= src.length || src.charCodeAt(s) !== pat.charCodeAt(p)) return -1;
		const b = pat.charCodeAt(p), e = pat.charCodeAt(p + 1);
		let depth = 1;
		while (++s < src.length) {
			const c = src.charCodeAt(s);
			if (c === e) { if (--depth === 0) return s + 1; } else if (c === b) depth++;
		}
		return -1;
	}

	checkCapture(digit) {
		const l = digit - 49;
		if (l < 0 || l >= this.level || this.len[l] === UNFINISHED) fail(`invalid capture index %${l + 1}`);
		return l;
	}

	capture(i, s, e) { // the i-th capture, or the whole match where there are none
		if (i >= this.level) {
			if (i !== 0) fail(`invalid capture index %${i + 1}`);
			return this.src.slice(s, e);
		}
		const len = this.len[i];
		if (len === UNFINISHED) fail('unfinished capture');
		return len === POSITION ? this.start[i] + 1 : this.src.substr(this.start[i], len);
	}

	captures(s, e, whole) { // all of them; with `whole`, the match itself when there are none
		const n = this.level === 0 && whole ? 1 : this.level;
		const out = [];
		for (let i = 0; i < n; i++) out.push(this.capture(i, s, e));
		return out;
	}
}

// a start position as string.find takes it: from 1, or from the end when negative
function startOf(init, length) {
	if (init === undefined) return 0;
	init = Math.trunc(init);
	if (init > 0) return init - 1;
	return init === 0 ? 0 : Math.max(0, length + init);
}

const NO_MAGIC = /^[^^$*+?.([%-]*$/;

function find(s, pattern, init, plain) {
	const from = startOf(init, s.length);
	if (from > s.length) return undefined;
	if (plain || NO_MAGIC.test(pattern)) {
		const at = s.indexOf(pattern, from);
		return at < 0 ? undefined : [at + 1, at + pattern.length];
	}
	return search(s, pattern, from, (m, a, e) => [a + 1, e, ...m.captures(a, e, false)]);
}

function match(s, pattern, init) {
	const from = startOf(init, s.length);
	if (from > s.length) return undefined;
	return search(s, pattern, from, (m, a, e) => m.captures(a, e, true));
}

function search(s, pattern, from, give) {
	const anchor = pattern.charCodeAt(0) === CARET;
	const m = new Matcher(s, pattern);
	for (let a = from; a <= s.length; a++) {
		m.level = 0;
		m.depth = 0;
		const e = m.match(a, anchor ? 1 : 0);
		if (e !== -1) return give(m, a, e);
		if (anchor) break;
	}
	return undefined;
}

function gmatch(s, pattern) { // a function that gives the next match, as an array, and undefined after the last
	let from = 0;
	return () => {
		for (let a = from; a <= s.length; a++) {
			const m = new Matcher(s, pattern);
			const e = m.match(a, 0);
			if (e !== -1) {
				from = e === a ? e + 1 : e;
				return m.captures(a, e, true);
			}
		}
		from = s.length + 1;
		return undefined;
	};
}

/*
	`replace(captures, whole)` gives the new text, or undefined to keep the old one. `template` is used instead when the
	replacement is a string.
*/
function gsub(s, pattern, template, replace, max) {
	const anchor = pattern.charCodeAt(0) === CARET;
	const p = anchor ? 1 : 0;
	const m = new Matcher(s, pattern);
	const plainTemplate = template !== null && template.indexOf('%') < 0;
	let at = 0, n = 0, out = '';
	while (n < max) {
		m.level = 0;
		m.depth = 0;
		const e = m.match(at, p);
		if (e !== -1) {
			n++;
			if (plainTemplate) out += template;
			else if (template !== null) out += fill(m, template, at, e);
			else {
				const whole = s.slice(at, e);
				const made = replace(m, at, e, whole);
				out += made === undefined ? whole : made;
			}
		}
		if (e !== -1 && e > at) at = e;
		else if (at < s.length) out += s[at++];
		else break;
		if (anchor) break;
	}
	return [out + s.slice(at), n];
}

function fill(m, template, s, e) {
	let out = '';
	for (let i = 0; i < template.length; i++) {
		if (template[i] !== '%') { out += template[i]; continue; }
		const c = template[++i];
		if (c === '%') out += '%';
		else if (c >= '0' && c <= '9') out += c === '0' ? m.src.slice(s, e) : String(m.capture(c.charCodeAt(0) - 49, s, e));
		else fail("invalid use of '%' in replacement string");
	}
	return out;
}

//==========================================================================
// Numbers and text
//==========================================================================
/*
	The shortest text that reads back as the same number, as Luau writes it: like JavaScript, but with at least two digits
	in an exponent, and with nan, inf and -0.
*/
function numberToString(x) {
	const s = String(x);
	if (x === 0) return 1 / x < 0 ? '-0' : '0';
	if (x !== x) return 'nan';
	if (x === Infinity) return 'inf';
	if (x === -Infinity) return '-inf';
	const e = s.indexOf('e');
	return e >= 0 && s.length - e === 3 ? s.slice(0, e + 2) + '0' + s.slice(e + 2) : s;
}

// Text to a number as tonumber does it; undefined when it is none. Without a base.
function stringToNumber(s) {
	const t = s.trim();
	if (/^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?$/.test(t)) return Number(t);
	const hex = /^([+-]?)0[xX]([0-9a-fA-F]+)$/.exec(t);
	if (hex) return (hex[1] === '-' ? -1 : 1) * Number(BigInt.asUintN(64, BigInt('0x' + hex[2])));
	const word = /^([+-]?)(inf|infinity|nan)$/i.exec(t); // strtod knows these words
	if (word) return word[2].toLowerCase() === 'nan' ? NaN : word[1] === '-' ? -Infinity : Infinity;
	return undefined;
}

// `x` with `digits` decimals, the way C writes it: exact, and halves go to the even neighbour
function fixed(x, digits) {
	const a = Math.abs(x);
	let s;
	if (a >= 1e21) s = BigInt(a).toString() + (digits > 0 ? '.' + '0'.repeat(digits) : '');
	else {
		s = a.toFixed(digits);
		const scaled = a * 10 ** digits;
		if (scaled - Math.floor(scaled) === 0.5) { // perhaps exactly half way, where JavaScript goes up
			const long = a.toFixed(Math.min(100, digits + 40));
			const dot = long.indexOf('.');
			const kept = long.slice(0, dot + (digits > 0 ? 1 + digits : 0));
			if (/^50*$/.test(long.slice(dot + 1 + digits)) && '02468'.includes(kept[kept.length - 1])) s = kept;
		}
	}
	return s;
}
// the same with an exponent: "1.50e+07"
function exponential(x, digits) {
	const a = Math.abs(x);
	let s = a.toExponential(digits);
	const long = a.toExponential(Math.min(100, digits + 40));
	const e = long.indexOf('e');
	const kept = long.slice(0, digits > 0 ? 2 + digits : 1);
	if (/^50*$/.test(long.slice(digits > 0 ? 2 + digits : 2, e)) && '02468'.includes(kept[kept.length - 1])) s = kept + long.slice(e);
	return s.replace(/e([+-])(\d)$/, 'e$10$2');
}
function general(x, precision, keepZeros) {
	const a = Math.abs(x);
	const p = precision === 0 ? 1 : precision;
	if (a === 0) return keepZeros && p > 1 ? '0.' + '0'.repeat(p - 1) : '0';
	const s = exponential(a, p - 1);
	const e = s.indexOf('e');
	const exponent = Number(s.slice(e + 1));
	const small = exponent < -4 || exponent >= p;
	let body = small ? s.slice(0, e) : fixed(a, p - 1 - exponent);
	if (!keepZeros && body.includes('.')) body = body.replace(/\.?0+$/, '');
	return small ? body + s.slice(e) : body;
}
const float9 = (x) => (x !== x ? 'nan' : x === Infinity ? 'inf' : x === -Infinity ? '-inf' : (x < 0 ? '-' : '') + general(x, 9, false)); // a float32 as Roblox writes it

function integerText(x) { // truncated towards zero, as a cast to a 64-bit integer
	if (x !== x || Math.abs(x) >= 2 ** 63) return '-9223372036854775808';
	const t = Math.trunc(x);
	return Math.abs(t) < 1e15 ? String(t === 0 ? 0 : t) : BigInt(t).toString();
}

/*
	string.format. `take(kind)` hands over the next argument, checked and converted: 'n' a number, 's' a string, '*'
	anything as text.
*/
const SPEC = /^([-+ #0]*)(\d*)(?:(\.)(\d*))?(.)/s;
function format(fmt, take) {
	let out = '';
	let i = 0;
	for (;;) {
		const at = fmt.indexOf('%', i);
		if (at < 0) return out + fmt.slice(i);
		out += fmt.slice(i, at);
		i = at + 1;
		if (fmt[i] === '%') { out += '%'; i++; continue; }
		if (fmt[i] === '*') { out += take('*'); i++; continue; }
		const spec = SPEC.exec(fmt.slice(i));
		if (!spec) fail(`invalid option '%${fmt.slice(i)}' to 'format'`);
		const [all, flags, widthText, dot, precisionText, option] = spec;
		if (flags.length > 5) fail('invalid format (repeated flags)');
		if (widthText.length > 2 || (precisionText || '').length > 2) fail('invalid format (width or precision too long)');
		i += all.length;
		const width = widthText === '' ? 0 : Number(widthText);
		const precision = dot ? Number(precisionText || 0) : undefined;
		let sign = '', body = '', number = true;
		switch (option) {
			case 'd': case 'i': {
				const t = integerText(take('n'));
				sign = t[0] === '-' ? '-' : flags.includes('+') ? '+' : flags.includes(' ') ? ' ' : '';
				body = t.replace('-', '');
				if (precision !== undefined) body = precision === 0 && body === '0' ? '' : body.padStart(precision, '0');
				break;
			}
			case 'u': case 'o': case 'x': case 'X': {
				const v = take('n');
				const big = BigInt.asUintN(64, v !== v || Math.abs(v) === Infinity ? 1n << 63n : BigInt(Math.trunc(v)));
				body = big.toString(option === 'u' ? 10 : option === 'o' ? 8 : 16);
				if (precision !== undefined) body = body.padStart(precision, '0');
				if (flags.includes('#') && big !== 0n) body = (option === 'o' ? '0' : option === 'u' ? '' : '0x') + body;
				if (option === 'X') body = body.toUpperCase();
				break;
			}
			case 'e': case 'E': case 'f': case 'F': case 'g': case 'G': {
				const v = take('n');
				sign = v < 0 || Object.is(v, -0) ? '-' : flags.includes('+') ? '+' : flags.includes(' ') ? ' ' : '';
				const p = precision === undefined ? 6 : precision;
				if (v !== v) { body = 'nan'; number = false; }
				else if (Math.abs(v) === Infinity) { body = 'inf'; number = false; }
				else body = option === 'f' || option === 'F' ? fixed(v, p) : option === 'e' || option === 'E' ? exponential(v, p) : general(v, p, flags.includes('#'));
				if (option === 'E' || option === 'G' || option === 'F') body = body.toUpperCase();
				break;
			}
			case 'c': number = false; body = String.fromCharCode(take('n') & 255); break;
			case 's':
				number = false;
				body = take('s');
				if (precision !== undefined) body = body.slice(0, precision);
				break;
			case 'q':
				out += '"' + take('s').replace(/["\\\n]/g, '\\$&').replace(/\r/g, '\\r').replace(/\0/g, '\\000') + '"';
				continue;
			default: fail(`invalid option '%${option}' to 'format'`);
		}
		const room = width - sign.length - body.length;
		if (room <= 0) out += sign + body;
		else if (flags.includes('-')) out += sign + body + ' '.repeat(room);
		else if (number && flags.includes('0') && !(precision !== undefined && 'diuoxX'.includes(option))) out += sign + '0'.repeat(room) + body;
		else out += ' '.repeat(room) + sign + body;
	}
}

//==========================================================================
// UTF-8
//==========================================================================
const charBytes = (cp) => {
	if (cp < 0x80) return String.fromCharCode(cp);
	if (cp < 0x800) return String.fromCharCode(0xC0 | (cp >> 6), 0x80 | (cp & 63));
	if (cp < 0x10000) return String.fromCharCode(0xE0 | (cp >> 12), 0x80 | ((cp >> 6) & 63), 0x80 | (cp & 63));
	return String.fromCharCode(0xF0 | (cp >> 18), 0x80 | ((cp >> 12) & 63), 0x80 | ((cp >> 6) & 63), 0x80 | (cp & 63));
};
// the character that begins at byte i: [code point, bytes], or null when it is not UTF-8
function decodeAt(s, i) {
	const c = s.charCodeAt(i);
	if (c < 0x80) return [c, 1];
	const n = c >= 0xF0 && c < 0xF8 ? 4 : c >= 0xE0 && c < 0xF0 ? 3 : c >= 0xC0 && c < 0xE0 ? 2 : 0;
	if (n === 0 || i + n > s.length) return null;
	let cp = c & (0xFF >> (n + 1));
	for (let k = 1; k < n; k++) {
		const b = s.charCodeAt(i + k);
		if ((b & 0xC0) !== 0x80) return null;
		cp = (cp << 6) | (b & 63);
	}
	const smallest = [0, 0, 0x80, 0x800, 0x10000][n];
	if (cp < smallest || cp > 0x10FFFF || (cp >= 0xD800 && cp <= 0xDFFF)) return null;
	return [cp, n];
}

module.exports = {
	PatternError, find, match, gmatch, gsub, format, numberToString, stringToNumber, float9, charBytes, decodeAt, toText, fromText,
};

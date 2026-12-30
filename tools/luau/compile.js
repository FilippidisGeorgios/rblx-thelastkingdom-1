'use strict';
/*
	compile.js - Luau to JavaScript.

	compile(source, { chunk, luauNames }) -> { code, lines, functions }

	Three passes: a lexer, a parser that also resolves which name means which local, and a generator. Types are read and
	thrown away.

	HOW YIELDING WORKS. A Luau function may yield anywhere below it (`task.wait` ten calls deep), so a function becomes a
	JavaScript generator function and calls another one with `yield*`. That costs about 45 ns a call, so a function that
	provably cannot yield (it only calls library functions and other such functions) becomes a plain function instead.
	Method calls with the names of engine methods that never yield (`:Dot`, `:FindFirstChild`, PLAIN_METHODS below) count
	as "cannot yield" unless some Luau file of the project defines a function of that name (`luauNames`).

	VALUES. nil is `undefined`; booleans, numbers and functions are themselves; a string is a JavaScript string whose
	characters are BYTES (so `#"é"` is 2, as in Luau); a table is a LuaTable (runtime.js). One value is returned as itself,
	none or several as a JavaScript array, which is never a Luau value.

	LINES. A line of the output only holds code of ONE Luau line; `lines[n]` says which. That is how errors get the line
	of the source.
*/

const KEYWORDS = new Set([
	'and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function', 'if', 'in', 'local', 'nil', 'not', 'or',
	'repeat', 'return', 'then', 'true', 'until', 'while',
]);

class LuauSyntaxError extends Error {
	constructor(chunk, line, message) {
		super(`${chunk}:${line}: ${message}`);
		this.name = 'LuauSyntaxError';
		this.chunk = chunk;
		this.line = line;
	}
}

//==========================================================================
// Lexer
//==========================================================================
// token types
const EOF = 0, NAME = 1, SYM = 2, NUM = 3, STR = 4, INTERP = 5;

const isDigit = (c) => c >= 48 && c <= 57;
const isHex = (c) => (c >= 48 && c <= 57) || (c >= 97 && c <= 102) || (c >= 65 && c <= 70);
const isNameStart = (c) => (c >= 97 && c <= 122) || (c >= 65 && c <= 90) || c === 95;
const isNamePart = (c) => isNameStart(c) || isDigit(c);

// UTF-8 bytes of a code point, as a byte string
function utf8Bytes(cp) {
	return Buffer.from(String.fromCodePoint(cp), 'utf8').toString('latin1');
}

/*
	Tokens of `src` from `i` on, as three arrays (type, value, line). With `inBraces` it stops after the `}` that closes an
	interpolated string's `{`.
*/
function lex(src, chunk, i, line, inBraces) {
	const tt = [], tv = [], tl = [];
	const n = src.length;
	let depth = 0;
	const fail = (message) => { throw new LuauSyntaxError(chunk, line, message); };
	const push = (t, v) => { tt.push(t); tv.push(v); tl.push(line); };

	// the number of '=' of a long bracket that opens at `at`, or -1
	function longBracket(at) {
		let k = at + 1;
		while (src.charCodeAt(k) === 61) k++;
		return src.charCodeAt(k) === 91 ? k - at - 1 : -1;
	}
	function readLong(level) {
		i += level + 2;
		if (src.charCodeAt(i) === 13) i++;
		if (src.charCodeAt(i) === 10) { i++; line++; }
		const close = ']' + '='.repeat(level) + ']';
		const e = src.indexOf(close, i);
		if (e < 0) fail('unfinished long string or comment');
		const s = src.slice(i, e);
		i = e + close.length;
		return s;
	}
	function countLines(s) {
		for (let k = s.indexOf('\n'); k >= 0; k = s.indexOf('\n', k + 1)) line++;
	}
	// after a backslash; returns the bytes it stands for
	function escape() {
		const c = src[i++];
		switch (c) {
			case 'n': return '\n';
			case 't': return '\t';
			case 'r': return '\r';
			case 'a': return '\x07';
			case 'b': return '\b';
			case 'f': return '\f';
			case 'v': return '\v';
			case '\r': if (src[i] === '\n') i++; line++; return '\n';
			case '\n': line++; return '\n';
			case 'x': {
				const h = src.slice(i, i + 2);
				if (!/^[0-9a-fA-F]{2}$/.test(h)) fail('malformed escape sequence');
				i += 2;
				return String.fromCharCode(parseInt(h, 16));
			}
			case 'u': {
				const e = src.indexOf('}', i);
				if (src[i] !== '{' || e < 0) fail('malformed escape sequence');
				const cp = parseInt(src.slice(i + 1, e), 16);
				i = e + 1;
				return utf8Bytes(cp);
			}
			case 'z':
				while (i < n && /\s/.test(src[i])) { if (src[i] === '\n') line++; i++; }
				return '';
			default:
				if (c >= '0' && c <= '9') {
					let v = 0, k = 0;
					i--;
					while (k < 3 && isDigit(src.charCodeAt(i))) { v = v * 10 + (src.charCodeAt(i) - 48); i++; k++; }
					if (v > 255) fail('malformed escape sequence');
					return String.fromCharCode(v);
				}
				return c === undefined ? fail('unfinished string') : c;
		}
	}
	function readString(quote) {
		i++;
		let out = '', from = i;
		for (;;) {
			const c = src.charCodeAt(i);
			if (c === quote) break;
			if (i >= n || c === 10) fail('unfinished string');
			if (c === 92) {
				out += src.slice(from, i);
				i++;
				out += escape();
				from = i;
			} else i++;
		}
		out += src.slice(from, i);
		i++;
		return out;
	}
	function readInterp() {
		i++;
		const strs = [], exprs = [];
		let out = '', from = i;
		for (;;) {
			const c = src.charCodeAt(i);
			if (i >= n || c === 10) fail('unfinished interpolated string');
			if (c === 96) break;
			if (c === 92) {
				out += src.slice(from, i);
				i++;
				out += escape();
				from = i;
			} else if (c === 123) {
				out += src.slice(from, i);
				strs.push(out);
				out = '';
				const sub = lex(src, chunk, i + 1, line, true);
				exprs.push(sub);
				i = sub.i;
				line = sub.line;
				from = i;
			} else i++;
		}
		out += src.slice(from, i);
		strs.push(out);
		i++;
		return { strs, exprs };
	}
	function readNumber() {
		const from = i;
		const c1 = src.charCodeAt(i + 1) | 32;
		if (src.charCodeAt(i) === 48 && (c1 === 120 || c1 === 98)) {
			i += 2;
			while (isHex(src.charCodeAt(i)) || src.charCodeAt(i) === 95) i++;
			const text = src.slice(from, i).replace(/_/g, '');
			const digits = text.slice(2);
			if (!digits || (c1 === 98 && !/^[01]+$/.test(digits))) fail(`malformed number '${text}'`);
			return Number(BigInt(text));
		}
		while (isDigit(src.charCodeAt(i)) || src.charCodeAt(i) === 95) i++;
		if (src.charCodeAt(i) === 46 && src.charCodeAt(i + 1) !== 46) {
			i++;
			while (isDigit(src.charCodeAt(i)) || src.charCodeAt(i) === 95) i++;
		}
		if ((src.charCodeAt(i) | 32) === 101) {
			i++;
			if (src[i] === '+' || src[i] === '-') i++;
			while (isDigit(src.charCodeAt(i)) || src.charCodeAt(i) === 95) i++;
		}
		const text = src.slice(from, i).replace(/_/g, '');
		const v = Number(text);
		if (v !== v || isNameStart(src.charCodeAt(i))) fail(`malformed number '${text}${src[i] || ''}'`);
		return v;
	}

	while (i < n) {
		const c = src.charCodeAt(i);
		if (c === 10) { line++; i++; continue; }
		if (c === 32 || c === 9 || c === 13 || c === 12 || c === 11) { i++; continue; }
		if (isNameStart(c)) {
			const from = i++;
			while (isNamePart(src.charCodeAt(i))) i++;
			const word = src.slice(from, i);
			push(KEYWORDS.has(word) ? SYM : NAME, word);
			continue;
		}
		if (isDigit(c) || (c === 46 && isDigit(src.charCodeAt(i + 1)))) {
			push(NUM, 0);
			tv[tv.length - 1] = readNumber();
			continue;
		}
		if (c === 45 && src.charCodeAt(i + 1) === 45) { // a comment
			i += 2;
			if (src.charCodeAt(i) === 91) {
				const level = longBracket(i);
				if (level >= 0) { countLines(readLong(level)); continue; }
			}
			const e = src.indexOf('\n', i);
			i = e < 0 ? n : e;
			continue;
		}
		if (c === 34 || c === 39) {
			push(STR, '');
			tv[tv.length - 1] = readString(c);
			continue;
		}
		if (c === 96) {
			push(INTERP, null);
			tv[tv.length - 1] = readInterp();
			continue;
		}
		if (c === 91) {
			const level = longBracket(i);
			if (level >= 0) {
				push(STR, '');
				const s = readLong(level);
				tv[tv.length - 1] = s.indexOf('\r') < 0 ? s : s.replace(/\r\n/g, '\n');
				countLines(s);
				continue;
			}
		}
		if (inBraces) {
			if (c === 123) depth++;
			else if (c === 125) {
				if (depth === 0) { i++; push(EOF, null); return { tt, tv, tl, i, line }; }
				depth--;
			}
		}
		// symbols, the longest first
		const three = src.substr(i, 3), two = three.slice(0, 2);
		if (three === '...' || three === '//=' || three === '..=') { push(SYM, three); i += 3; continue; }
		if (two === '..' || two === '==' || two === '~=' || two === '<=' || two === '>=' || two === '::' || two === '->' ||
			two === '//' || two === '+=' || two === '-=' || two === '*=' || two === '/=' || two === '%=' || two === '^=') {
			push(SYM, two);
			i += 2;
			continue;
		}
		if ('+-*/%^#<>=(){}[];:,.|&?@!'.indexOf(src[i]) >= 0) { push(SYM, src[i]); i++; continue; }
		fail(`unexpected symbol near '${src[i]}'`);
	}
	if (inBraces) fail('unfinished interpolated string');
	push(EOF, null);
	return { tt, tv, tl, i, line };
}

//==========================================================================
// Parser
//==========================================================================
const BINARY = { // operator: [left power, right power]
	'or': [1, 1], 'and': [2, 2],
	'<': [3, 3], '>': [3, 3], '<=': [3, 3], '>=': [3, 3], '~=': [3, 3], '==': [3, 3],
	'..': [5, 4], '+': [6, 6], '-': [6, 6],
	'*': [7, 7], '/': [7, 7], '//': [7, 7], '%': [7, 7], '^': [10, 9],
};
const UNARY_POWER = 8;
const COMPOUND = { '+=': '+', '-=': '-', '*=': '*', '/=': '/', '//=': '//', '%=': '%', '^=': '^', '..=': '..' };

/*
	The syntax tree. Expressions are { k: kind, line, ... }; names of locals are already symbols:
	{ name, js, fn (the function it belongs to), assigned, captured, defs (everything ever put in it), value }
*/
function parse(source, chunk) {
	let start = 0;
	if (source.startsWith('\xEF\xBB\xBF')) start = 3; // a byte order mark
	if (source.startsWith('#!', start)) start = source.indexOf('\n') < 0 ? source.length : source.indexOf('\n');
	let { tt, tv, tl } = lex(source, chunk, start, 1, false);
	let p = 0;
	let serial = 0;
	const functions = [];
	const symbols = [];
	const globals = new Set(); // the globals this chunk assigns
	let fn = null; // the function being read
	let scope = null;
	let loop = null;

	const fail = (message, at = p) => { throw new LuauSyntaxError(chunk, tl[at], message); };
	const near = () => tt[p] === EOF ? '<eof>' : tt[p] === STR ? '"' + tv[p] + '"' : String(tt[p] === INTERP ? '`' : tv[p]);
	const is = (s) => tt[p] === SYM && tv[p] === s;
	const isAt = (at, s) => tt[at] === SYM && tv[at] === s;
	const accept = (s) => { if (tt[p] === SYM && tv[p] === s) { p++; return true; } return false; };
	function expect(s, context) {
		if (!accept(s)) fail(`Expected '${s}'${context ? ` ${context}` : ''}, got '${near()}'`);
	}
	function name() {
		if (tt[p] !== NAME) fail(`Expected identifier, got '${near()}'`);
		return tv[p++];
	}

	//---------------------------------------------------------------- scopes
	const push = () => { scope = { vars: new Map(), parent: scope }; };
	const pop = () => { scope = scope.parent; };
	function declare(name, kind) {
		const sym = { name, js: `${name}$${++serial}`, fn, kind, assigned: false, captured: false, defs: [], value: null, ty: undefined };
		symbols.push(sym);
		scope.vars.set(name, sym);
		return sym;
	}
	function find(name) {
		for (let s = scope; s; s = s.parent) {
			const sym = s.vars.get(name);
			if (sym) return sym;
		}
		return null;
	}
	function nameExpr(name, line) {
		const sym = find(name);
		if (!sym) return { k: 'Global', name, line };
		if (sym.fn !== fn) sym.captured = true;
		return { k: 'Local', sym, line };
	}

	//---------------------------------------------------------------- types (read, not kept)
	function skipGenericNames() { // after '<' of a declaration: <T, U..., V = number>
		while (!is('>')) {
			name();
			accept('...');
			if (accept('=')) skipTypeOrPack();
			if (!accept(',')) break;
		}
		closeAngle();
	}
	function closeAngle() {
		if (accept('>')) return;
		if (is('>=')) { tv[p] = '='; return; } // `type A<T>= ...`
		fail(`Expected '>', got '${near()}'`);
	}
	function skipTypeArguments() { // after '<' of a use
		while (!is('>') && !is('>=')) {
			skipTypeOrPack();
			if (!accept(',')) break;
		}
		closeAngle();
	}
	function skipTypeOrPack() {
		if (accept('...')) { skipType(); return; }
		if (tt[p] === NAME && isAt(p + 1, '...')) { p += 2; return; }
		skipType();
	}
	function skipType() {
		if (is('|') || is('&')) p++;
		for (;;) {
			skipSimpleType();
			while (accept('?')) { /* optional */ }
			if (is('|') || is('&')) { p++; continue; }
			return;
		}
	}
	function skipReturnType() {
		if (is('(')) {
			// a list of types, or the parameters of a function type
			skipParenType();
			while (accept('?')) { /* optional */ }
			while (is('|') || is('&')) { p++; skipSimpleType(); while (accept('?')) { /* optional */ } }
			return;
		}
		skipTypeOrPack();
	}
	function skipParenType() {
		expect('(');
		while (!is(')')) {
			if (accept('...')) skipType();
			else if (tt[p] === NAME && isAt(p + 1, '...')) p += 2;
			else {
				if (tt[p] === NAME && isAt(p + 1, ':')) p += 2;
				skipType();
			}
			if (!accept(',')) break;
		}
		expect(')', 'to close a type');
		if (accept('->')) skipReturnType();
	}
	function skipSimpleType() {
		if (tt[p] === STR) { p++; return; }
		if (tt[p] === INTERP) { p++; return; }
		if (accept('nil') || accept('true') || accept('false')) return;
		if (is('{')) {
			p++;
			while (!is('}')) {
				if (tt[p] === NAME && (tv[p] === 'read' || tv[p] === 'write') && !isAt(p + 1, ':')) p++; // read name: T
				if (accept('[')) {
					skipType();
					expect(']');
					expect(':', 'in a table type');
					skipType();
				} else if (tt[p] === NAME && isAt(p + 1, ':')) {
					p += 2;
					skipType();
				} else skipType(); // an array type
				if (!accept(',') && !accept(';')) break;
			}
			expect('}', 'to close a table type');
			return;
		}
		if (accept('<')) { skipGenericNames(); skipParenType(); return; }
		if (is('(')) { skipParenType(); return; }
		if (tt[p] === NAME) {
			const word = tv[p++];
			if (word === 'typeof' && is('(')) {
				p++;
				quiet(expression);
				expect(')', 'to close typeof');
				return;
			}
			while (accept('.')) name();
			if (accept('<')) skipTypeArguments();
			return;
		}
		fail(`Expected type, got '${near()}'`);
	}
	// reads something that is not part of the program (the inside of a `typeof(...)` type): what it says about locals,
	// functions and captures is forgotten
	function quiet(read) {
		const functionCount = functions.length, symbolCount = symbols.length;
		const marks = [];
		for (let s = scope; s; s = s.parent) for (const sym of s.vars.values()) marks.push([sym, sym.captured, sym.assigned, sym.defs.length]);
		const vararg = fn.usesVararg;
		read();
		fn.usesVararg = vararg;
		functions.length = functionCount;
		symbols.length = symbolCount;
		for (const [sym, captured, assigned, count] of marks) { sym.captured = captured; sym.assigned = assigned; sym.defs.length = count; }
	}

	//---------------------------------------------------------------- expressions
	function expression(limit = 0) {
		const line = tl[p];
		let left;
		if (tt[p] === SYM && (tv[p] === 'not' || tv[p] === '-' || tv[p] === '#')) {
			const op = tv[p++];
			const e = expression(UNARY_POWER);
			left = op === '-' && e.k === 'Number' ? { k: 'Number', v: -e.v, line } : { k: 'Un', op, e, line };
		} else left = simple();
		for (;;) {
			if (tt[p] !== SYM) return left;
			const op = tv[p];
			const power = Object.hasOwn(BINARY, op) ? BINARY[op] : null;
			if (!power || power[0] <= limit) return left;
			const at = tl[p++];
			const right = expression(power[1]);
			if (op === 'and') left = { k: 'And', a: left, b: right, line: at };
			else if (op === 'or') left = { k: 'Or', a: left, b: right, line: at };
			else left = { k: 'Bin', op, a: left, b: right, line: at };
		}
	}
	function simple() {
		let e = simpleBase();
		while (accept('::')) { // a cast: only one value is left of a call
			skipType();
			if (e.k === 'Call' || e.k === 'Method' || e.k === 'Vararg') e = { k: 'Paren', e, line: e.line };
		}
		return e;
	}
	function simpleBase() {
		const line = tl[p];
		switch (tt[p]) {
			case NUM: return { k: 'Number', v: tv[p++], line };
			case STR: return { k: 'String', v: tv[p++], line };
			case INTERP: return interpolated(line);
			case SYM:
				switch (tv[p]) {
					case 'nil': p++; return { k: 'Nil', line };
					case 'true': p++; return { k: 'True', line };
					case 'false': p++; return { k: 'False', line };
					case '...':
						p++;
						if (!fn.vararg) fail("Cannot use '...' outside of a vararg function", p - 1);
						fn.usesVararg = true;
						return { k: 'Vararg', line };
					case '{': return tableConstructor();
					case 'function': p++; return functionBody('', line, false);
					case '@': skipAttributes(); expect('function'); return functionBody('', line, false);
					case 'if': return ifExpression();
				}
		}
		return suffixed();
	}
	function interpolated(line) {
		const { strs, exprs } = tv[p++];
		const saved = [tt, tv, tl, p];
		const parts = [];
		for (const sub of exprs) {
			tt = sub.tt; tv = sub.tv; tl = sub.tl; p = 0;
			if (tt[0] === EOF) fail('Malformed interpolated string, expected expression inside {}');
			parts.push(expression());
			if (tt[p] !== EOF) fail(`Malformed interpolated string, got '${near()}'`);
		}
		[tt, tv, tl, p] = saved;
		return strs.length === 1 ? { k: 'String', v: strs[0], line } : { k: 'Interp', strs, exprs: parts, line };
	}
	function ifExpression() {
		const line = tl[p];
		p++; // if, elseif
		const c = expression();
		expect('then', 'in an if expression');
		const a = expression();
		let b;
		if (is('elseif')) b = ifExpression();
		else { expect('else', 'in an if expression'); b = expression(); }
		return { k: 'IfElse', c, a, b, line };
	}
	function tableConstructor() {
		const line = tl[p];
		expect('{');
		const items = [];
		while (!is('}')) {
			const at = tl[p];
			if (is('[')) {
				p++;
				const key = expression();
				expect(']', 'in a table constructor');
				expect('=', 'in a table constructor');
				items.push(key.k === 'String' ? { t: 'named', key: key.v, value: named(key.v, expression()), line: at }
					: { t: 'keyed', key, value: expression(), line: at });
			} else if (tt[p] === NAME && isAt(p + 1, '=')) {
				const key = tv[p];
				p += 2;
				items.push({ t: 'named', key, value: named(key, expression()), line: at });
			} else items.push({ t: 'pos', value: expression(), line: at });
			if (!accept(',') && !accept(';')) break;
		}
		if (!is('}')) fail(`Expected '}' (to close '{' at line ${line}), got '${near()}'`);
		p++;
		return { k: 'Table', items, line };
	}
	function named(name, e) { // a function takes the name of what it is put in, for the tracebacks
		if (e.k === 'Function' && !e.fn.name) e.fn.name = name;
		return e;
	}
	function suffixed() {
		const line = tl[p];
		let e;
		if (accept('(')) {
			const inner = expression();
			expect(')', `(to close '(' at line ${line})`);
			e = inner.k === 'Call' || inner.k === 'Method' || inner.k === 'Vararg' ? { k: 'Paren', e: inner, line } : inner;
			e = e === inner ? { k: 'Paren', e: inner, line } : e;
		} else if (tt[p] === NAME) e = nameExpr(tv[p++], line);
		else fail(`Expected identifier when parsing expression, got '${near()}'`);
		for (;;) {
			const at = tl[p];
			if (tt[p] === STR || tt[p] === INTERP) {
				e = { k: 'Call', f: e, args: [simpleBase()], line: at };
				continue;
			}
			if (tt[p] !== SYM) return e;
			switch (tv[p]) {
				case '.': {
					p++;
					const at2 = tl[p];
					e = { k: 'Index', o: e, name: name(), line: at2 };
					break;
				}
				case '[': {
					p++;
					const key = expression();
					expect(']');
					e = key.k === 'String' ? { k: 'Index', o: e, name: key.v, line: at } : { k: 'IndexX', o: e, key, line: at };
					break;
				}
				case ':': {
					p++;
					const at2 = tl[p];
					const method = name();
					if (is('<') && isAt(p + 1, '<')) { p += 2; skipTypeArguments(); closeAngle(); }
					e = { k: 'Method', o: e, name: method, args: callArguments(), line: at2 };
					break;
				}
				case '(':
				case '{':
					e = { k: 'Call', f: e, args: callArguments(), line: at };
					break;
				case '<': // f<<T>>(x): the type is said outright
					if (!isAt(p + 1, '<')) return e;
					p += 2;
					skipTypeArguments();
					closeAngle();
					break;
				default: return e;
			}
		}
	}
	function callArguments() {
		if (tt[p] === STR || tt[p] === INTERP) return [simpleBase()];
		if (is('{')) return [tableConstructor()];
		const line = tl[p];
		expect('(', 'when parsing function call');
		const args = [];
		if (!is(')')) args.push(...expressionList());
		expect(')', `(to close '(' at line ${line})`);
		return args;
	}
	function expressionList() {
		const list = [expression()];
		while (accept(',')) list.push(expression());
		return list;
	}
	function skipAttributes() {
		while (accept('@')) {
			if (accept('[')) { // @[deprecated { use = "..." }]
				while (!is(']')) {
					name();
					if (accept('(')) { if (!is(')')) quiet(expressionList); expect(')'); }
					else if (is('{')) quiet(tableConstructor);
					else if (tt[p] === STR) p++;
					if (!accept(',')) break;
				}
				expect(']');
			} else name();
		}
	}
	function functionBody(fname, line, method) {
		const outer = fn, outerLoop = loop;
		const me = { name: fname, line, endLine: line, params: [], vararg: false, usesVararg: false, body: null, parent: outer, id: functions.length, plain: true, needs: [] };
		functions.push(me);
		fn = me;
		loop = null;
		push();
		if (method) me.params.push(param('self'));
		if (accept('<')) skipGenericNames();
		expect('(', 'when parsing function');
		if (!is(')')) {
			do {
				if (accept('...')) {
					me.vararg = true;
					if (accept(':')) skipTypeOrPack();
					break;
				}
				me.params.push(param(name()));
				if (accept(':')) skipType();
			} while (accept(','));
		}
		expect(')', 'when parsing function');
		if (accept(':')) skipReturnType();
		me.body = block();
		me.endLine = tl[p];
		if (!is('end')) fail(`Expected 'end' (to close 'function' at line ${line}), got '${near()}'`);
		p++;
		pop();
		fn = outer;
		loop = outerLoop;
		return { k: 'Function', fn: me, line };
	}
	function param(name) {
		const sym = declare(name, 'param');
		sym.defs.push(null);
		return sym;
	}

	//---------------------------------------------------------------- statements
	const blockEnds = () => tt[p] === EOF || (tt[p] === SYM && (tv[p] === 'end' || tv[p] === 'else' || tv[p] === 'elseif' || tv[p] === 'until'));
	function block() { // the caller opens and closes the scope
		const body = [];
		while (!blockEnds()) {
			const s = statement();
			if (s) body.push(s);
			accept(';');
			if (s && (s.k === 'Return' || s.k === 'Break' || s.k === 'Continue') && !blockEnds()) {
				fail(`Expected end of block after '${s.k.toLowerCase()}', got '${near()}'`);
			}
		}
		return body;
	}
	function scoped() {
		push();
		const body = block();
		pop();
		return body;
	}
	function statement() {
		const line = tl[p];
		if (tt[p] === SYM) {
			switch (tv[p]) {
				case ';': p++; return null;
				case 'if': return ifStatement(line);
				case 'while': {
					p++;
					const cond = expression();
					expect('do', 'when parsing while loop');
					const s = { k: 'While', cond, body: null, line };
					s.body = loopBody(s);
					close('while', line);
					return s;
				}
				case 'do': {
					p++;
					const body = scoped();
					close('do', line);
					return { k: 'Do', body, line };
				}
				case 'for': return forStatement(line);
				case 'repeat': {
					p++;
					const s = { k: 'Repeat', body: null, cond: null, line, hasContinue: false };
					const outer = loop;
					loop = s;
					push();
					s.body = block();
					if (!is('until')) fail(`Expected 'until' (to close 'repeat' at line ${line}), got '${near()}'`);
					p++;
					s.cond = expression(); // it sees the locals of the body
					pop();
					loop = outer;
					return s;
				}
				case 'function': return functionStatement(line);
				case '@': {
					skipAttributes();
					if (is('local')) return statement();
					return statement();
				}
				case 'local': p++; return localStatement(line);
				case 'return': {
					p++;
					const exprs = blockEnds() || is(';') ? [] : expressionList();
					return { k: 'Return', exprs, line };
				}
				case 'break':
					p++;
					if (!loop) fail('break statement must be inside a loop', p - 1);
					return { k: 'Break', line };
			}
		}
		if (tt[p] === NAME) {
			const word = tv[p];
			if (word === 'continue' && loop && !startsSuffix(p + 1)) {
				p++;
				loop.hasContinue = true;
				return { k: 'Continue', line };
			}
			if (word === 'type' && (tt[p + 1] === NAME || isAt(p + 1, 'function'))) { p++; return typeStatement(); }
			if (word === 'export' && tt[p + 1] === NAME && tv[p + 1] === 'type') { p += 2; return typeStatement(); }
			if (word === 'const' && (tt[p + 1] === NAME || isAt(p + 1, 'function'))) { p++; return localStatement(line); }
		}
		const e = suffixed();
		if (is('=') || is(',')) {
			const targets = [e];
			while (accept(',')) targets.push(suffixed());
			expect('=', 'when parsing assignment');
			const exprs = expressionList();
			targets.forEach((target, k) => assigned(target, k, exprs));
			if (targets.length === 1 && exprs.length === 1 && targets[0].k === 'Index') named(targets[0].name, exprs[0]);
			return { k: 'Assign', targets, exprs, line };
		}
		if (tt[p] === SYM && Object.hasOwn(COMPOUND, tv[p])) {
			const op = COMPOUND[tv[p++]];
			const value = expression();
			assigned(e, 0, [{ k: 'Bin', op, a: e, b: value, line }]);
			return { k: 'Compound', op, target: e, value, line };
		}
		if (e.k === 'Call' || e.k === 'Method') return { k: 'CallStat', call: e, line };
		return fail(`Incomplete statement: expected assignment or a function call, got '${near()}'`);
	}
	// does the token at `at` go on with an expression that began with a name?
	function startsSuffix(at) {
		if (tt[at] === STR || tt[at] === INTERP) return true;
		return tt[at] === SYM && (['=', ',', '(', '.', ':', '[', '{'].includes(tv[at]) || Object.hasOwn(COMPOUND, tv[at]));
	}
	function close(what, line) {
		if (!is('end')) fail(`Expected 'end' (to close '${what}' at line ${line}), got '${near()}'`);
		p++;
	}
	// remembers what is put in a local, so its type can be worked out
	function assigned(target, k, exprs) {
		if (target.k === 'Local') {
			target.sym.assigned = true;
			target.sym.defs.push(defOf(k, exprs));
		} else if (target.k === 'Global') globals.add(target.name);
		else if (target.k !== 'Index' && target.k !== 'IndexX') fail('Assigned expression must be a variable or a field');
	}
	const isMulti = (e) => e.k === 'Call' || e.k === 'Method' || e.k === 'Vararg';
	function defOf(k, exprs) {
		if (k < exprs.length) return exprs[k];
		return exprs.length > 0 && isMulti(exprs[exprs.length - 1]) ? null : { k: 'Nil', line: 0 };
	}
	function typeStatement() {
		if (accept('function')) { // a type function runs in the type checker, not here
			name();
			const count = functions.length, symbolCount = symbols.length;
			functionBody('', tl[p], false);
			functions.length = count;
			symbols.length = symbolCount;
			return null;
		}
		name();
		if (accept('<')) skipGenericNames();
		expect('=', 'when parsing type alias');
		skipType();
		return null;
	}
	function ifStatement(line) {
		const clauses = [];
		let otherwise = null;
		p++;
		let cond = expression();
		expect('then', 'when parsing if statement');
		clauses.push({ cond, body: scoped() });
		for (;;) {
			if (is('elseif')) {
				p++;
				cond = expression();
				expect('then', 'when parsing elseif statement');
				clauses.push({ cond, body: scoped() });
			} else if (accept('else')) {
				otherwise = scoped();
				close('if', line);
				break;
			} else { close('if', line); break; }
		}
		return { k: 'If', clauses, otherwise, line };
	}
	function loopBody(s, first) {
		const outer = loop;
		loop = s;
		push();
		if (first) first();
		const body = block();
		pop();
		loop = outer;
		return body;
	}
	function forStatement(line) {
		p++;
		const names = [name()];
		if (accept(':')) skipType();
		if (accept('=')) {
			const a = expression();
			expect(',', 'when parsing for loop');
			const b = expression();
			const c = accept(',') ? expression() : null;
			expect('do', 'when parsing for loop');
			const s = { k: 'NumFor', sym: null, a, b, c, body: null, line };
			s.body = loopBody(s, () => {
				s.sym = declare(names[0], 'for');
				s.sym.defs.push({ k: 'Number', v: 1, line });
			});
			close('for', line);
			return s;
		}
		while (accept(',')) {
			names.push(name());
			if (accept(':')) skipType();
		}
		expect('in', 'when parsing for loop');
		const exprs = expressionList();
		expect('do', 'when parsing for loop');
		const s = { k: 'GenFor', syms: null, exprs, body: null, line };
		s.body = loopBody(s, () => { s.syms = names.map((one) => { const sym = declare(one, 'forin'); sym.defs.push(null); return sym; }); });
		close('for', line);
		return s;
	}
	function functionStatement(line) {
		p++;
		const at = tl[p];
		const first = name();
		let target = nameExpr(first, at);
		let last = first, method = false;
		while (is('.') || is(':')) {
			const colon = tv[p++] === ':';
			const at2 = tl[p];
			last = name();
			target = { k: 'Index', o: target, name: last, line: at2 };
			if (colon) { method = true; break; }
		}
		const f = functionBody(last, line, method);
		assigned(target, 0, [f]);
		return { k: 'FunctionStat', target, f, line };
	}
	function localStatement(line) {
		if (accept('function')) {
			const sym = declare(name(), 'function');
			const f = functionBody(sym.name, line, false);
			sym.defs.push(f);
			sym.value = f;
			return { k: 'LocalFunction', sym, f, line };
		}
		const names = [];
		do {
			names.push(name());
			if (accept(':')) skipType();
		} while (accept(','));
		const exprs = accept('=') ? expressionList() : [];
		const syms = names.map((one, k) => { // declared after the values are read: `local x = x`
			const sym = declare(one, 'local');
			const def = defOf(k, exprs);
			sym.defs.push(def);
			sym.value = def && k < exprs.length ? def : null;
			if (def) named(one, def);
			return sym;
		});
		return { k: 'Local', syms, exprs, line };
	}

	const main = { name: '', line: 1, endLine: 0, params: [], vararg: true, usesVararg: false, body: null, parent: null, id: 0, plain: true, needs: [] };
	functions.push(main);
	fn = main;
	push();
	main.body = block();
	if (tt[p] !== EOF) fail(`Expected <eof>, got '${near()}'`);
	main.endLine = tl[p];
	return { main, functions, symbols, globals };
}

//==========================================================================
// What is known about the library
//==========================================================================
/*
	Library functions by "lib.name": what a call gives back ('n' a number, 's' a string, 'b' a boolean, 't' a table,
	'1' one value of any kind, 'm' none or several) and whether it may yield.
*/
const LIBRARY = new Map();
function library(lib, returns, names, yields = false) {
	for (const name of names.split(' ')) LIBRARY.set(lib ? `${lib}.${name}` : name, { returns, yields });
}
library('math', 'n', 'abs acos asin atan atan2 ceil clamp cos cosh deg exp floor fmod ldexp log log10 max min noise pow rad random round sign sin sinh sqrt tan tanh lerp map');
library('math', 'b', 'isnan isinf isfinite');
library('math', 'm', 'modf frexp randomseed');
library('string', 's', 'char format lower upper rep reverse sub');
library('string', 'n', 'len');
library('string', 't', 'split');
library('string', '1', 'gmatch pack packsize');
library('string', 'm', 'byte find gsub match unpack');
library('table', 's', 'concat');
library('table', 't', 'clone create freeze move pack');
library('table', 'b', 'isfrozen');
library('table', '1', 'find maxn getn');
library('table', 'm', 'insert remove sort clear unpack foreach foreachi');
library('bit32', 'n', 'arshift band bnot bor bxor byteswap countlz countrz extract lrotate lshift replace rrotate rshift');
library('bit32', 'b', 'btest');
library('os', 'n', 'clock difftime');
library('os', '1', 'time date');
library('utf8', 's', 'char');
library('utf8', 'm', 'codepoint codes len offset graphemes nfcnormalize nfdnormalize');
library('coroutine', '1', 'create wrap running status isyieldable');
library('coroutine', 'm', 'resume close');
library('coroutine', 'm', 'yield', true);
library('debug', 'm', 'info traceback profilebegin profileend setmemorycategory resetmemorycategory getmemorycategory');
library('task', '1', 'spawn defer delay');
library('task', 'm', 'cancel synchronize desynchronize');
library('task', '1', 'wait', true);
library('buffer', '1', 'create fromstring tostring len readi8 readu8 readi16 readu16 readi32 readu32 readf32 readf64 readstring readbits');
library('buffer', 'm', 'copy fill writei8 writeu8 writei16 writeu16 writei32 writeu32 writef32 writef64 writestring writebits');
library('', 's', 'tostring type typeof');
library('', 'b', 'rawequal');
library('', '1', 'tonumber rawget rawset rawlen setmetatable getmetatable newproxy getfenv setfenv collectgarbage gcinfo tick time elapsedTime ElapsedTime version Version settings UserSettings stats');
library('', 'm', 'assert error print warn select next pairs ipairs unpack loadstring spawn Spawn delay Delay printidentity');
library('', '1', 'require', true);
library('', 'm', 'pcall xpcall wait Wait', true);

// The tables of constructors: every function in them gives one value and never yields.
const DATATYPES = new Set([
	'Axes', 'BrickColor', 'CatalogSearchParams', 'CFrame', 'Color3', 'ColorSequence', 'ColorSequenceKeypoint', 'Content',
	'DateTime', 'DockWidgetPluginGuiInfo', 'Faces', 'FloatCurveKey', 'Font', 'Instance', 'NumberRange', 'NumberSequence',
	'NumberSequenceKeypoint', 'OverlapParams', 'Path2DControlPoint', 'PathWaypoint', 'PhysicalProperties', 'Random', 'Ray',
	'RaycastParams', 'Rect', 'Region3', 'Region3int16', 'RotationCurveKey', 'SharedTable', 'TweenInfo', 'UDim', 'UDim2',
	'ValueCurveKey', 'Vector2', 'Vector2int16', 'Vector3', 'Vector3int16', 'vector',
]);
const LIBRARIES = new Set(['math', 'string', 'table', 'bit32', 'os', 'utf8', 'coroutine', 'debug', 'task', 'buffer', ...DATATYPES]);

// Engine and string methods that never yield. A function whose only calls are these stays a plain one.
const PLAIN_METHODS = new Set((
	'Dot Cross Lerp Inverse Abs Ceil Floor Sign Max Min Angle FuzzyEq Orthonormalize ToWorldSpace ToObjectSpace ' +
	'PointToWorldSpace PointToObjectSpace VectorToWorldSpace VectorToObjectSpace GetComponents components ToEulerAngles ' +
	'ToEulerAnglesXYZ ToEulerAnglesYXZ ToOrientation ToAxisAngle ToHSV ToHex ExpandToGrid ' +
	'NextNumber NextInteger NextUnitVector ' +
	'format sub gsub find match gmatch lower upper rep reverse byte split len ' +
	'IsA FindFirstChild FindFirstChildOfClass FindFirstChildWhichIsA FindFirstAncestor FindFirstAncestorOfClass ' +
	'FindFirstAncestorWhichIsA FindFirstDescendant GetChildren GetDescendants IsDescendantOf IsAncestorOf GetFullName ' +
	'GetAttribute GetAttributes SetAttribute HasTag GetTags AddTag RemoveTag GetTagged GetPivot PivotTo GetBoundingBox ' +
	'GetExtentsSize GetPlayers GetPlayerFromCharacter GetPlayerByUserId GetEnumItems GetService GetServerTimeNow ' +
	'Raycast GetPropertyChangedSignal GetAttributeChangedSignal'
).split(' '));

//==========================================================================
// What is known about each value and each function
//==========================================================================
const ARITHMETIC = { '+': 'add', '-': 'sub', '*': 'mul', '/': 'div', '%': 'mod', '^': 'pow', '//': 'idiv' };

function analyse(tree, luauNames) {
	const { functions, symbols, main, globals } = tree;

	// a library function behind an expression: `math.sin`, or a local that is nothing else (`local V = Vector3.new`)
	function libraryOf(e) {
		if (e.k === 'Local') return !e.sym.assigned && e.sym.value && e.sym.value.k !== 'Local' ? libraryOf(e.sym.value) : null;
		if (e.k === 'Global') return LIBRARY.has(e.name) && !globals.has(e.name) ? { name: e.name, ...LIBRARY.get(e.name) } : null;
		if (e.k === 'Index' && e.o.k === 'Global' && LIBRARIES.has(e.o.name) && !globals.has(e.o.name)) {
			const full = `${e.o.name}.${e.name}`;
			if (LIBRARY.has(full)) return { name: full, ...LIBRARY.get(full) };
			if (DATATYPES.has(e.o.name)) return { name: full, returns: full === 'Color3.toHSV' ? 'm' : '1', yields: false };
		}
		return null;
	}
	// the function an expression always is, if that is certain
	function functionOf(e) {
		if (e.k === 'Function') return e.fn;
		if (e.k === 'Paren') return functionOf(e.e);
		if (e.k === 'Local' && !e.sym.assigned && e.sym.value && e.sym.value.k === 'Function') return e.sym.value.fn;
		return null;
	}

	//---------------------------------------------------------------- types of locals: 'n' 's' 'b' '0' nil, 't' table, 'f' function, '?' not known
	const join = (a, b) => (a === undefined ? b : b === undefined || a === b ? a : '?');
	const truthy = (t) => t === 'n' || t === 's' || t === 't' || t === 'f';
	function typeOf(e) {
		switch (e.k) {
			case 'Number': return 'n';
			case 'String': case 'Interp': return 's';
			case 'True': case 'False': return 'b';
			case 'Nil': return '0';
			case 'Function': return 'f';
			case 'Table': return 't';
			case 'Local': return e.sym.ty;
			case 'Paren': return typeOf(e.e);
			case 'Un': {
				if (e.op === 'not') return 'b';
				if (e.op === '#') return 'n';
				const t = typeOf(e.e);
				return t === 'n' || t === undefined ? t : '?';
			}
			case 'Bin': {
				if (e.op === '==' || e.op === '~=' || e.op === '<' || e.op === '>' || e.op === '<=' || e.op === '>=') return 'b';
				const a = typeOf(e.a), b = typeOf(e.b);
				if (e.op === '..') {
					if (a === undefined || b === undefined) return undefined;
					return (a === 's' || a === 'n') && (b === 's' || b === 'n') ? 's' : '?';
				}
				if (a === '?' || b === '?') return '?';
				if (a === undefined || b === undefined) return undefined;
				return a === 'n' && b === 'n' ? 'n' : '?';
			}
			case 'And': {
				const a = typeOf(e.a);
				if (a === undefined) return undefined;
				if (truthy(a)) return typeOf(e.b);
				return a === 'b' ? join('b', typeOf(e.b)) : a === '0' ? '0' : '?';
			}
			case 'Or': {
				const a = typeOf(e.a);
				if (a === undefined) return undefined;
				if (truthy(a)) return a;
				return a === 'b' ? join('b', typeOf(e.b)) : a === '0' ? typeOf(e.b) : '?';
			}
			case 'IfElse': return join(typeOf(e.a), typeOf(e.b));
			case 'Index': return e.o.k === 'Global' && e.o.name === 'math' && (e.name === 'pi' || e.name === 'huge') ? 'n' : '?';
			case 'Call': {
				const lib = libraryOf(e.f);
				return lib && lib.returns !== '1' && lib.returns !== 'm' ? lib.returns : '?';
			}
			default: return '?';
		}
	}
	// begin with "anything is possible yet" and take away until nothing changes
	for (let changed = true; changed;) {
		changed = false;
		for (const sym of symbols) {
			if (sym.ty === '?') continue;
			let t;
			for (const def of sym.defs) t = join(t, def ? typeOf(def) : '?');
			if (t !== sym.ty) { sym.ty = t; changed = true; }
		}
	}
	for (const sym of symbols) if (sym.ty === undefined) sym.ty = '?';

	//---------------------------------------------------------------- which functions can yield
	function callOf(e) { // what kind of call is this?
		if (e.k === 'Method') return { kind: 'method', safe: PLAIN_METHODS.has(e.name) && !luauNames.has(e.name) };
		const own = functionOf(e.f);
		if (own) return { kind: 'own', fn: own };
		const lib = libraryOf(e.f);
		if (lib) {
			// pcall of a function we can see: it yields only if that one does
			const guarded = (lib.name === 'pcall' || lib.name === 'xpcall') && e.args.length > 0 ? functionOf(e.args[0]) : null;
			return { kind: 'library', lib, guarded };
		}
		return { kind: 'unknown' };
	}
	function look(e, fn) {
		if (!e) return;
		switch (e.k) {
			case 'Un': case 'Paren': look(e.e, fn); break;
			case 'Bin': case 'And': case 'Or': look(e.a, fn); look(e.b, fn); break;
			case 'IfElse': look(e.c, fn); look(e.a, fn); look(e.b, fn); break;
			case 'Index': look(e.o, fn); break;
			case 'IndexX': look(e.o, fn); look(e.key, fn); break;
			case 'Interp': for (const x of e.exprs) look(x, fn); break;
			case 'Table': for (const item of e.items) { if (item.t === 'keyed') look(item.key, fn); look(item.value, fn); } break;
			case 'Function': lookBody(e.fn.body, e.fn); break;
			case 'Call': case 'Method': {
				const call = callOf(e);
				if (call.kind === 'unknown') fn.plain = false;
				else if (call.kind === 'method') { if (!call.safe) fn.plain = false; }
				else if (call.kind === 'own') fn.needs.push(call.fn);
				else if (call.guarded) fn.needs.push(call.guarded);
				else if (call.lib.yields) fn.plain = false;
				if (e.k === 'Method') look(e.o, fn); else look(e.f, fn);
				for (const x of e.args) look(x, fn);
			}
		}
	}
	function lookBody(body, fn) {
		for (const s of body) {
			switch (s.k) {
				case 'Local': case 'Return': for (const x of s.exprs) look(x, fn); break;
				case 'LocalFunction': look(s.f, fn); break;
				case 'FunctionStat': look(s.target, fn); look(s.f, fn); break;
				case 'Assign': for (const x of s.targets) look(x, fn); for (const x of s.exprs) look(x, fn); break;
				case 'Compound': look(s.target, fn); look(s.value, fn); break;
				case 'CallStat': look(s.call, fn); break;
				case 'Do': lookBody(s.body, fn); break;
				case 'While': look(s.cond, fn); lookBody(s.body, fn); break;
				case 'Repeat': lookBody(s.body, fn); look(s.cond, fn); break;
				case 'If':
					for (const c of s.clauses) { look(c.cond, fn); lookBody(c.body, fn); }
					if (s.otherwise) lookBody(s.otherwise, fn);
					break;
				case 'NumFor': look(s.a, fn); look(s.b, fn); look(s.c, fn); lookBody(s.body, fn); break;
				case 'GenFor': for (const x of s.exprs) look(x, fn); lookBody(s.body, fn); break;
			}
		}
	}
	lookBody(main.body, main);
	for (let changed = true; changed;) {
		changed = false;
		for (const fn of functions) if (fn.plain && fn.needs.some((other) => !other.plain)) { fn.plain = false; changed = true; }
	}
	return { typeOf, callOf, libraryOf, functionOf };
}

//==========================================================================
// Generator
//==========================================================================
const RUNTIME = [ // what the compiled code takes from the runtime
	'$T', '$D', '$N', '$add', '$sub', '$mul', '$div', '$mod', '$pow', '$idiv', '$unm', '$cat', '$len', '$eq', '$lt', '$le', '$gt',
	'$ge', '$ix', '$si', '$get', '$set', '$f', '$sp', '$cf', '$cm', '$iter', '$shape', '$ta', '$tk', '$drive', '$num',
	'$str', '$modn', '$pown', '$ns', '$pcall', '$xpcall',
];
const JS_WORDS = /^[A-Za-z_][A-Za-z0-9_]*$/;
const LINE = '\x01'; // marks "from here on it is this Luau line" in the generated text

function quote(s) { // a byte string as a JavaScript literal
	let out = '"';
	for (let i = 0; i < s.length; i++) {
		const c = s.charCodeAt(i);
		if (c === 34) out += '\\"';
		else if (c === 92) out += '\\\\';
		else if (c >= 32 && c < 127) out += s[i];
		else if (c === 10) out += '\\n';
		else out += '\\x' + (c < 16 ? '0' : '') + c.toString(16);
	}
	return out + '"';
}
// keys JavaScript would treat as numbers of an array: they cannot be fields of a record
const isIndexLike = (s) => s.length > 0 && s.charCodeAt(0) >= 48 && s.charCodeAt(0) <= 57;

function generate(tree, facts) {
	const { typeOf, callOf } = facts;
	const getters = new Map(), setters = new Map(), shapes = new Map(), imports = new Map(), enums = new Map();
	let unique = 0;
	let fn = null; // { plain, temps, free, usesResult }

	//---------------------------------------------------------------- small pieces
	const at = (line) => LINE + line + ';';
	function temp() {
		if (fn.free.length) return fn.free.pop();
		const t = `$${++fn.temps}`;
		return t;
	}
	const free = (t) => { fn.free.push(t); };
	function numbered(map, key, prefix) {
		let id = map.get(key);
		if (id === undefined) { id = `${prefix}${map.size}_${key.replace(/[^A-Za-z0-9_]/g, '').slice(0, 20)}`; map.set(key, id); }
		return id;
	}
	const getter = (name) => numbered(getters, name, '$g');
	const setter = (name) => numbered(setters, name, '$s');
	const imported = (path) => numbered(imports, path, '$i');
	const numberText = (v) => (v !== v ? 'NaN' : v === Infinity ? 'Infinity' : v === -Infinity ? '(-Infinity)' : v < 0 || Object.is(v, -0) ? `(${Object.is(v, -0) ? '-0' : v})` : String(v));

	const isMulti = (e) => e.k === 'Vararg' || ((e.k === 'Call' || e.k === 'Method') && !isSingle(e));
	function isSingle(e) { // a call known to give exactly one value
		if (e.k !== 'Call') return false;
		const call = callOf(e);
		return call.kind === 'library' && call.lib.returns !== 'm';
	}
	// can be written twice, or later, without a change of meaning
	const isSteady = (e) => e.k === 'Number' || e.k === 'String' || e.k === 'Nil' || e.k === 'True' || e.k === 'False' || (e.k === 'Local' && !e.sym.assigned);
	const pure = (e) => isSteady(e) || e.k === 'Local' || e.k === 'Function' || (e.k === 'Un' && pure(e.e)) ||
		(e.k === 'Index' && e.o.k === 'Global') || (e.k === 'Table' && e.items.every((item) => item.t !== 'keyed' && pure(item.value)));

	//---------------------------------------------------------------- expressions
	function expr(e) { // one value
		switch (e.k) {
			case 'Nil': return 'undefined';
			case 'True': return 'true';
			case 'False': return 'false';
			case 'Number': return numberText(e.v);
			case 'String': return quote(e.v);
			case 'Interp': return interpolated(e);
			case 'Vararg': return '$va[0]';
			case 'Function': return functionText(e.fn);
			case 'Local': return e.sym.js;
			case 'Global': return tree.globals.has(e.name) ? `$E.get(${quote(e.name)})` : imported(e.name);
			case 'Paren': return expr(e.e);
			case 'Index': return index(e);
			case 'IndexX': return `${at(e.line)}$ix(${expr(e.o)}, ${expr(e.key)})`;
			case 'Call': case 'Method': return isSingle(e) ? call(e) : `$f(${call(e)})`;
			case 'Table': return table(e);
			case 'IfElse': return `(${cond(e.c)} ? ${expr(e.a)} : ${expr(e.b)})`;
			case 'And': case 'Or': return logic(e);
			case 'Un': return unary(e);
			case 'Bin': return binary(e);
		}
		throw new Error('expression ' + e.k);
	}
	// everything it gives: a value, or an array of values
	function multi(e) {
		if (e.k === 'Vararg') return '$va';
		return e.k === 'Call' || e.k === 'Method' ? call(e) : expr(e);
	}
	// a JavaScript condition
	function cond(e) {
		switch (e.k) {
			case 'True': return 'true';
			case 'False': case 'Nil': return 'false';
			case 'Paren': return cond(e.e);
			case 'And': return `(${cond(e.a)} && ${cond(e.b)})`;
			case 'Or': return `(${cond(e.a)} || ${cond(e.b)})`;
			case 'Un': if (e.op === 'not') return `!${cond(e.e)}`; break;
		}
		if (typeOf(e) === 'b') return expr(e);
		if (e.k === 'Local') return `(${e.sym.js} !== undefined && ${e.sym.js} !== false)`;
		fn.usesResult = true;
		return `(($r = ${expr(e)}) !== undefined && $r !== false)`;
	}
	function logic(e) {
		if (typeOf(e.a) === 'b' && typeOf(e.b) === 'b') return cond(e);
		const t = isSteady(e.a) ? null : temp();
		const first = t || expr(e.a);
		const test = typeOf(e.a) === 'b' ? (t ? `(${t} = ${expr(e.a)})` : first)
			: `(${t ? `(${t} = ${expr(e.a)})` : first} !== undefined && ${first} !== false)`;
		if (t) free(t); // the second half may use it again: the first value is not needed then
		return e.k === 'And' ? `(${test} ? ${expr(e.b)} : ${first})` : `(${test} ? ${first} : ${expr(e.b)})`;
	}
	function unary(e) {
		if (e.op === 'not') return `!${cond(e.e)}`;
		if (e.op === '#') return `${at(e.line)}$len(${expr(e.e)})`;
		return typeOf(e.e) === 'n' ? `(-${expr(e.e)})` : `${at(e.line)}$unm(${expr(e.e)})`;
	}
	function binary(e) {
		const { op } = e;
		const ta = typeOf(e.a), tb = typeOf(e.b);
		const a = expr(e.a), b = expr(e.b);
		if (op === '==' || op === '~=') {
			// only two tables or two engine values can be equal without being the same
			const plain = 'nsb0f'.includes(ta) || 'nsb0f'.includes(tb);
			if (plain) return `(${a} ${op === '==' ? '===' : '!=='} ${b})`;
			return `${op === '==' ? '' : '!'}$eq(${a}, ${b})`;
		}
		const numbers = ta === 'n' && tb === 'n';
		if (op === '<' || op === '>' || op === '<=' || op === '>=') {
			if (numbers || (ta === 's' && tb === 's')) return `(${a} ${op} ${b})`;
			return `${at(e.line)}${{ '<': '$lt', '>': '$gt', '<=': '$le', '>=': '$ge' }[op]}(${a}, ${b})`;
		}
		if (op === '..') {
			const sa = ta === 's' ? a : ta === 'n' ? `$ns(${a})` : null, sb = tb === 's' ? b : tb === 'n' ? `$ns(${b})` : null;
			return sa && sb ? `(${sa} + ${sb})` : `${at(e.line)}$cat(${a}, ${b})`;
		}
		if (numbers) {
			switch (op) {
				case '+': case '-': case '*': case '/': return `(${a} ${op} ${b})`;
				case '//': return `Math.floor(${a} / ${b})`;
				case '%': return `$modn(${a}, ${b})`;
				case '^': return e.b.k === 'Number' && e.b.v === 2 && isSteady(e.a) ? `(${a} * ${a})` : `$pown(${a}, ${b})`;
			}
		}
		return `${at(e.line)}$${ARITHMETIC[op]}(${a}, ${b})`;
	}
	function interpolated(e) {
		let out = quote(e.strs[0]);
		e.exprs.forEach((x, k) => {
			out += ` + ${typeOf(x) === 's' ? expr(x) : `$str(${expr(x)})`}`;
			if (e.strs[k + 1]) out += ` + ${quote(e.strs[k + 1])}`;
		});
		return `(${out})`;
	}
	function index(e) {
		if (e.o.k === 'Global' && !tree.globals.has(e.o.name)) {
			if (e.o.name === 'math' && e.name === 'pi') return '3.141592653589793';
			if (e.o.name === 'math' && e.name === 'huge') return 'Infinity';
			if (LIBRARIES.has(e.o.name)) return imported(`${e.o.name}.${e.name}`);
		}
		// Enum.Material.Wood never changes: found once
		if (e.o.k === 'Index' && e.o.o.k === 'Global' && e.o.o.name === 'Enum') {
			const id = numbered(enums, `${e.o.name}.${e.name}`, '$e');
			return `(${id} === undefined ? ${id} = ${at(e.line)}${getter(e.name)}(${expr(e.o)}) : ${id})`;
		}
		return `${at(e.line)}${getter(e.name)}(${expr(e.o)})`;
	}

	//---------------------------------------------------------------- calls
	function args(list, self) { // the inside of the brackets of a call
		const out = self ? [self] : [];
		list.forEach((e, k) => {
			if (k === list.length - 1 && isMulti(e)) out.push(e.k === 'Vararg' ? '...$va' : `...$sp(${call(e)})`);
			else out.push(expr(e));
		});
		return out.join(', ');
	}
	// calls a function of which nothing is known; `f` is the name it is held by
	function dynamic(f, inside, line) {
		fn.usesResult = true;
		return `$r = ${line}${f}(${inside}), ${line}${f}.$g ? ${fn.plain ? '$drive($r)' : 'yield* $r'} : $r`;
	}
	function call(e) {
		const what = callOf(e);
		const line = at(e.line);
		if (e.k === 'Method') {
			const steady = isSteady(e.o) && e.o.k === 'Local';
			const o = steady ? e.o.sym.js : temp();
			const f = temp();
			const get = `${f} = ${line}${getter(e.name)}(${o})`;
			const code = `(${steady ? '' : `${o} = ${expr(e.o)}, `}${get}, typeof ${f} === "function" || (${f} = $cm(${o}, ${quote(e.name)}, ${f})), ${dynamic(f, args(e.args, o), line)})`;
			free(f);
			if (!steady) free(o);
			return code;
		}
		if (what.kind === 'own') {
			const f = e.f.k === 'Local' ? e.f.sym.js : `(${expr(e.f)})`;
			return what.fn.plain ? `${line}${f}(${args(e.args)})` : `${line}(yield* ${f}(${args(e.args)}))`;
		}
		if (what.kind === 'library') {
			const { lib } = what;
			if (what.guarded && what.guarded.plain) return `${line}$${lib.name}(${args(e.args)})`; // the guarded one cannot yield
			if (lib.name === 'select' && e.args.length === 2 && e.args[1].k === 'Vararg' && e.args[0].k === 'String' && e.args[0].v === '#') return '$va.length';
			return lib.yields ? `${line}(yield* ${expr(e.f)}(${args(e.args)}))` : `${line}${expr(e.f)}(${args(e.args)})`;
		}
		const f = temp();
		const code = `(${f} = ${expr(e.f)}, typeof ${f} === "function" || (${f} = $cf(${f})), ${dynamic(f, args(e.args), line)})`;
		free(f);
		return code;
	}

	//---------------------------------------------------------------- tables
	function table(e) {
		const { items } = e;
		if (items.length === 0) return 'new $T([], null)';
		const positional = items.filter((item) => item.t === 'pos');
		const named = items.filter((item) => item.t === 'named' && !isIndexLike(item.key));
		const keyed = items.filter((item) => item.t === 'keyed' || (item.t === 'named' && isIndexLike(item.key)));
		// the values are worked out group by group; where the order could be noticed, one by one instead
		const groups = (positional.length > 0) + (named.length > 0) + (keyed.length > 0);
		if (groups > 1 && items.filter((item) => !pure(item.value) || (item.t === 'keyed' && !pure(item.key))).length > 1) return oneByOne(items);
		const code = `new $T(${arrayText(positional)}, ${named.length ? record(named) : 'null'})`;
		if (keyed.length === 0) return code;
		return `$tk(${code}, ${keyed.map((item) => `${item.t === 'keyed' ? expr(item.key) : quote(item.key)}, ${expr(item.value)}`).join(', ')})`;
	}
	const neverNil = (e) => { const t = typeOf(e); return t !== '?' && t !== '0'; };
	function arrayText(positional) {
		if (positional.length === 0) return '[]';
		const last = positional[positional.length - 1].value;
		const parts = positional.map(({ value }) => (value === last && isMulti(value) ? (value.k === 'Vararg' ? '...$va' : `...$sp(${call(value)})`) : expr(value)));
		const code = `[${parts.join(', ')}]`;
		return neverNil(last) ? code : `$ta(${code})`; // no nils at the end of the array part
	}
	function record(named) {
		const keys = named.map((item) => item.key);
		const id = numbered(shapes, keys.join('\0'), '$k');
		return `new ${id}(${named.map((item) => expr(item.value)).join(', ')})`;
	}
	function oneByOne(items) {
		const t = temp();
		const steps = [`${t} = new $T([], null)`];
		let n = 0;
		items.forEach((item, k) => {
			if (item.t !== 'pos') steps.push(`$tk(${t}, ${item.t === 'keyed' ? expr(item.key) : quote(item.key)}, ${expr(item.value)})`);
			else if (k === items.length - 1 && isMulti(item.value)) steps.push(`$sp(${multi(item.value)}).forEach((v, k) => { $tk(${t}, ${n} + k + 1, v); })`);
			else steps.push(`$tk(${t}, ${++n}, ${expr(item.value)})`);
		});
		free(t);
		return `(${steps.join(', ')}, ${t})`;
	}

	//---------------------------------------------------------------- functions
	function functionText(f) {
		const outer = fn;
		fn = { plain: f.plain, temps: 0, free: [], usesResult: false };
		const params = f.params.map((sym) => sym.js);
		if (f.vararg) params.push('...$va');
		const body = statements(f.body);
		const last = f.body.length ? f.body[f.body.length - 1].k : '';
		const temps = [];
		for (let k = 1; k <= fn.temps; k++) temps.push(`$${k}`);
		if (fn.usesResult) temps.push('$r');
		const label = JS_WORDS.test(f.name) ? `${f.name}_` : '_';
		const code = `function${f.plain ? '' : '*'} ${label}(${params.join(', ')}) {${temps.length ? `let ${temps.join(', ')};` : ''}${body}${last === 'Return' ? '' : 'return $N;'}}`;
		fn = outer;
		return `${at(f.line)}${code}`;
	}

	//---------------------------------------------------------------- statements
	const statements = (body) => body.map((s) => statement(s)).join('');
	const word = (sym) => (sym.assigned ? 'let' : 'const');
	function statement(s) {
		return at(s.line) + statementText(s);
	}
	function statementText(s) {
		switch (s.k) {
			case 'Local': return localText(s);
			case 'LocalFunction':
				if (s.sym.assigned) return `let ${s.sym.js}; ${s.sym.js} = ${expr(s.f)};`;
				return `const ${s.sym.js} = ${expr(s.f)};`;
			case 'FunctionStat': return `${store(s.target, expr(s.f))};`;
			case 'Assign': return assignText(s);
			case 'Compound': return compoundText(s);
			case 'CallStat': return `${call(s.call)};`;
			case 'Do': return `{${statements(s.body)}}`;
			case 'Return':
				if (s.exprs.length === 0) return 'return $N;';
				if (s.exprs.length === 1) return `return (${multi(s.exprs[0])});`;
				return `return [${args(s.exprs)}];`;
			case 'Break': return 'break;';
			case 'Continue': return s.text || (loops[loops.length - 1].label ? `break ${loops[loops.length - 1].label};` : 'continue;');
			case 'If': {
				let out = '';
				s.clauses.forEach((c, k) => { out += `${k ? ' else ' : ''}if (${cond(c.cond)}) {${statements(c.body)}}`; });
				if (s.otherwise) out += ` else {${statements(s.otherwise)}}`;
				return out;
			}
			case 'While': return `while (${cond(s.cond)}) {${loopText(s.body, null)}}`;
			case 'Repeat': return repeatText(s);
			case 'NumFor': return numForText(s);
			case 'GenFor': return genForText(s);
		}
		throw new Error('statement ' + s.k);
	}
	const loops = [];
	function loopText(body, label) {
		loops.push({ label });
		const out = statements(body);
		loops.pop();
		return out;
	}
	function localText(s) {
		const { syms, exprs } = s;
		if (exprs.length === 0) return `let ${syms.map((sym) => sym.js).join(', ')};`;
		if (syms.length === exprs.length) {
			if (syms.length === 1) return `${word(syms[0])} ${syms[0].js} = ${expr(exprs[0])};`;
			// the new names are not seen by the values, and each has a name of its own: in order is safe
			return syms.map((sym, k) => `${word(sym)} ${sym.js} = ${expr(exprs[k])};`).join('');
		}
		if (syms.length < exprs.length) { // the values too many are worked out all the same
			return exprs.map((e, k) => (k < syms.length ? `${word(syms[k])} ${syms[k].js} = ${expr(e)};` : `${expr(e)};`)).join('');
		}
		const last = exprs[exprs.length - 1];
		let out = '';
		for (let k = 0; k < exprs.length - 1; k++) out += `${word(syms[k])} ${syms[k].js} = ${expr(exprs[k])};`;
		const rest = syms.slice(exprs.length - 1);
		if (last.k === 'Vararg') return out + rest.map((sym, k) => `${word(sym)} ${sym.js} = $va[${k}];`).join('');
		if (!isMulti(last)) return `${out}${word(rest[0])} ${rest[0].js} = ${expr(last)};let ${rest.slice(1).map((sym) => sym.js).join(', ')};`;
		fn.usesResult = true;
		// (a function-wide $r: nothing runs between the call and the reading of it)
		return `${out}let ${rest.map((sym) => sym.js).join(', ')};if (Array.isArray($r = ${call(last)})) {${rest.map((sym, k) => `${sym.js} = $r[${k}];`).join('')}} else ${rest[0].js} = $r;`;
	}
	// puts `value` (text) where `target` is
	function store(target, value) {
		switch (target.k) {
			case 'Local': return `${target.sym.js} = ${value}`;
			case 'Global': return `$E.set(${quote(target.name)}, ${value})`;
			case 'Index': return `${at(target.line)}${setter(target.name)}(${expr(target.o)}, ${value})`;
			case 'IndexX': return `${at(target.line)}$si(${expr(target.o)}, ${expr(target.key)}, ${value})`;
		}
		throw new Error('target ' + target.k);
	}
	function assignText(s) {
		const { targets, exprs } = s;
		if (targets.length === 1 && exprs.length === 1) return `${store(targets[0], expr(exprs[0]))};`;
		// what is stored into is found first, then all the values, then they are put there
		const held = [];
		let out = '';
		const places = targets.map((target) => {
			if (target.k !== 'Index' && target.k !== 'IndexX') return target;
			const o = temp();
			held.push(o);
			out += `${o} = ${expr(target.o)};`;
			const copy = { ...target, o: { k: 'Raw', text: o } };
			if (target.k === 'IndexX' && !isSteady(target.key)) {
				const key = temp();
				held.push(key);
				out += `${key} = ${expr(target.key)};`;
				copy.key = { k: 'Raw', text: key };
			}
			return copy;
		});
		const values = [];
		exprs.forEach((e, k) => {
			if (k >= targets.length) { out += `${expr(e)};`; return; }
			const v = temp();
			held.push(v);
			if (k === exprs.length - 1 && targets.length > exprs.length && isMulti(e)) {
				out += `${v} = $sp(${multi(e)});`;
				for (let j = k; j < targets.length; j++) values.push(`${v}[${j - k}]`);
			} else {
				out += `${v} = ${expr(e)};`;
				values.push(v);
			}
		});
		places.forEach((target, k) => { out += `${store(target, values[k] || 'undefined')};`; });
		for (const t of held) free(t);
		return out;
	}
	function compoundText(s) {
		const { target } = s;
		if (target.k === 'Local' || target.k === 'Global') return `${store(target, expr({ k: 'Bin', op: s.op, a: target, b: s.value, line: s.line }))};`;
		const held = [];
		let out = '';
		const copy = { ...target };
		if (!isSteady(target.o)) {
			const o = temp();
			held.push(o);
			out += `${o} = ${expr(target.o)};`;
			copy.o = { k: 'Raw', text: o };
		}
		if (target.k === 'IndexX' && !isSteady(target.key)) {
			const key = temp();
			held.push(key);
			out += `${key} = ${expr(target.key)};`;
			copy.key = { k: 'Raw', text: key };
		}
		out += `${store(copy, expr({ k: 'Bin', op: s.op, a: copy, b: s.value, line: s.line }))};`;
		for (const t of held) free(t);
		return out;
	}
	function repeatText(s) {
		if (!s.hasContinue) return `for (;;) {${loopText(s.body, null)}${at(s.cond.line)}if (${cond(s.cond)}) break;}`;
		// `continue` goes on to the condition, which sees the locals of the body: they are declared around the body
		const label = `$c${++unique}`;
		const outside = [];
		const body = loopText(s.body.map((one) => hoisted(one, outside)), label);
		return `for (;;) {${outside.length ? `let ${outside.join(', ')};` : ''}${label}: {${body}}${at(s.cond.line)}if (${cond(s.cond)}) break;}`;
	}
	function hoisted(s, outside) { // a declaration as an assignment
		if (s.k === 'Local') {
			for (const sym of s.syms) outside.push(sym.js);
			if (s.exprs.length === 0) return { k: 'Text', line: s.line, body: [] };
			return { k: 'Assign', targets: s.syms.map((sym) => ({ k: 'Local', sym, line: s.line })), exprs: s.exprs, line: s.line };
		}
		if (s.k === 'LocalFunction') {
			outside.push(s.sym.js);
			return { k: 'Assign', targets: [{ k: 'Local', sym: s.sym, line: s.line }], exprs: [s.f], line: s.line };
		}
		return s;
	}
	function numForText(s) {
		const check = (e, what) => (typeOf(e) === 'n' ? expr(e) : `${at(s.line)}$num(${expr(e)}, ${quote(what)})`);
		const i = s.sym.assigned ? `$n${++unique}` : s.sym.js; // the loop's own count, where the body changes its copy
		const id = ++unique;
		const inside = `${s.sym.assigned ? `let ${s.sym.js} = ${i};` : ''}${loopText(s.body, null)}`;
		const from = check(s.a, 'initial value'), to = check(s.b, 'limit');
		if (!s.c || (s.c.k === 'Number' && s.c.v !== 0)) {
			const step = s.c ? s.c.v : 1;
			const next = step === 1 ? `${i}++` : step === -1 ? `${i}--` : `${i} += ${numberText(step)}`;
			const compare = step > 0 ? '<=' : '>=';
			if (s.b.k === 'Number') return `for (let ${i} = ${from}; ${i} ${compare} ${to}; ${next}) {${inside}}`;
			return `{const $a${id} = ${from}, $b${id} = ${to};for (let ${i} = $a${id}; ${i} ${compare} $b${id}; ${next}) {${inside}}}`;
		}
		return `{const $a${id} = ${from}, $b${id} = ${to}, $s${id} = ${check(s.c, 'step')};for (let ${i} = $a${id}; $s${id} > 0 ? ${i} <= $b${id} : ${i} >= $b${id}; ${i} += $s${id}) {${inside}}}`;
	}
	function genForText(s) {
		const it = `$t${++unique}`;
		fn.usesResult = true;
		const next = `(${it}.fn === null ? ${it}.step() : ($r = ${at(s.line)}${it}.fn(${it}.s, ${it}.c), ${it}.fn.$g && ($r = ${fn.plain ? '$drive($r)' : 'yield* $r'}), ${it}.take($r)))`;
		const names = s.syms.map((sym, k) => (sym.name === '_' ? '' : `${word(sym)} ${sym.js} = ${k === 0 ? `${it}.k` : k === 1 ? `${it}.v` : `${it}.more(${k})`};`)).join('');
		// (the names are read before the body: `_` may be read by the body all the same)
		const blanks = s.syms.map((sym, k) => (sym.name === '_' && sym.fn && usesBlank(s, sym) ? `${word(sym)} ${sym.js} = ${k === 0 ? `${it}.k` : k === 1 ? `${it}.v` : `${it}.more(${k})`};` : '')).join('');
		return `{const ${it} = $iter(${args(s.exprs)});while ${next} {${blanks}${names}${loopText(s.body, null)}}}`;
	}
	const usesBlank = (s, sym) => sym.used === true;

	// `Raw` and `Text` are pieces the generator makes for itself
	const plainExpr = expr;
	expr = function (e) { return e.k === 'Raw' ? e.text : plainExpr(e); }; // eslint-disable-line no-func-assign
	const plainStatement = statementText;
	statementText = function (s) { return s.k === 'Text' ? '' : plainStatement(s); }; // eslint-disable-line no-func-assign

	//---------------------------------------------------------------- the whole
	markUsedBlanks(tree);
	const main = functionText(tree.main);
	const head = [];
	head.push(`"use strict";(function($){const {${RUNTIME.join(', ')}} = $;`);
	for (const [name, id] of getters) {
		const field = JS_WORDS.test(name) ? `.${name}` : `[${quote(name)}]`;
		if (isIndexLike(name)) head.push(`const ${id} = (o) => $get(o, ${quote(name)});`);
		else head.push(`function ${id}(o) {if (o instanceof $T) {const r = o.rec;if (r !== null) {const v = r${field};if (v !== undefined) return v;}} else if (o instanceof $D) {const v = o${field};if (v !== undefined) return v;}return $get(o, ${quote(name)});}`);
	}
	for (const [name, id] of setters) {
		const field = JS_WORDS.test(name) ? `.${name}` : `[${quote(name)}]`;
		if (isIndexLike(name)) head.push(`const ${id} = (o, v) => $set(o, ${quote(name)}, v);`);
		else head.push(`function ${id}(o, v) {if (o instanceof $T && !o.frozen) {const r = o.rec;if (r !== null && (r${field} !== undefined || (o.mt === null && v !== undefined))) {r${field} = v;return;}}$set(o, ${quote(name)}, v);}`);
	}
	for (const [keys, id] of shapes) head.push(`const ${id} = $shape([${keys.split('\0').map(quote).join(', ')}]);`);
	head.push('return function($E) {');
	for (const [path, id] of imports) head.push(`const ${id} = $E.import(${quote(path)});`);
	for (const id of enums.values()) head.push(`let ${id};`);
	head.push('return (');
	return { head: head.join(''), main, tail: ');};})' };
}

// `for _, v in t`: `_` is only given a value when the body reads it
function markUsedBlanks(tree) {
	const seen = new Set();
	(function walk(x) {
		if (!x || typeof x !== 'object' || seen.has(x)) return;
		seen.add(x);
		if (Array.isArray(x)) { for (const y of x) walk(y); return; }
		if (x.k === 'Local' && x.sym) { x.sym.used = true; return; }
		for (const key in x) if (key !== 'sym' && key !== 'syms' && key !== 'parent' && key !== 'needs' && key !== 'defs') walk(x[key]);
	})(tree.main.body);
}

/*
	Turns the line marks into line breaks: a new line begins wherever the Luau line changes. (None of the places a mark can
	stand in is one where a line break would mean something in JavaScript.)
*/
function layOut(head, main, tail) {
	const lines = [0, 0]; // lines[1] is the first line of the output
	let out = head;
	let current = 0;
	const text = main + tail;
	let i = 0;
	for (;;) {
		const m = text.indexOf(LINE, i);
		if (m < 0) { out += text.slice(i); break; }
		out += text.slice(i, m);
		const e = text.indexOf(';', m);
		const line = +text.slice(m + 1, e);
		if (line !== current) { out += '\n'; lines.push(line); current = line; }
		i = e + 1;
	}
	return { code: out, lines };
}

function compile(source, options = {}) {
	const chunk = options.chunk || 'chunk';
	const tree = parse(source, chunk);
	const facts = analyse(tree, options.luauNames || new Set());
	const { head, main, tail } = generate(tree, facts);
	const { code, lines } = layOut(head, main, tail);
	const functions = tree.functions.map((f) => ({ name: f.name, line: f.line, endLine: f.endLine, plain: f.plain }));
	return { code, lines, functions };
}

module.exports = { compile, parse, LuauSyntaxError, PLAIN_METHODS };

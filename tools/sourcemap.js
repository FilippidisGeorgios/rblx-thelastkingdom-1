/*
	sourcemap.js: which file stands where in the place, as `rojo sourcemap` writes it: `node tools/sourcemap.js world <out.json>`.

	Why not Rojo itself (2026-12-30): since that day Windows' Smart App Control refuses to start rojo.exe on the developer's
	computer (it carries no signature). The type check (tools/TypeCheck.ps1) only needs this one table, and the table is only
	the project file and the folders it names, so it is read here directly. It also checks the project the way a build would:
	every `$path` must be there, and no two things in one folder may have the same name.

	The rules (https://rojo.space/docs): a folder is a Folder, or the script `init` in it; `x.server.luau` is a Script,
	`x.client.luau` a LocalScript, any other `.luau`/`.lua` a ModuleScript, `.json` a ModuleScript; what begins with a dot and
	`.meta.json` are not things of their own.
*/
const fs = require("fs");
const path = require("path");
const ROOT = path.join(__dirname, "..");

const problems = [];

function script(file) {
	const base = path.basename(file);
	for (const [end, className] of [
		[".server.luau", "Script"], [".server.lua", "Script"],
		[".client.luau", "LocalScript"], [".client.lua", "LocalScript"],
		[".luau", "ModuleScript"], [".lua", "ModuleScript"],
	]) {
		if (base.endsWith(end)) return { name: base.slice(0, -end.length), className };
	}
	if (base.endsWith(".json") && !base.endsWith(".meta.json") && !base.endsWith(".model.json")) {
		return { name: base.slice(0, -5), className: "ModuleScript" };
	}
	return null;
}

// the thing at `rel` (a path from the project's folder), or null for what is not a thing
function read(rel, name) {
	const full = path.join(ROOT, rel);
	if (!fs.existsSync(full)) {
		problems.push("not there: " + rel);
		return null;
	}
	if (!fs.statSync(full).isDirectory()) {
		const s = script(rel);
		return s && { name: name || s.name, className: s.className, filePaths: [rel.split(path.sep).join("/")] };
	}
	const node = { name: name || path.basename(rel), className: "Folder" };
	const children = [];
	const seen = new Map();
	for (const entry of fs.readdirSync(full).sort()) {
		if (entry.startsWith(".")) continue;
		const inside = path.join(rel, entry);
		if (/^init(\.server|\.client)?\.luau?$/.test(entry)) {
			const s = script(entry);
			node.className = s.className;
			node.filePaths = [inside.split(path.sep).join("/")];
			continue;
		}
		const child = read(inside);
		if (!child) continue;
		if (seen.has(child.name)) problems.push(`two of the same name in ${rel}: ${child.name}`);
		seen.set(child.name, true);
		children.push(child);
	}
	if (children.length) node.children = children;
	return node;
}

function build(name, tree) {
	let node = { name, className: tree.$className || name };
	if (tree.$path) {
		const from = typeof tree.$path === "string" ? tree.$path : tree.$path.optional;
		const read1 = read(path.normalize(from), name);
		if (read1) node = read1;
		// (a service named in the project keeps its own class)
		if (tree.$className) node.className = tree.$className;
		else if (/Service$|^ReplicatedFirst$|^ReplicatedStorage$|^ServerStorage$|^StarterGui$|^StarterPlayer$|^Workspace$|^Lighting$/.test(name)) node.className = name;
	}
	const children = node.children || [];
	for (const key of Object.keys(tree)) {
		if (key.startsWith("$")) continue;
		children.push(build(key, tree[key]));
	}
	if (children.length) node.children = children.sort((a, b) => (a.name < b.name ? -1 : a.name > b.name ? 1 : 0));
	return node;
}

function sourcemap(place) {
	const file = `${place}.project.json`;
	const project = JSON.parse(fs.readFileSync(path.join(ROOT, file), "utf8"));
	const root = build(project.name, project.tree);
	root.className = "DataModel";
	root.filePaths = [file];
	return root;
}

module.exports = { sourcemap, read, problems };

if (require.main === module) {
	const [place, out] = process.argv.slice(2);
	const map = sourcemap(place || "world");
	let scripts = 0;
	(function count(n) {
		if (/Script$/.test(n.className)) scripts++;
		for (const c of n.children || []) count(c);
	})(map);
	if (out) fs.writeFileSync(out, JSON.stringify(map));
	console.log(`${place}: ${scripts} scripts` + (problems.length ? "\n" + problems.join("\n") : ", every path is there and every name is its own"));
	if (problems.length) process.exit(1);
}

// node tools/mksync.js <world|default>     (see tools/SyncFromBundle.luau)
// Builds ONE model file holding every script of a place's project (the same mapping Rojo uses) plus tools/, and puts it in
// Roblox Studio's own content folder under tlk_sync/, where an edit-mode script can load it with
//   game:GetObjects("rbxasset://tlk_sync/<name>.rbxmx")
// (the Studio assistant's HTTP allowlist no longer lets a script read the dev server on 127.0.0.1).
// Each run writes a NEW file name (Studio caches by name) and removes the older ones. Prints the name to load.
//
// 2026-12-30: Windows' Smart App Control no longer starts rojo.exe here (it carries no signature), so the file is written by
// this script itself, in Roblox's own XML (.rbxmx). What stands where: tools/sourcemap.js, the same table.
// `node tools/mksync.js world --to <file>` writes it there and does not touch Studio's folder.
const fs = require('fs'), path = require('path');
const { read, problems } = require('./sourcemap.js');
const repo = path.resolve(__dirname, '..') + path.sep;
const which = process.argv[2] || 'world';
const proj = JSON.parse(fs.readFileSync(path.join(repo, which + '.project.json'), 'utf8'));

const roots = [];
(function walk(node, segs) {
  for (const [k, v] of Object.entries(node)) {
    if (k.startsWith('$') || typeof v !== 'object') continue;
    const s = segs.concat([k]);
    if (v.$path) roots.push({ segs: s, dir: v.$path });
    walk(v, s);
  }
})(proj.tree, []);

// every root under the name of its place, dots between ("ReplicatedStorage.Shared"), and the tools
const all = { name: 'TLKSync', className: 'Folder', children: [] };
for (const r of [...roots, { segs: ['__Tools'], dir: 'tools' }]) {
  if (!fs.existsSync(path.join(repo, r.dir))) continue;
  all.children.push(read(path.normalize(r.dir), r.segs.join('.')));
}
if (problems.length) { console.error(problems.join('\n')); process.exit(1); }

const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
let count = 0, things = 0;
const full = n => /Script$/.test(n.className) || (n.children || []).some(full); // (a folder of pictures is of no use there)
function item(node) {
  const me = ++things;
  const file = (node.filePaths || [])[0];
  let props = `<string name="Name">${esc(node.name)}</string>`;
  if (/Script$/.test(node.className)) {
    count++;
    let source = fs.readFileSync(path.join(repo, file), 'utf8').replace(/\r\n/g, '\n');
    if (file.endsWith('.json')) source = 'return game:GetService("HttpService"):JSONDecode([==[' + source + ']==])';
    // (inside a CDATA block only "]]>" has a meaning, and it is cut in two)
    props += `<ProtectedString name="Source"><![CDATA[${source.replace(/\]\]>/g, ']]]]><![CDATA[>')}]]></ProtectedString>`;
  }
  return `<Item class="${node.className}" referent="RBX${me}"><Properties>${props}</Properties>${(node.children || []).filter(full).map(item).join('')}</Item>\n`;
}
const xml = `<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n${item(all)}</roblox>\n`;

const to = process.argv.indexOf('--to');
if (to > 0) {
  fs.writeFileSync(process.argv[to + 1], xml);
  console.log(`${process.argv[to + 1]} ${xml.length} characters, ${count} scripts`);
  process.exit(0);
}

const versions = path.join(process.env.LOCALAPPDATA, 'Roblox', 'Versions');
const studioDirs = fs.readdirSync(versions).filter(d => fs.existsSync(path.join(versions, d, 'RobloxStudioBeta.exe')));
if (studioDirs.length === 0) { console.error('no Studio install found'); process.exit(1); }
const stamp = Date.now().toString(36);
const name = `${which}_${stamp}`;
let built = null;
for (const d of studioDirs) {
  const dir = path.join(versions, d, 'content', 'tlk_sync');
  fs.mkdirSync(dir, { recursive: true });
  for (const old of fs.readdirSync(dir)) if (old.startsWith(which + '_')) fs.unlinkSync(path.join(dir, old));
  const out = path.join(dir, name + '.rbxmx');
  fs.writeFileSync(out, xml);
  built = out;
}
console.log(name + '.rbxmx ' + fs.statSync(built).size + ' bytes, ' + count + ' scripts, roots ' + roots.length);

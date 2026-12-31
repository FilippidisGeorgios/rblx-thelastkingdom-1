/*
	The train that remembers (Domain/Journey, World/JourneyService), played offline with the game's whole server running:

	  hub    a wagon is called for a later camp by one who has been there, and by one who has not
	  world  a party arrives that is to begin at a camp: the gates behind it are up, its fire burns, they wake at it and not on
	         the hill, nothing behind them ever begins, what lies before them does; a camp that is lit is remembered; the way
	         again after a lost run; one who comes late; one who asks for more than anybody of them has reached

	    node tools/luau/checks/journey.js            (about 10 seconds)
*/
const path = require('path');
const { open } = require('../place.js');
const X = require('../roblox.js');
const wrong = [];
const bad = (text) => { wrong.push(text); console.log('WRONG  ' + text); };
const quiet = (kind, text) => { if (kind === 'error') bad(text); };

function castle(players) {
	const place = open('world', { side: 'server', boxes: true, print: quiet });
	place.luau(`
		local g = Instance.new("Folder") g.Name = "Gameplay" g.Parent = workspace
		local b = Instance.new("Folder") b.Name = "Battleground" b.Parent = g
		for i = 1, 9 do local c = Instance.new("Folder") c.Name = "Chamber" .. i c.Parent = b end
		local floor = Instance.new("Part") floor.Name = "Ground" floor.Anchored = true floor.Size = Vector3.new(420, 4, 2700) floor.Position = Vector3.new(0, 0, -1100) floor.Parent = b
		local s = Instance.new("Folder") s.Name = "Surroundings" s.Parent = g
	`);
	place.boot();
	const who = players.map((p, i) => {
		const one = place.addPlayer({ name: p.name || `P${i}`, userId: 100 + i, join: place.toLua({ TeleportData: { matchId: 'm', missionId: 'chapter_one_return', memberUserIds: players.map((_, k) => 100 + k), startAt: p.startAt } }) });
		return one;
	});
	place.run(1.5);
	players.forEach((p, i) => { place.luau('local s = require(game.ServerScriptService.Server.Services.DataService) local pr = s.get((...)) if pr then pr.journey.far = select(2, ...) end', who[i], p.far || 0); });
	for (const one of who) place.fire(place.luau('return require(game.ReplicatedStorage.Shared.Net).getEvent("ClientReady").OnServerEvent')[0], one);
	return { place, who, at: (one) => { const c = X.prop(one, 'Character'); const r = c && c.$children.find((q) => q.$name === 'HumanoidRootPart'); const p = r && X.cframeOf(r); return p ? [p.X, p.Y, p.Z].map((q) => Math.round(q)) : null; } };
}
const area = (place, code) => place.luau(`local A = require(game.ServerScriptService.Server.World.AreaService) ${code}`)[0];

{	// begins at the camp of area 4: before the fifth
	// (this castle is bare: the trial of the fifth finds nothing, and opens its gate four seconds after they came in)
	const { place, who, at } = castle([{ far: 6, startAt: 4 }, { far: 0, startAt: 4 }]);
	place.run(3.6);
	const [a, b] = who.map(at);
	console.log(`begins at camp 4: ${a} and ${b}`);
	for (const p of [a, b]) if (!p || Math.abs(p[2] + 989) > 16 || Math.abs(p[0] + 153) > 24) bad(`nobody stands at the camp of area 4 but at ${p}`);
	const open_ = [1, 2, 3, 4, 5].map((i) => area(place, `return A.isCleared(${i})`));
	if (open_.join() !== 'true,true,true,true,false') bad(`the gates: ${open_}`);
	const lift = place.luau(`local g = require(game.ServerScriptService.Server.World.AreaService).gateModel(4) return g.Grille:GetPivot().Position.Y - require(game.ServerScriptService.Server.World.AreaService).gateModel(5).Grille:GetPivot().Position.Y`)[0];
	if (Math.abs(lift - 26) > 0.5) bad(`gate 4 hangs ${lift} over gate 5, not 26`);
	const camps = place.luau('local c = workspace:FindFirstChild("Camps") local n = {} for _, m in (if c then c:GetChildren() else {}) do n[#n + 1] = m.Name end return table.concat(n, ",")')[0];
	if (camps !== 'Camp4') bad(`the camps: ${camps}`);
	const lantern = who.map((w) => place.luau('return require(game.ServerScriptService.Server.World.LanternService).has((...))', w)[0]);
	if (lantern.join() !== 'true,true') bad(`the lantern: ${lantern}`);
	const again = place.luau('local c = workspace:FindFirstChild("Camps") return c and #c:GetChildren() or 0')[0];
	if (again !== 1) bad(`when the run has begun there are ${again} camps`);
	if (area(place, 'return A.hasEntered(5)') !== true) bad('the place before them does not begin');
	const xp = place.luau('local n = 0 for _ in require(game.ServerScriptService.Server.World.RunStatsService).snapshot((...)).cleared do n += 1 end return n', who[0])[0];
	if (xp !== 0) bad(`they are paid for ${xp} areas they never saw`);
	// the next camp
	place.run(8);
	const far = who.map((w) => place.luau('return require(game.ServerScriptService.Server.Services.DataService).get((...)).journey.far', w)[0]);
	if (far.join() !== '6,5') bad(`remembered: ${far}`);
	if (place.luau('return require(game.ServerScriptService.Server.World.JourneyService).last()')[0] !== 5) bad('a lost run would not be ridden again from camp 5');
	// late
	const late = place.addPlayer({ name: 'Late', userId: 150 }); place.run(4);
	const l = at(late); console.log(`one who comes late: ${l}`);
	if (!l || Math.abs(l[2] + 989) > 16) bad(`one who comes late stands at ${l}`);
}
{	// nobody of them has been there: the road
	const { place, who, at } = castle([{ far: 1, startAt: 7 }]);
	place.run(3.6);
	const p = at(who[0]); console.log(`asks for camp 7, has reached the first: ${p}`);
	if (area(place, 'return A.isCleared(1)') !== true || area(place, 'return A.isCleared(3)') === true) bad('not at the farthest they have reached');
}
{	const { place, who, at } = castle([{ far: 5 }]);
	place.run(3.6);
	// (bare as this castle is, there is no Pest House in it: its trial finds nothing and opens the first gate by itself. So: where do they stand, and is the second gate down?)
	const p = at(who[0]);
	if (!p || Math.abs(p[0]) > 40 || p[2] > 0 || p[2] < -84 || area(place, 'return A.isCleared(2)') === true) bad(`one who asked for nothing does not begin on the road but at ${p}`);
	console.log(`asks for nothing: ${p}`);
	// a tester's /go 5
	place.luau('require(game.ServerScriptService.Server.World.JourneyService).wake(4, { (...) })', who[0]); place.run(2);
	console.log(`/go 5: ${at(who[0])}`);
	if (Math.abs(at(who[0])[2] + 989) > 16) bad('/go 5 does not lead to the camp before the fifth place');
}
console.log(wrong.length ? `${wrong.length} things are wrong` : 'the train that remembers: all is well');
process.exit(wrong.length ? 1 : 0);

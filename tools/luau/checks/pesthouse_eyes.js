'use strict';
/*
	checks/pesthouse_eyes.js - ONE PLAYER'S SCREEN in the Pest House, without Studio: the house as tools/BuildPestHouse.luau builds it, the
	Nurse as tools/BuildNurse.luau makes her, and the whole real client started in it. What the server would say is said to it. Not a check by
	itself: checks/pesthouse_screen.js measures with it, checks/pesthouse_film.js takes pictures with it.

		const E = eyes({ bad })
		E.you = { at: [x, floor, z], yaw, pitch }     where they stand and how they look (yaw 0 = along -Z, 90 = along -X)
		E.step(dt) / E.run(seconds, each)
		E.torch({ left, lit }) , E.nurse(at, looksAt, { hunts, takes }) , E.nurse(null)
*/
const path = require('node:path');
const { stage, X } = require('./pesthouse_stage.js');
const { remotes, bodiesFollow } = require('../theatre.js');

const V = (v) => [v.X, v.Y, v.Z];
const EYES = 4.6; // the eyes over the floor (the root 3, the head 1.6 over it)

function eyes({ bad = (text) => { throw new Error(text); }, print, quiet = false } = {}) {
	const errors = new Set();
	const S = stage({ bring: ['ServerStorage.Assets.Undead.dead_starved', 'ServerStorage.Assets.Undead.living_woman'], options: { side: 'client', whole: true, print: print || ((kind, text, trace) => {
		if (kind === 'print' || (quiet && kind === 'warn')) return;
		if (!errors.has(text)) { errors.add(text); bad(`${kind}: ${text}${trace ? `\n${trace}` : ''}`); }
	}) } });
	const { place } = S;
	place.runFile(path.join(place.root, 'tools/BuildNurse.luau'));
	const house = S.house(), kit = S.kit();
	kit.solid(X.partsOf(house).filter((p) => X.prop(p, 'CanQuery')));
	place.luau(`
		local shelf = Instance.new("Folder")
		shelf.Name = "TLK_Bodies"
		for _, m in game:GetService("ServerStorage").Assets.Undead:GetChildren() do m:Clone().Parent = shelf end
		shelf.Parent = game:GetService("ReplicatedStorage")
		for _, s in game:GetService("Players").LocalPlayer.PlayerScripts:GetChildren() do if s.Name:find("^Build") then s:Destroy() end end
	`);
	remotes(place);
	bodiesFollow(place);
	place.boot();
	const [api] = place.luau(`
		local Players, ReplicatedStorage, ServerStorage = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
		local house = ...
		local cfg = require(ReplicatedStorage.Config.PestHouse)
		local me = Players.LocalPlayer
		me:LoadCharacter()
		do -- (the script of Roblox's own walk, that BodyAnimController puts out: without it, it waits five seconds)
			local animate = Instance.new("LocalScript")
			animate.Name = "Animate"
			animate.Parent = me.Character
		end
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		local C = me.PlayerScripts.Client.Controllers
		local api = { cfg = cfg, me = me, root = me.Character.PrimaryPart, humanoid = me.Character:FindFirstChildOfClass("Humanoid"), camera = workspace.CurrentCamera, house = house }
		function api.state(name) return require(C[name]).state() end
		function api.controller(name) return require(C[name]) end
		function api.now() return workspace:GetServerTimeNow() end
		function api.say(thing, name, value) thing:SetAttribute(name, value) end
		function api.finite(c) for _, x in { c:GetComponents() } do if x ~= x or math.abs(x) == math.huge then return false end end return true end
		function api.stand(x, y, z, yaw, pitch, dt)
			local root = api.root
			local was = root.CFrame
			root.CFrame = CFrame.new(x, y + 3, z) * CFrame.Angles(0, math.rad(yaw), 0)
			root.AssemblyLinearVelocity = (root.Position - was.Position) / dt
			api.camera.CFrame = CFrame.new(x, y + ${EYES}, z) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0) * CFrame.new(0, 0, 0.5)
			api.camera.Focus = api.camera.CFrame * CFrame.new(0, 0, -0.5) -- (Roblox's own camera stands half a stud behind the point it turns about)
		end
		-- the torch: the server's own service puts it into the hand, and burns it down when its clock is let go
		local TorchService = require(game:GetService("ServerScriptService").Server.World.TorchService)
		local burns = false
		TorchService.setClock(function() return burns end)
		function api.burns(on) burns = on end
		function api.torch(player, left, lit)
			TorchService.clear(player)
			if left == nil then return nil end
			TorchService.give(player, lit == false)
			if lit ~= false then TorchService.light(player, left) end
			return player.Character:FindFirstChild("HeldTorch")
		end
		function api.flame(player, lit, left)
			if lit then TorchService.light(player, left) else TorchService.snuff(player) end
		end
		local her
		function api.nurse(x, z, lx, lz, hunts, takes)
			if not her then
				her = ReplicatedStorage.TLK_Bodies.dead_nurse:Clone()
				her:SetAttribute("Type", cfg.Nurse.Id) her:SetAttribute("Unit", cfg.Nurse.Id)
				her:SetAttribute("State", "Idle") her:SetAttribute("Seq", 0) her:SetAttribute("Move", 0)
				her.PrimaryPart.Anchored = true
				require(game:GetService("ServerScriptService").Server.Domain.HunterGlow).put(her, cfg.Nurse.Glow)
				her:PivotTo(CFrame.new(0, -80, 0))
				her.Parent = workspace
				game:GetService("CollectionService"):AddTag(her, "TLK_Undead")
			end
			her:SetAttribute("Hunts", hunts)
			her:SetAttribute("Takes", takes)
			if x then
				local feet = Vector3.new(x, cfg.Floor + her:GetAttribute("Sole"), z)
				her:PivotTo(CFrame.lookAt(feet, Vector3.new(lx, feet.Y, lz)))
			end
			return her
		end
		return api
	`, house);
	const fn = (name) => place.get(api, name), call = (name, ...args) => place.call(fn(name), ...args)[0];
	const E = { S, place, house, kit, api, V, X, EYES, call, errors, me: fn('me'), root: fn('root'), camera: fn('camera'), humanoid: fn('humanoid'), cfg: fn('cfg') };
	place.world.steppers.push(() => place.solveJoints(E.root)); // (the own body's joints: nothing offline carries its hands and what they hold)
	E.num = (...keys) => place.get(E.cfg, ...keys);
	E.state = (name) => call('state', name);
	E.say = (thing, name, value) => call('say', thing, name, value);
	E.now = () => call('now');
	E.find = (way) => way.split('.').reduce((at, name) => at && at.$children.find((c) => c.$name === name), house);
	E.at = (p) => V(X.cframeOf(p).Position);
	E.finite = (c) => [c.X, c.Y, c.Z, c.$00, c.$01, c.$02, c.$10, c.$11, c.$12, c.$20, c.$21, c.$22].every(Number.isFinite);
	E.you = { at: [0, E.num('Floor'), -98], yaw: 0, pitch: 0 };
	E.step = (dt = 1 / 60) => { const y = E.you; call('stand', ...y.at, y.yaw, y.pitch, dt); place.run(dt); };
	E.run = (seconds, each) => { for (let t = 0; t < seconds - 1e-9; t += 1 / 60) { if (each && each(t) === false) return t; E.step(); } return seconds; };
	E.torch = (o) => { E.held = o ? call('torch', E.me, o.left === undefined ? E.num('Torch', 'Full') : o.left, o.lit) : (call('torch', E.me), null); return E.held; };
	E.burns = (on) => call('burns', on);
	E.flame = (lit, left) => call('flame', E.me, lit, left);
	E.nurse = (at, looksAt, { hunts = E.num('Nurse', 'Hunts'), takes } = {}) => { const to = looksAt || E.you.at; E.her = at ? call('nurse', at[0], at[1], to[0], to[2] === undefined ? to[1] : to[2], hunts, takes) : call('nurse', 0, 400, 0, 0, 0); return E.her; };
	E.run(13); // (the first seconds of a player are seen through the waking of ViewController: a narrower picture)
	return E;
}

module.exports = { eyes };

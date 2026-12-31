--[[
	Config: Caught (2026-12-27)
	The second in which one of those that cannot be killed has you (Client/Controllers/CaughtController). One table for
	each: how his face fills the picture, how hard it shakes, and what is heard.

	  FaceUp       where on his head the eyes go (0 its middle, in heads)
	  From, To     studs from his face, at first and at the blow
	  Fov          how far the view has closed in at the blow
	  Rush, Blow   { Id, Volume, Speed, Start, Cut }: he comes; the end (flat, on the player's own ears)

	Sounds: Roblox's licensed library, already in the game (docs/systems/Sound.md).

	Read via: Config.get("Caught")
]]

local Caught = {
	-- (the quiet one: she does not leap, she bends down to them; her song is at their ear, and it stops)
	nurse = {
		FaceUp = -0.05,
		From = 3.9,
		To = 1.7,
		Fov = 40,
		Shake = 0.3,
		Glow = Color3.fromRGB(206, 208, 212),
		Rush = { Id = "rbxassetid://138785903528862", Volume = 1.1, Speed = 0.72, Start = 2, Cut = 1.0 }, -- her hum, close
		Blow = { Id = "rbxassetid://9119388384", Volume = 1.7, Speed = 0.5, Start = 0.2, Cut = 2.6 },
	},
	-- (she does nothing to him: she puts her arms round him, and it grows dark in her shawl)
	mourner = {
		FaceUp = -0.02,
		From = 3.4,
		To = 1.2,
		Fov = 44,
		Shake = 0.2,
		Glow = Color3.fromRGB(255, 196, 140),
		Rush = { Id = "rbxassetid://9113996278", Volume = 0.9, Speed = 0.94, Cut = 1.6 }, -- her breath: she has found him
		Blow = { Id = "rbxassetid://9119388384", Volume = 1.5, Speed = 0.46, Start = 0.2, Cut = 2.6 },
	},
	doctor = {
		FaceUp = 0,
		From = 3.6,
		To = 1.9,
		Fov = 46,
		Shake = 1,
		Glow = Color3.fromRGB(255, 206, 140),
		Rush = { Id = "rbxassetid://9116799404", Volume = 1.3, Speed = 0.95, Cut = 1.0 }, -- iron groaning, close
		Blow = { Id = "rbxassetid://9119388384", Volume = 2.4, Speed = 0.62, Start = 0.2, Cut = 2.6 }, -- a deep far blow, slowed
	},
	huntsman = {
		FaceUp = 0,
		From = 4.4,
		To = 2.1,
		Fov = 42,
		Shake = 0.75,
		Glow = Color3.fromRGB(210, 220, 235),
		Rush = { Id = "rbxassetid://9120972321", Volume = 2.4, Speed = 0.42, Cut = 1.0 }, -- something heavy through the air
		Blow = { Id = "rbxassetid://9119388384", Volume = 2.4, Speed = 0.7, Start = 0.2, Cut = 2.6 },
	},
	-- (it goes down with you, so the picture does too: the black water closes over the eyes. Its own pose: Shared/Anim/DrownedMotion)
	drowned = {
		FaceUp = 0,
		From = 4.2,
		To = 1.9,
		Fov = 44,
		Shake = 1.1,
		Glow = Color3.fromRGB(170, 205, 215),
		Rush = { Id = "rbxassetid://9119479417", Volume = 2, Speed = 0.72, Cut = 1.0 }, -- the water breaks
		Blow = { Id = "rbxassetid://9119388384", Volume = 2.4, Speed = 0.56, Start = 0.2, Cut = 2.6 },
	},
	-- (he does not come: his hook takes you up to his eyes. Where you are on the way says Controllers/OverseerController)
	overseer = {
		FaceUp = 0.1,
		From = 9,
		To = 7,
		Fov = 50,
		Shake = 0.55,
		Range = 24, -- how far the light on his face goes: it is a great face
		Glow = Color3.fromRGB(206, 226, 222),
		Rush = { Id = "rbxassetid://9116799404", Volume = 2, Speed = 0.42, Cut = 2.3 }, -- iron groaning, all round you
		Blow = { Id = "rbxassetid://9119388384", Volume = 2.4, Speed = 0.5, Start = 0.2, Cut = 2.6 },
	},
}

return table.freeze(Caught)

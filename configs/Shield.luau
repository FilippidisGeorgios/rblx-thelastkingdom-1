--!strict
--[[
	Config: Shield
	The shield on the left arm (docs/systems/Gear.md, "The shield"). The developer, 2026-12-26: "of the weapons only the shield is
	to be made, and let it be the one that hangs at the blacksmith's in the lobby, it is very beautiful".

	Everybody carries one. It is on the left arm while a one-handed weapon (or nothing) is in the right hand, and on the back
	while both hands are busy (a bow) or when the player puts it there (F). The lantern cannot be in the same hand: whoever
	takes the shield hangs the lantern on the belt, whoever takes the lantern in the hand puts the shield on the back.

	THE GUARD. Hold the right mouse button (a phone: the shield's own button; a gamepad: the left trigger) and the shield comes up
	in front. A blow from the front is mostly taken by it, and each one costs BREATH from the same blue bar as running
	(configs/Movement.Stamina, seconds): when there is not enough left the guard breaks, what is left of the blow comes
	through, and the arm needs a moment before it can be raised again. Nobody runs behind a raised shield, and a cut lowers it.
	It does not stop a fall, a fire or a trap: only a blow that somebody strikes or an arrow that somebody shot.

	WHAT IT LOOKS LIKE is the skin it wears (configs/Skins, weapon "shield"): no number here belongs to a skin.

	Rules: Server/Domain/Guard. Read via: Config.get("Shield")
]]

local function face(right: Vector3, up: Vector3, back: Vector3, at: Vector3): CFrame
	return CFrame.fromMatrix(at, right, up, back)
end

local Shield = {
	-- where a new body has it: true = on the arm
	OnArmAtFirst = true,

	-- Where the shield sits (its face is its -Z, its top its +Y, the arm behind it at 0).
	-- The forearm hangs along its own -Y; bent up it lies along the ground, and then its -Z is up. So: the shield's top to
	-- the forearm's -Z, its face to the body's left, the forearm across the middle of its back.
	Arm = {
		Part = "LeftLowerArm",
		At = face(Vector3.new(0, -1, 0), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(-0.56, -0.24, -0.12)),
	},
	-- over the quiver, its face to whoever comes behind, leaning a little
	Back = {
		Part = "UpperTorso",
		At = CFrame.new(0.02, -0.12, 0.98) * CFrame.Angles(math.rad(-3), math.rad(180), math.rad(-9)),
	},

	Guard = {
		Arc = 160, -- degrees in front of the body that it covers
		Absorb = 0.85, -- share of a blow that the shield takes
		CostPerDamage = 0.05, -- seconds of the bar for one point of the blow
		CostLeast = 0.35, -- and no blow costs less
		LeastToRaise = 0.35, -- it cannot be raised with less than this in the bar
		SpeedMult = 0.6, -- of the walking speed while it is up
		RefillScale = 0.45, -- the bar fills this much as fast while it is up
		BrokenSeconds = 1.6, -- after a broken guard
	},

	SwingLowers = 0.42, -- seconds a cut keeps the shield down (the keys stay held: it comes up again by itself)
	RaiseSeconds = 0.14, -- how long the arm takes to bring it up

	Keys = { Stow = "F" },
}

return table.freeze(Shield)

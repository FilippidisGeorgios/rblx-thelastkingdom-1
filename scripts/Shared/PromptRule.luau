--!strict
--[[
	PromptRule
	The rule for "may this be used from where I stand", and nothing else: no Instances of the game, no state. What stands in the
	way is Shared/PromptSight's question (a ray), so that the rule itself can be tested. Numbers: configs/Prompts.

	Place: both. Used by the client (PromptController); the server may ask the same.

	Location: ReplicatedStorage.Shared.PromptRule
]]

local PromptRule = {}

export type Rule = {
	Closer: number,
	Least: number,
	Front: number,
	Near: number,
	NearFront: number,
	BodyLow: number,
	BodyHigh: number,
	Touching: number,
	Wall: number,
	Every: number,
}

-- How near one must stand: the prompt's own reach, made shorter; `override` is taken as it is.
function PromptRule.reach(rule: Rule, own: number, override: number?): number
	if override then
		return override
	end
	return math.max(math.min(own, rule.Least), own * rule.Closer)
end

-- How far the mark is from a standing body (from the nearest point of it between the knee and over the head).
function PromptRule.distance(rule: Rule, body: Vector3, mark: Vector3): number
	local y = math.clamp(mark.Y, body.Y + rule.BodyLow, body.Y + rule.BodyHigh)
	return (mark - Vector3.new(body.X, y, body.Z)).Magnitude
end

-- How far to the side of the look the mark is, in degrees (0 = straight ahead), whatever its height.
function PromptRule.aside(eye: Vector3, look: Vector3, mark: Vector3): number
	local a = Vector3.new(look.X, 0, look.Z)
	local b = Vector3.new(mark.X - eye.X, 0, mark.Z - eye.Z)
	if a.Magnitude < 0.05 or b.Magnitude < 0.35 then
		return 0 -- looking straight down, or standing over it
	end
	return math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))
end

--[[
	nil when it may not be used; otherwise a number, less = more what the player means (the nearest to where they look, then the
	nearest to them).
]]
function PromptRule.weigh(rule: Rule, body: Vector3, eye: Vector3, look: Vector3, mark: Vector3, reach: number): number?
	local d = PromptRule.distance(rule, body, mark)
	if d > reach then
		return nil
	end
	local aside = PromptRule.aside(eye, look, mark)
	if aside > (if d < rule.Near then rule.NearFront else rule.Front) then
		return nil
	end
	-- the look counts in height too: of two things on one shelf the one that is looked at
	local toward = mark - eye
	local off = if toward.Magnitude > 0.2 and look.Magnitude > 0.2 then math.deg(math.acos(math.clamp(look.Unit:Dot(toward.Unit), -1, 1))) else 0
	return off / 12 + d
end

-- A solid this large in two ways is a wall, a floor, a house: never the thing one uses.
function PromptRule.isWall(rule: Rule, size: Vector3): boolean
	local large = 0
	for _, s in { size.X, size.Y, size.Z } do
		if s >= rule.Wall then
			large += 1
		end
	end
	return large >= 2
end

--[[
	Is this solid the thing itself (or something as small, at the very mark), and not a wall in the way? `near` = studs from the
	solid to the mark, `size` = the solid's size.
]]
function PromptRule.isThing(rule: Rule, near: number, size: Vector3): boolean
	return near <= rule.Touching and not PromptRule.isWall(rule, size)
end

return PromptRule

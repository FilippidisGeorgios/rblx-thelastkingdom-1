--!strict
--[[
	Config: Prompts
	When the "E" may show (Client/Controllers/PromptController, Shared/PromptRule).

	The developer's rules (2026-12-27): it comes up 30% nearer than it did; it is there when you stand right at the thing; only
	when the thing is before you, or slantwise before you; never through a wall.

	Every prompt keeps the reach it was made with (`MaxActivationDistance`); `Closer` is taken off all of them here. A thing that
	must be used from farther (a knot high on a wall) carries the attribute `Reach`: studs, taken as they are.

	Read via: Config.get("Prompts")
]]

local Prompts = {
	Closer = 0.7, -- share of its own reach that is left
	Least = 4.2, -- studs: no prompt is made nearer than an arm and a step

	Front = 58, -- degrees either side of where you look: before you, or slantwise
	Near = 3, -- studs: closer than this the thing is at your chest ...
	NearFront = 80, -- ... and it may stand this far to the side

	BodyLow = -2.6, -- the body the reach is measured from, against its middle: knee ...
	BodyHigh = 2.4, -- ... to over the head

	Touching = 0.7, -- studs: a solid this near to the mark is the thing itself, not a wall before it ...
	Wall = 9, -- ... unless it is at least this large in two ways
	Every = 0.08, -- seconds between two looks
}

return table.freeze(Prompts)

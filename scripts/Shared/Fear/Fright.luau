--!strict
--[[
	Fear.Fright (2026-12-30)
	What every fright is, and what it is given. One module to a fright (Shared/Fear/Frights/<Name>), all of the same shape:

	    function X.begin(w: Fright.World, spot: any?): Reel.Reel?
	        -- Is there room for it here, now? Nil: no (and nothing has been touched). Else the reel of it: what happens when.
	    end
	    function X.spot(w: Fright.World): any?       -- only for those that belong to a place (weight 0 in configs/Frights):
	        -- asked five times a second: has my place just come before them? It must be cheap. What it answers is handed to
	        -- `begin`; its field `key` names the place (each place is asked about once a visit).
	    end
	    function X.waits(w: Fright.World): boolean   -- only for the big ones of a place, if they need it: they are near my place
	        -- and something is to come of it soon. As long as it is so the clock brings only small ones.
	    end

	ONE THAT IS TOLD (`Told` in its row): the server says when, for something real goes with it: `begin(w, message)`. No dice, no spot.

	A THREAD (`Thread` in its row) is a reel that lasts for minutes beside all the others: a face that goes from wall to wall, a
	child that counts. It does its quiet work by itself; a loud moment it must ask for: `w.loud(name, reel)` hands the reel over to be
	run as the one fright there is, or answers false: not now.

	`w` is the only way out: a fright asks nothing else of the game, so the same code runs in the game, in a test with a made-up
	place (Tests/Frights.spec) and before the offline camera (tools/luau/theatre.js).

	WHAT HOLDS FOR ALL OF THEM (docs/systems/Fear.md): nothing hurts, blocks, takes a key or the view; everything is put back in
	`reel:always`; no body nearer to the eyes than 2 studs for longer than 0.6 s; no sound of the hunter's own; no blood, no wound.

	Location: ReplicatedStorage.Shared.Fear.Fright
]]

local Dark = require(script.Parent.Dark)
local FarFace = require(script.Parent.FarFace)
local Reel = require(script.Parent.Reel)
local Sense = require(script.Parent.Sense)
local Shades = require(script.Parent.Shades)
local Voice = require(script.Parent.Voice)
local WallFace = require(script.Parent.WallFace)

local Fright = {}

export type Hand = { name: string, since: number, at: Vector3 } -- a prompt: its name, when, and where it hangs
export type Glint = { any: any, at: Vector3, far: number }

export type World = {
	area: string, -- "tombs" (area 4, below the ground), "wood" (area 6)
	random: Random,
	seen: number, -- how many times this player has had this very fright before (all visits; 0: the first time)
	fresh: boolean, -- their first visit to this place
	visit: number, -- which visit it is (1: the first of all)
	card: (name: string) -> boolean, -- is this one still in the hand that was dealt for this visit?
	times: (name: string) -> number, -- how often another one has come in this visit
	quiet: () -> boolean, -- nothing may happen just now: the hunter is near, a fight, a page, a fall
	loud: (name: string, reel: Reel.Reel) -> boolean, -- (for threads) run this now as the one fright there is; false: not now
	rows: any, -- this fright's own row of configs/Frights (`Kinds[name].With`), if it has one

	-- the player
	now: () -> number, -- seconds; only goes forward
	eye: () -> CFrame, -- where they look from, and whither
	feet: () -> Vector3, -- the ground they stand on
	speed: () -> number, -- studs a second, on the level
	facts: { [string]: any }, -- as the Director was told them, five times a second (docs/systems/Fear.md lists them)
	around: Sense.Around, -- what lies round their eyes, five times a second
	calm: boolean, -- they have asked for less motion: no jolt, nothing that flashes
	page: () -> string?, -- the title of what they are reading ("": the map); nil: nothing
	hold: () -> Hand?, -- the prompt their hand is at just now
	opened: () -> Hand?, -- the last one that was done (a chest, a lever)
	onStep: (fn: (run: number, duck: number) -> ()) -> (() -> ()), -- told of each of their own footfalls; answers how to stop

	others: () -> { Vector3 }, -- the ground under the other players that are near (60 studs) and alive

	-- the place
	cast: Sense.Cast, -- a ray against the earth and whatever is solid
	ground: (at: Vector3) -> number?, -- the height of the floor under a point
	colorOf: (stuff: Enum.Material) -> Color3?, -- of the earth
	find: (path: string) -> Instance?, -- in the area's own folder: "Marks.pocket1", "Bones"
	hunter: () -> (Vector3?, number), -- where the one who hunts is, and how far along the way (999: there is none)
	hunting: () -> Instance?, -- his model
	thing: (name: string) -> Instance?, -- what the place itself has not (configs/Frights.Shelf; "Lantern"): copy it, never move it

	-- what it is made of
	shades: typeof(Shades),
	dark: typeof(Dark),
	face: typeof(WallFace),
	far: typeof(FarFace),
	wallFace: () -> WallFace.Face, -- the face that lies in walls (there is one)
	farFace: () -> FarFace.Far, -- and the one at the end of passages
	say: (name: string, where: Voice.Where, share: number?, speed: number?) -> Voice.Said,
	jolt: (pitch: number, roll: number) -> (), -- the picture is thrown and springs back (degrees; up and right are +)
	kick: (offset: Vector3, seconds: number) -> (), -- the eyes are moved for a moment (studs)
	rumble: (share: number) -> (),
	word: (text: string, seconds: number) -> (), -- one word, large, in the middle of the screen (hardly ever)
	hush: (on: boolean) -> (), -- the sounds of the place go away and come back
	lids: (cover: number) -> (), -- their eyelids: 0 open .. 1 shut
	sheet: () -> GuiObject?, -- the page or the map they hold, as it lies on the screen, while it is open
	glint: (from: number, to: number, half: number) -> Glint?, -- a far flame that is seen just now
	cross: (g: Glint, seconds: number) -> (), -- something goes past in front of it
}

export type Module = {
	begin: (w: World, spot: any?) -> Reel.Reel?,
	spot: ((w: World) -> any?)?,
	waits: ((w: World) -> boolean)?,
}

--==========================================================================
-- WHAT MANY OF THEM NEED
--==========================================================================
-- The side (-1 left, 1 right) that was not the last one, three times in four.
local lastSide = 1
function Fright.side(w: World): number
	local side = if w.random:NextNumber() < 0.75 then -lastSide else lastSide
	lastSide = side
	return side
end

-- A level direction, turned by `degrees` to the right.
function Fright.turned(way: Vector3, degrees: number): Vector3
	return CFrame.Angles(0, math.rad(-degrees), 0):VectorToWorldSpace(way)
end

-- A point `far` studs away on the level, at the height of the floor there; as near as the wall lets it be (`room` before it).
function Fright.stand(w: World, from: Vector3, way: Vector3, far: number, room: number?): Vector3?
	local free = w.cast(from, way * (far + (room or 1.2)))
	local at = from + way * (if free then math.max(0, free.far - (room or 1.2)) else far)
	local y = w.ground(at)
	return if y then Vector3.new(at.X, y, at.Z) else nil
end

-- Do they look at `at`: within `half` degrees of the middle of the picture, with nothing solid between?
function Fright.sees(w: World, at: Vector3, half: number): boolean
	local eye = w.eye()
	local to = at - eye.Position
	local far = to.Magnitude
	if far < 0.05 or eye.LookVector:Dot(to / far) < math.cos(math.rad(half)) then
		return false
	end
	local hit = w.cast(eye.Position, to)
	return not hit or hit.far > far - 1
end

-- Is `at` outside the picture (or behind something)? `wide`: half the picture's width in degrees, with some to spare.
function Fright.unseen(w: World, at: Vector3, wide: number?): boolean
	return not Fright.sees(w, at, wide or 62)
end

-- Goes from a to b over the reel's k as something does that has weight: slow, quick, slow.
function Fright.ease(k: number): number
	return k * k * (3 - 2 * k)
end

--[[
	The blow all big ones share: the picture is thrown, the hands feel it, one low stroke that is not the hunter's.
]]
function Fright.strike(w: World, pitch: number, roll: number, share: number?)
	if not w.calm then
		w.jolt(pitch, roll)
	end
	w.rumble(share or 1)
end

return Fright

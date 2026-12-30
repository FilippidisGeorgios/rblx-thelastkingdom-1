--!strict
--[[
	HuntsmanWays (2026-12-30)
	WHERE the Huntsman of the King's Wood may come from and stand, and HOW he stands when somebody looks. Plain reckoning: it moves
	nothing and casts no ray, the world tells it what is free, how high the ground is and what is being looked at (Trial/Huntsman).

	  behind  a straight free lane that ends behind somebody whose hands are full
	  peek    a place at the edge of a trunk, so that one shoulder and one eye look out from behind it
	  step    a step of his legs that never goes into a burning fire's light: he goes round it, or out of it, or waits at its edge
	  still   which of his stills it is this time (configs/Forest.Huntsman.Stills): the nearer, the worse, and never the same twice

	Location: ServerScriptService.Server.Domain.HuntsmanWays (pure; Tests/Huntsman.spec).
]]

local Ways = {}

export type World = {
	ground: (x: number, z: number, near: number) -> number?, -- the height of the ground there (near this height)
	free: (from: Vector3, to: Vector3) -> boolean, -- nothing solid between the two
	seen: (at: Vector3) -> boolean, -- has anybody this place before their eyes?
}
export type Trunk = { at: Vector3, radius: number }
export type Peek = { at: Vector3, trunk: Trunk, side: number }

local HIGH = Vector3.new(0, 3, 0) -- the lanes are asked at this height: over the roots, under the boughs

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

--[[
	Somebody stands at `stand` with their hands at `fire`. The start of a lane `far` studs long that comes up behind them; nil: there
	is none. `def`: Side, how many degrees off straight behind it may lie (they can turn their head, and must not see him so); Wide,
	how much room he needs to either side; Over, how far behind them it has to be free; Rise, how much higher or lower it may begin.
]]
function Ways.behind(world: World, stand: Vector3, fire: Vector3, far: number, def: any): Vector3?
	local back = flat(stand - fire)
	if back.Magnitude < 0.1 then
		return nil
	end
	back = back.Unit
	for i = 0, math.floor(def.Side / 6) * 2 do
		local degrees = math.ceil(i / 2) * 6 * (if i % 2 == 1 then 1 else -1)
		local way = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(back)
		local start = stand + way * far
		local y = world.ground(start.X, start.Z, stand.Y)
		if not y or math.abs(y - stand.Y) > def.Rise then
			continue
		end
		start = Vector3.new(start.X, y, start.Z)
		local across = Vector3.new(-way.Z, 0, way.X)
		local free = true
		for _, side in { 0, -def.Wide, def.Wide } do
			if not world.free(start + across * side + HIGH, stand + across * side + way * def.Over + HIGH) then
				free = false
				break
			end
		end
		if free and not world.seen(start) then
			return start
		end
	end
	return nil
end

--[[
	A trunk near him that is thick enough, on the way between the two: where he has to stand so that `prey` sees one half of him.
	`def`: Radius, the thinnest that hides him; Within, how far from him it may be; From, To, how far from them.
]]
function Ways.peek(trunks: { Trunk }, prey: Vector3, him: Vector3, def: any): Peek?
	local best: Peek? = nil
	local bestFar = def.Within
	for _, trunk in trunks do
		local near = flat(trunk.at - him).Magnitude
		if trunk.radius < def.Radius or near > bestFar then
			continue
		end
		local to = flat(trunk.at - prey)
		if to.Magnitude < def.From or to.Magnitude > def.To then
			continue
		end
		local away = to.Unit
		local across = Vector3.new(-away.Z, 0, away.X)
		-- on the side he is on already
		local side = if flat(him - trunk.at):Dot(across) < 0 then -1 else 1
		local at = trunk.at + across * side * trunk.radius + away * (0.9 + trunk.radius * 0.35)
		best = { at = Vector3.new(at.X, him.Y, at.Z), trunk = trunk, side = side }
		bestFar = near
	end
	return best
end

--[[
	One step of `long` studs along `dir` from `feet`, on his way to `goal`; `glows`: the middles of the burning fires, `ring`: how
	far their light keeps him off. Nil: he stands (whoever he goes for is in the light, and he is at its edge).
]]
function Ways.step(feet: Vector3, dir: Vector3, long: number, goal: Vector3, glows: { Vector3 }, ring: number): Vector3?
	local nextFeet = feet + dir * long
	for _, g in glows do
		local from = flat(feet - g)
		local now, after = from.Magnitude, flat(nextFeet - g).Magnitude
		if after >= ring or after >= now then
			continue -- outside of it, or on his way out
		end
		local out = if now > 0.01 then from / now else -dir
		if now < ring - 0.05 then
			-- it began to burn over him
			return feet + out * math.min(long, ring - now)
		end
		if flat(goal - g).Magnitude < ring then
			return nil
		end
		-- round it, the shorter way
		local along = Vector3.new(-out.Z, 0, out.X)
		if along:Dot(flat(goal - feet)) < 0 then
			along = -along
		end
		local p = flat(feet + along * long - g)
		p = g + p.Unit * math.max(ring, p.Magnitude)
		return Vector3.new(p.X, feet.Y, p.Z)
	end
	return nextFeet
end

--[[
	The still for somebody `far` studs from him. `last`: the one he stood in before; `used`: those he has had; `roll`: 0..1, the dice;
	`trunk`: he stands behind one.
]]
function Ways.still(rows: { any }, far: number, last: string?, used: { [string]: boolean }, roll: number, trunk: boolean?): any
	local fits: { any } = {}
	local all = 0
	for _, row in rows do
		if row.trunk then
			if trunk then
				return row
			end
		elseif far >= row.from and far <= row.to and row.name ~= last and not (row.once and used[row.name]) then
			table.insert(fits, row)
			all += row.weight
		end
	end
	local at = roll * all
	for _, row in fits do
		at -= row.weight
		if at <= 0 then
			return row
		end
	end
	return fits[#fits]
end

return Ways

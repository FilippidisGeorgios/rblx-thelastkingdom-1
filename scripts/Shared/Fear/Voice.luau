--!strict
--[[
	Fear.Voice (2026-12-30)
	The sounds of the frights: rows of configs/Frights.Sounds, heard at a point of the world, at a thing, or at one ear. Each has
	its own cut (a sound that ends too late is a sound one can laugh at) and none is ever louder than the row says.

	    Voice.say("Scratch", at)                 -- at a point
	    Voice.say("Breath", "left")              -- a hand's breadth from the left ear, wherever the head turns
	    Voice.say("Blow", at, 0.7, 0.9)          -- seven tenths as loud, nine tenths as quick
	    local s = Voice.say("Hum", at); s.stop(0.4)

	A row: Id or Ids; Speed = a number or { from, to }; Volume (the loudness wanted divided by the clip's own peak); Peak, if it was
	measured; From = second of the clip where it begins; Cut = seconds after which it dies away within Fade; Near, Far = studs of
	the roll-off; Dull = decibels taken from what is high in it: heard through earth.

	They go into the group of the blows and voices (`TLK_Effects`), so the player's own volume holds for them and a hush does not.

	Location: ReplicatedStorage.Shared.Fear.Voice (client only; stepped by Client/Controllers/FrightController)
]]

local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Voice = {}

export type Row = {
	Id: string?,
	Ids: { string }?,
	Speed: any,
	Volume: number,
	Peak: number?,
	From: number?,
	Cut: number?,
	Fade: number?,
	Near: number?,
	Far: number?,
	Dull: number?,
}
-- a point of the world, a thing in it (or a point on one), or "left", "right", "behind" (at the ear)
export type Where = Vector3 | Instance | string
export type Said = { stop: (seconds: number?) -> (), alive: () -> boolean }

type One = {
	sound: Sound,
	point: Attachment?,
	ear: string?,
	volume: number,
	born: number,
	cut: number, -- when it begins to die away (seconds after it began)
	fade: number,
	done: boolean,
}

local EARS: { [string]: Vector3 } = {
	left = Vector3.new(-0.9, -0.1, 0.4),
	right = Vector3.new(0.9, -0.1, 0.4),
	behind = Vector3.new(0, -0.1, 1.1),
}
local LONGEST = 14 -- nothing of this lasts longer

local rows: { [string]: Row } = {}
local group: SoundGroup? = nil
local list: { One } = {}
local random = Random.new()

function Voice.start(sounds: { [string]: Row }, into: SoundGroup?)
	rows = sounds
	group = into
end

local function put(one: One, eye: CFrame)
	local point, ear = one.point, one.ear
	if point and ear then
		point.WorldPosition = eye:PointToWorldSpace(EARS[ear] or EARS.behind)
	end
end

local function drop(one: One)
	one.done = true
	if one.point then
		one.point:Destroy()
	end
	one.sound:Destroy()
end

function Voice.say(name: string, where: Where, share: number?, speed: number?): Said
	local row = rows[name]
	if not row then
		warn("[Fear] no sound named " .. name)
		return {
			stop = function() end,
			alive = function()
				return false
			end,
		}
	end
	local ids = row.Ids
	local s = Instance.new("Sound")
	s.Name = "Fear_" .. name
	s.SoundId = if ids then ids[random:NextInteger(1, #ids)] else row.Id or ""
	local quick = if type(row.Speed) == "table" then random:NextNumber(row.Speed[1], row.Speed[2]) else row.Speed or 1
	s.PlaybackSpeed = quick * (speed or 1)
	s.Volume = row.Volume * (share or 1)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.SoundGroup = group
	if row.Dull then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.HighGain, eq.MidGain, eq.LowGain = -math.abs(row.Dull), -math.abs(row.Dull) * 0.45, 0
		eq.Parent = s
	end
	local point: Attachment? = nil
	local ear: string? = nil
	if typeof(where) == "Instance" then
		s.Parent = where
	else
		local a = Instance.new("Attachment")
		a.Name = "Fear_" .. name
		a.Parent = Workspace.Terrain
		point = a
		if type(where) == "string" then
			ear = where
		else
			a.WorldPosition = where :: Vector3
		end
		s.Parent = a
	end
	s.RollOffMinDistance = if ear then 1.5 else row.Near or 6
	s.RollOffMaxDistance = if ear then 20 else row.Far or 70
	if row.From then
		s.TimePosition = row.From
	end
	local one: One = {
		sound = s,
		point = point,
		ear = ear,
		volume = s.Volume,
		born = os.clock(),
		cut = math.min(row.Cut or LONGEST, LONGEST),
		fade = row.Fade or 0.12,
		done = false,
	}
	local camera = Workspace.CurrentCamera
	if camera then
		put(one, camera.CFrame)
	end
	s:Play()
	table.insert(list, one)
	return {
		stop = function(seconds: number?)
			one.cut = math.min(one.cut, os.clock() - one.born)
			one.fade = math.max(seconds or 0.12, 0.02)
		end,
		alive = function()
			return not one.done
		end,
	}
end

-- At every picture: those at the ear go with the head, those that have been heard long enough die away.
function Voice.step(eye: CFrame)
	local now = os.clock()
	for i = #list, 1, -1 do
		local one = list[i]
		local age = now - one.born
		if not one.done and one.sound.Parent then
			put(one, eye)
			if age > one.cut then
				one.sound.Volume = one.volume * math.max(0, 1 - (age - one.cut) / one.fade)
			end
		end
		-- (a clip that ended by itself: it plays no more, some time after it was begun)
		if one.done or not one.sound.Parent or age > one.cut + one.fade or (age > 0.6 and one.sound.IsLoaded and not one.sound.IsPlaying) then
			table.remove(list, i)
			if not one.done then
				drop(one)
			end
		end
	end
end

-- All of them die away within `seconds`.
function Voice.clear(seconds: number?)
	local now = os.clock()
	for _, one in list do
		one.cut = math.min(one.cut, now - one.born)
		one.fade = math.max(seconds or 0.2, 0.02)
	end
end

-- How many are being heard (for the tests).
function Voice.count(): number
	return #list
end

function Voice.group(): SoundGroup?
	local g = SoundService:FindFirstChild("TLK_Effects")
	return if g and g:IsA("SoundGroup") then g else nil
end

return Voice

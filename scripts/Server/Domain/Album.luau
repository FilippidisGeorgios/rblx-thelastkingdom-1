--!strict
--[[
	Album (domain)
	The player's own story in pictures (configs/Album): which are found, which comes next, which chapters are whole.

	In the profile:  album = { found = { ["supper"] = when }, seen = { ["home"] = when } }
	`found` is for good. `seen` says which scenes the player has watched, so that a new one can be pointed at.

	Pure: a profile table and the config table in, the profile changed and a result out.

	Location: ServerScriptService.Server.Domain.Album
]]

local Album = {}

export type Record = { found: { [string]: number }, seen: { [string]: number } }
export type PictureView = { id: string, name: string, line: string, image: string, found: boolean }
export type ChapterView = { id: string, name: string, pictures: { PictureView }, found: number, whole: boolean, seen: boolean }
export type View = { chapters: { ChapterView }, found: number, total: number, whole: boolean, seenAll: boolean }
export type Found = { id: string, name: string, line: string, image: string, number: number, total: number, chapter: string?, whole: boolean }

Album.ALL = "all" -- the scene of the whole story, in `seen`

function Album.new(): Record
	return { found = {}, seen = {} }
end

local function box(profile: { [string]: any }): Record
	local r = profile.album
	if type(r) ~= "table" then
		r = Album.new()
		profile.album = r
	end
	r.found = r.found or {}
	r.seen = r.seen or {}
	return r
end

-- Every picture, in the order of the story.
function Album.order(cfg: any): { string }
	local out: { string } = {}
	for _, chapter in cfg.Chapters do
		for _, id in chapter.pictures do
			table.insert(out, id)
		end
	end
	return out
end

-- The next one of the story this player has not found. Nil when the album is full.
function Album.next(profile: { [string]: any }, cfg: any): string?
	local found = box(profile).found
	for _, id in Album.order(cfg) do
		if found[id] == nil then
			return id
		end
	end
	return nil
end

function Album.count(profile: { [string]: any }, cfg: any): number
	local found, n = box(profile).found, 0
	for _, id in Album.order(cfg) do
		if found[id] ~= nil then
			n += 1
		end
	end
	return n
end

--[[
	The places of one run for one player: one out of each group of `cfg.Places`, no more than `PerRun` and no more than there
	are pictures left. `pick(n)` gives a whole number 1..n.
]]
function Album.deal(profile: { [string]: any }, cfg: any, pick: (n: number) -> number): { any }
	local left = #Album.order(cfg) - Album.count(profile, cfg)
	local out = {}
	for _, group in cfg.Places do
		if #out < math.min(cfg.PerRun, left) and #group > 0 then
			table.insert(out, group[math.clamp(pick(#group), 1, #group)])
		end
	end
	return out
end

local function chapterOf(cfg: any, id: string): any
	for _, chapter in cfg.Chapters do
		if table.find(chapter.pictures, id) then
			return chapter
		end
	end
	return nil
end

local function isWhole(found: { [string]: number }, chapter: any): boolean
	for _, id in chapter.pictures do
		if found[id] == nil then
			return false
		end
	end
	return true
end

-- Puts the next picture of the story into the album. Nil when there is none left.
function Album.take(profile: { [string]: any }, cfg: any, now: number): Found?
	local id = Album.next(profile, cfg)
	if not id then
		return nil
	end
	local found = box(profile).found
	found[id] = now
	local chapter = chapterOf(cfg, id)
	local p = cfg.Pictures[id]
	local total = #Album.order(cfg)
	local n = Album.count(profile, cfg)
	return {
		id = id,
		name = p.name,
		line = p.line,
		image = p.image,
		number = n,
		total = total,
		chapter = if chapter and isWhole(found, chapter) then chapter.name else nil, -- the chapter this one made whole
		whole = n >= total,
	}
end

-- May this scene be played? `id`: a chapter's, or Album.ALL.
function Album.mayWatch(profile: { [string]: any }, cfg: any, id: string): boolean
	local found = box(profile).found
	if id == Album.ALL then
		return Album.next(profile, cfg) == nil
	end
	for _, chapter in cfg.Chapters do
		if chapter.id == id then
			return isWhole(found, chapter)
		end
	end
	return false
end

function Album.watched(profile: { [string]: any }, id: string, now: number)
	local seen = box(profile).seen
	seen[id] = seen[id] or now
end

-- What the album in the lobby shows. A picture not found gives away nothing but that it is missing.
function Album.view(profile: { [string]: any }, cfg: any): View
	local r = box(profile)
	local chapters: { ChapterView } = {}
	for _, chapter in cfg.Chapters do
		local pictures: { PictureView } = {}
		local n = 0
		for _, id in chapter.pictures do
			local p = cfg.Pictures[id]
			local has = r.found[id] ~= nil
			if has then
				n += 1
			end
			table.insert(pictures, {
				id = id,
				name = if has then p.name else "",
				line = if has then p.line else "",
				image = if has then p.image else "",
				found = has,
			})
		end
		table.insert(chapters, {
			id = chapter.id,
			name = chapter.name,
			pictures = pictures,
			found = n,
			whole = n == #chapter.pictures,
			seen = r.seen[chapter.id] ~= nil,
		})
	end
	local total = #Album.order(cfg)
	local count = Album.count(profile, cfg)
	return { chapters = chapters, found = count, total = total, whole = count >= total, seenAll = r.seen[Album.ALL] ~= nil }
end

return Album

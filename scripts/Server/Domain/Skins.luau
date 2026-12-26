--!strict
--[[
	Skins (domain)
	Which looks a player owns, which one each weapon wears, and where the rest are found (configs/Skins). The SERVER owns all
	of it: a client may only ask to wear a skin, and `wear` says no to one that is not theirs.

	In the profile:  skins = { owned = { [skinId] = when }, worn = { [weaponId] = skinId } }
	The skins everybody starts with (`Source.Kind = "start"`) are never written down: they are owned by rule, so an old
	profile has them too, and they can never be lost.

	Pure: a profile table and the config in, the profile changed and a result out.

	Location: ServerScriptService.Server.Domain.Skins
]]

local Skins = {}

export type Source = { Kind: string, Area: number?, Level: number?, Step: number? }

export type SkinView = {
	id: string,
	name: string,
	rarity: string,
	line: string,
	owned: boolean,
	worn: boolean,
	where: string, -- how it is got, in words ("Clear the stables")
}

export type WeaponView = {
	id: string,
	name: string,
	icon: string,
	locked: string?, -- why, when the weapon is not in the game yet
	worn: string?, -- the skin it wears
	owned: number,
	total: number,
	skins: { SkinView },
}

local function box(profile: { [string]: any }): { owned: { [string]: any }, worn: { [string]: string } }
	local skins = profile.skins
	if type(skins) ~= "table" then
		skins = {}
		profile.skins = skins
	end
	skins.owned = skins.owned or {}
	skins.worn = skins.worn or {}
	return skins
end

-- The place of a rarity on the road from plain to fine (1..5); 0 for one nobody knows.
function Skins.rank(cfg: any, rarity: string): number
	for i, r in cfg.Rarities do
		if r.Id == rarity then
			return i
		end
	end
	return 0
end

-- The skin a weapon has when nothing was chosen: the one everybody starts with. Nil for a weapon that is not in the game.
function Skins.starter(cfg: any, weaponId: string): string?
	for id, skin in cfg.List do
		if skin.Weapon == weaponId and skin.Source.Kind == "start" then
			return id
		end
	end
	return nil
end

function Skins.owns(profile: { [string]: any }, cfg: any, skinId: string): boolean
	local skin = cfg.List[skinId]
	if not skin then
		return false
	end
	return skin.Source.Kind == "start" or box(profile).owned[skinId] ~= nil
end

--[[
	Puts a skin among the player's own. Returns true when it is NEW to them; false when they had it, or when no such skin
	exists. `now` is os.time().
]]
function Skins.give(profile: { [string]: any }, cfg: any, skinId: string, now: number): boolean
	if not cfg.List[skinId] or Skins.owns(profile, cfg, skinId) then
		return false
	end
	box(profile).owned[skinId] = now
	return true
end

-- The skin `weaponId` wears now: what was chosen while it is still a skin of that weapon and theirs, else the starter.
function Skins.worn(profile: { [string]: any }, cfg: any, weaponId: string): string?
	local chosen = box(profile).worn[weaponId]
	local skin = chosen and cfg.List[chosen]
	if skin and skin.Weapon == weaponId and Skins.owns(profile, cfg, chosen) then
		return chosen
	end
	return Skins.starter(cfg, weaponId)
end

--[[
	The player asks a weapon to wear a skin. Returns the weapon's id, or nil and why:
	  "no such skin"   nobody defined it
	  "not yours"      it has not been found yet
]]
function Skins.wear(profile: { [string]: any }, cfg: any, skinId: string): (string?, string?)
	local skin = cfg.List[skinId]
	if not skin then
		return nil, "no such skin"
	end
	if not Skins.owns(profile, cfg, skinId) then
		return nil, "not yours"
	end
	box(profile).worn[skin.Weapon] = skinId
	return skin.Weapon, nil
end

-- The skins found when area `index` is cleared (sorted, so the news of two is always told in the same order).
function Skins.foundInArea(cfg: any, index: number): { string }
	local out: { string } = {}
	for id, skin in cfg.List do
		if skin.Source.Kind == "area" and skin.Source.Area == index then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

-- The skins found when a run is won.
function Skins.foundInVictory(cfg: any): { string }
	local out: { string } = {}
	for id, skin in cfg.List do
		if skin.Source.Kind == "victory" then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

-- How a skin is got, in a few words for its square.
function Skins.where(cfg: any, skin: any): string
	local source: Source = skin.Source
	if source.Kind == "start" then
		return "Yours from the first day"
	elseif source.Kind == "area" then
		return "Clear " .. (cfg.AreaNames[source.Area :: number] or ("area " .. tostring(source.Area)))
	elseif source.Kind == "victory" then
		return "Win a run"
	elseif source.Kind == "level" then
		return ("Prize of level %d"):format(source.Level :: number)
	elseif source.Kind == "pass" then
		return ("Battle pass, step %d"):format(source.Step :: number)
	end
	return ""
end

-- The whole Equipment page for one player: every weapon of the list with its skins, plain to fine.
function Skins.view(profile: { [string]: any }, cfg: any): { WeaponView }
	local out: { WeaponView } = {}
	for _, weapon in cfg.Weapons do
		local worn = if weapon.Locked then nil else Skins.worn(profile, cfg, weapon.Id)
		local list: { SkinView } = {}
		local owned = 0
		for id, skin in cfg.List do
			if skin.Weapon == weapon.Id then
				local mine = Skins.owns(profile, cfg, id)
				if mine then
					owned += 1
				end
				table.insert(list, {
					id = id,
					name = skin.Name,
					rarity = skin.Rarity,
					line = skin.Line,
					owned = mine,
					worn = id == worn,
					where = Skins.where(cfg, skin),
				})
			end
		end
		table.sort(list, function(a, b)
			local ra, rb = Skins.rank(cfg, a.rarity), Skins.rank(cfg, b.rarity)
			if ra ~= rb then
				return ra < rb
			end
			-- of two alike, the one everybody has comes first
			local sa, sb = cfg.List[a.id].Source.Kind == "start", cfg.List[b.id].Source.Kind == "start"
			if sa ~= sb then
				return sa
			end
			return a.name < b.name
		end)
		table.insert(out, {
			id = weapon.Id,
			name = weapon.Name,
			icon = weapon.Icon,
			locked = weapon.Locked,
			worn = worn,
			owned = owned,
			total = #list,
			skins = list,
		})
	end
	return out
end

return Skins

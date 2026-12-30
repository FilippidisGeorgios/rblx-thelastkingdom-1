--!strict
--[[
	ProfileSchema.spec
	Validates the persistent profile contract: a fresh default is stamped with the
	current version, zeroed currency/xp/level and empty containers; migrate() is
	idempotent for a current profile and upgrades a v1 profile to v2.

	Location: TestService.Tests.ProfileSchema.spec
]]

local ServerScriptService = game:GetService("ServerScriptService")
local ProfileSchema = require(ServerScriptService.Server.Domain.ProfileSchema)

return function(t: any)
	t.test("a profile from before the frights were counted gets an empty count, and keeps one it has", function()
		local old: any = ProfileSchema.default()
		old.version, old.frights = 9, nil
		assert(next(ProfileSchema.migrate(old).frights) == nil and old.version == ProfileSchema.VERSION)
		local new: any = ProfileSchema.default()
		new.frights.dark = 2
		assert(ProfileSchema.migrate(new).frights.dark == 2)
	end)

	t.test("a default profile has the current version, zeroed currency/xp/level, empty containers", function()
		local p = ProfileSchema.default()
		assert(p.version == ProfileSchema.VERSION, "default should stamp the current schema version")
		assert(p.currency == 0, "default currency should be 0")
		assert(p.xp == 0, "default xp should be 0")
		assert(p.level == 1, "default level should be 1")
		for _, field in { "inventory", "upgrades", "stats", "unlockedLore", "achievements" } do
			local container = (p :: any)[field]
			assert(type(container) == "table", field .. " should be a table")
			assert(next(container) == nil, field .. " should start empty")
		end
	end)

	t.test("migrate is idempotent for a current profile", function()
		local p = ProfileSchema.default()
		local migrated = ProfileSchema.migrate(p)
		assert(migrated == p, "migrate returns the same profile")
		assert(migrated.version == ProfileSchema.VERSION, "stays at the current version")
	end)

	t.test("migrate upgrades a v1 profile (no xp/level) to v2, preserving data", function()
		local old: any = {
			version = 1,
			currency = 42,
			inventory = {},
			upgrades = {},
			stats = {},
			unlockedLore = {},
			achievements = {},
		}
		local migrated = ProfileSchema.migrate(old)
		assert(migrated.version == ProfileSchema.VERSION, "bumped to the current version")
		assert(migrated.xp == 0, "xp backfilled to 0")
		assert(migrated.level == 1, "level backfilled to 1")
		assert(migrated.currency == 42, "existing data preserved")
	end)

	t.test("a v4 profile migrates to v5 with an empty account, keeping everything it had", function()
		local old: any = ProfileSchema.default()
		old.version = 4
		old.account = nil
		old.currency = 77
		old.stash = { bone_dust = 3 }
		local migrated = ProfileSchema.migrate(old)
		assert(migrated.version == ProfileSchema.VERSION and ProfileSchema.VERSION >= 5, "the schema is up to date")
		assert(type(migrated.account) == "table" and next(migrated.account) == nil, "an empty account")
		assert(migrated.currency == 77 and migrated.stash.bone_dust == 3, "nothing else touched")
	end)

	t.test("a v5 profile migrates to v6 with empty settings and no prizes claimed, keeping everything it had", function()
		local old: any = ProfileSchema.default()
		old.version = 5
		old.settings = nil
		old.prizes = nil
		old.currency = 12
		old.account = { id = "TLK-0000-0001-X" }
		local migrated = ProfileSchema.migrate(old)
		assert(migrated.version == ProfileSchema.VERSION and ProfileSchema.VERSION >= 6, "the schema is up to date")
		assert(type(migrated.settings) == "table" and next(migrated.settings) == nil, "no choices yet")
		assert(next(migrated.prizes.claimed) == nil and next(migrated.prizes.titles) == nil, "no prizes taken")
		assert(migrated.currency == 12 and migrated.account.id == "TLK-0000-0001-X", "nothing else touched")
		-- and a half-written prizes table is mended, not replaced
		local half: any = ProfileSchema.default()
		half.prizes = { claimed = { ["5"] = 100 } }
		local mended = ProfileSchema.migrate(half)
		assert(mended.prizes.claimed["5"] == 100 and mended.prizes.titles ~= nil, "claimed kept, titles added")
	end)

	t.test("a v6 profile migrates to v7 as one who is not new; a fresh one has not seen the opening", function()
		local old: any = ProfileSchema.default()
		old.version = 6
		old.opening = nil
		old.currency = 9
		local migrated = ProfileSchema.migrate(old)
		assert(migrated.version == ProfileSchema.VERSION and ProfileSchema.VERSION >= 7, "the schema is up to date")
		assert(migrated.opening.seen > 0 and migrated.opening.tries == 0, "counts as seen")
		assert(migrated.currency == 9, "nothing else touched")
		assert(ProfileSchema.default().opening.seen == 0, "a new player has not seen it")
	end)

	t.test("stamp gives the Company number once, never changes it, and follows the names", function()
		local p = ProfileSchema.default()
		ProfileSchema.stamp(p, { userId = 2062889722, name = "Cookies11f", displayName = "Cookie" }, 1000)
		local id = p.account.id
		assert(id ~= nil and id:sub(1, 4) == "TLK-", "a Company number: " .. tostring(id))
		assert(p.account.userId == 2062889722 and p.account.name == "Cookies11f", "the account")
		assert(p.account.since == 1000 and p.account.lastSeen == 1000, "first seen")

		ProfileSchema.stamp(p, { userId = 2062889722, name = "Cookies11f", displayName = "New Nick" }, 5000)
		assert(p.account.id == id, "the number is never changed")
		assert(p.account.displayName == "New Nick", "a new display name is followed")
		assert(p.account.since == 1000 and p.account.lastSeen == 5000, "since stays, last seen moves")
	end)

	t.test("a Company number stamped long ago is kept even if it differs from what the scheme gives now", function()
		local p = ProfileSchema.default()
		p.account.id = "TLK-OLD0-0000-0"
		ProfileSchema.stamp(p, { userId = 5, name = "A", displayName = "A" }, 1)
		assert(p.account.id == "TLK-OLD0-0000-0", "the first number given stays")
	end)

	t.test("a v7 profile migrates to v8 with no skins found and the pass not begun, keeping everything it had", function()
		local old: any = ProfileSchema.default()
		old.version = 7
		old.skins = nil
		old.pass = nil
		old.currency = 31
		old.prizes.titles["The Unbowed"] = true
		local migrated = ProfileSchema.migrate(old)
		assert(migrated.version == ProfileSchema.VERSION and ProfileSchema.VERSION >= 8, "the schema is up to date")
		assert(next(migrated.skins.owned) == nil and next(migrated.skins.worn) == nil, "nothing found yet")
		assert(migrated.pass.xp == 0 and next(migrated.pass.claimed) == nil, "the pass not begun")
		assert(migrated.currency == 31 and migrated.prizes.titles["The Unbowed"], "nothing else touched")
	end)
end

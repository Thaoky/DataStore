--[[	*** Fixtures ***

Builders for the SavedVariables of a previous session, in the format DataStore writes them.
--]]

local fixtures = {}

-- A Set & List container (see API/Utility.lua), from a list of keys. The ID of a key is its position in the list.
-- ex: fixtures.SetAndList({ "Default.Realm.A", "Default.Realm.B" })
--	=> { Set = { ["Default.Realm.A"] = 1, ["Default.Realm.B"] = 2 }, List = { "Default.Realm.A", "Default.Realm.B" }, Count = 2 }
function fixtures.SetAndList(keys)
	local container = { Set = {}, List = {}, Count = 0 }

	for index, key in ipairs(keys) do
		container.List[index] = key
		container.Set[key] = index
		container.Count = container.Count + 1
	end

	return container
end

-- SavedVariables of a previous session, containing these characters (and optionally guilds)
-- ex: fixtures.SavedVariables({ characters = { "Default.Realm.A" }, guilds = { "Default.Realm.Guild" } })
function fixtures.SavedVariables(options)
	return {
		DataStore_CharacterIDs = fixtures.SetAndList(options.characters or {}),
		DataStore_GuildIDs = fixtures.SetAndList(options.guilds or {}),
		DataStore_CharacterGUIDs = options.guids or {},
		DataStore_CharacterGuilds = options.characterGuilds or {},
		DataStore_GuildFactions = options.guildFactions or {},
		DataStore_ConnectedRealms = options.connectedRealms or {},
		DataStore_RealmNames = options.realmNames or {},
		DataStore_AltGroups = options.altGroups or {},
	}
end

return fixtures

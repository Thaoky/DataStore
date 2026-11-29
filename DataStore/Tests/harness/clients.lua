--[[	*** Simulated game clients ***

DataStore ships a single code base to every WoW client listed in its .toc. Each profile below describes what one
client's API returns for the logged-in player, so that the same tests can be run against all of them.

Values for Forever were measured in-game (build 16001) :
	- GetRealmName() and GetNormalizedRealmName() return "", GetRealmID() returns 0, at every stage of the loading process.
	- UnitName("player") returns the first name AND the surname.
	- The ruleset can be read from C_GameRules.IsGameRuleActive(Enum.GameRule.<x>Ruleset), as early as file load.
--]]

local clients = {}

-- Realm based clients : these are expected to behave identically before and after any Forever specific change.
clients.Retail = {
	buildVersion = 120105,
	realm = "Marécage de Zangar",			-- non-ASCII characters and spaces on purpose
	normalizedRealm = "MarécagedeZangar",	-- what GetNormalizedRealmName() returns, also the realm format of GetGuildInfo()
	realmID = 1,
	playerName = "Thaoky",
	faction = "Alliance",
	guid = "Player-1-00000001",
	expansionLevel = 11,
}

clients.Mists = {
	buildVersion = 50504,
	realm = "Mirage Raceway",
	normalizedRealm = "MirageRaceway",
	realmID = 2,
	playerName = "Alyndra",
	faction = "Horde",
	guid = "Player-2-00000002",
	expansionLevel = 4,
}

clients.TBC = {
	buildVersion = 20505,
	realm = "Spineshatter",
	normalizedRealm = "Spineshatter",
	realmID = 3,
	playerName = "Brannoc",
	faction = "Alliance",
	guid = "Player-3-00000003",
	expansionLevel = 1,
}

clients.Classic = {
	buildVersion = 11509,
	realm = "Pyrewood Village",
	normalizedRealm = "PyrewoodVillage",
	realmID = 4,
	playerName = "Corwyn",
	faction = "Horde",
	guid = "Player-4-00000004",
	expansionLevel = 0,
}

-- The Forever client has "rulesets" instead of realms
clients.Forever = {
	buildVersion = 16001,
	realm = "",
	normalizedRealm = "",
	realmID = 0,
	playerName = "Elara",
	playerSurname = "Dawnwhisper",
	faction = "Alliance",
	guid = "Player-7055-00000005",
	expansionLevel = 0,
	regionalUniqueNames = true,
	gameRules = { PvPRuleset = false, RPRuleset = true, HardcoreRuleset = false }, -- The "Roleplay" ruleset
}

-- Clients that still have realms, in .toc order
clients.RealmBased = { "Retail", "Mists", "TBC", "Classic" }

-- Returns a copy of a profile, with optional overrides : clients.Get("Forever", { gameRules = { ... } })
function clients.Get(name, overrides)
	local base = assert(clients[name], "Unknown client profile: " .. tostring(name))
	local profile = { name = name }

	for k, v in pairs(base) do profile[k] = v end
	for k, v in pairs(overrides or {}) do profile[k] = v end

	return profile
end

return clients

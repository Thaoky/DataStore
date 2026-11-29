--[[	*** DataStore test sandbox ***

Loads the real DataStore add-on files into an isolated environment that imitates a WoW client, so that DataStore
can be tested outside of the game.

Each sandbox gets its own set of globals (Lua 5.1 setfenv), so tests can not leak state into each other.
The sequence imitates the game's :
	1) SavedVariables from the previous session are restored as globals
	2) The files listed in DataStore.toc are executed, in order
	3) ADDON_LOADED, then PLAYER_LOGIN are triggered

Usage :
	local ds = Sandbox.Boot("Retail")							-- fresh install, logged in
	local ds = Sandbox.Boot("Forever", { savedVariables = sv })	-- next session, with data from a previous one
	ds.DataStore:GetCharacters()
	local sv = ds:SavedVariables()								-- what the game would write to disk at logout
	ds:FireEvent("PLAYER_GUILD_UPDATE")							-- a game event, after login
--]]

local Sandbox = {}

local ADDON_NAME = "DataStore"

-- The XML files of the .toc that are not executed, and why
local SKIPPED_XML = {
	["Embeds.xml"] = "third party libraries, replaced by stubs",
	["Options.xml"] = "options UI",
}

-- ** Helpers **

local function ReadFile(path)
	local file = assert(io.open(path, "rb"))
	local content = file:read("*a")
	file:close()
	return content
end

local function DeepCopy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for k, v in pairs(value) do copy[DeepCopy(k)] = DeepCopy(v) end
	return copy
end

-- An object on which any method can be called, and does nothing.
local function Stub()
	return setmetatable({}, { __index = function() return function() end end })
end

-- WoW's strsplit : 'delimiters' is a set of characters, empty pieces are kept.
-- ex: strsplit(".", "Default..Elara") returns "Default", "", "Elara"
local function strsplit(delimiters, text, maxPieces)
	local pattern = "[" .. delimiters:gsub("[%]%^%-%%]", "%%%0") .. "]"
	local pieces = {}
	local start = 1

	while not maxPieces or #pieces < maxPieces - 1 do
		local s, e = text:find(pattern, start)
		if not s then break end
		table.insert(pieces, text:sub(start, s - 1))
		start = e + 1
	end
	table.insert(pieces, text:sub(start))

	return unpack(pieces)
end

local function wipe(t)
	for k in pairs(t) do t[k] = nil end
	return t
end

-- ** TOC parsing **

-- Returns the files listed in a .toc, in load order, and the declared SavedVariables
local function ParseToc(addonDir)
	local files, savedVariables = {}, {}

	for line in ReadFile(addonDir .. "/" .. ADDON_NAME .. ".toc"):gmatch("[^\r\n]+") do
		line = line:match("^%s*(.-)%s*$")

		local sv = line:match("^##%s*SavedVariables:%s*(.+)$")
		if sv then
			for name in sv:gmatch("[^,%s]+") do table.insert(savedVariables, name) end

		elseif line ~= "" and not line:find("^#") then		-- "#" = commented out, "##" = metadata
			table.insert(files, (line:gsub("\\", "/")))
		end
	end

	return files, savedVariables
end

-- Returns the files included by an XML file (<Script file="..."/> and <Include file="..."/>), relative to the add-on
local function ParseXml(addonDir, xmlPath)
	local folder = xmlPath:match("^(.*)/")
	local files = {}

	for tag, path in ReadFile(addonDir .. "/" .. xmlPath):gmatch("<(%a+)%s+file%s*=%s*\"([^\"]+)\"") do
		if tag == "Script" or tag == "Include" then
			path = path:gsub("\\", "/")
			table.insert(files, folder and (folder .. "/" .. path) or path)
		end
	end

	return files
end

-- ** Fake AddonFactory **
-- AddonFactory is a separate library (Thaoky/AddonFactory), only the parts used by DataStore are imitated.

local function CreateAddonFactory(sandbox, env)
	local AF = {
		buildVersion = sandbox.client.buildVersion,
		Classes = "AddonFactory.Classes",
	}

	-- Version flags : same logic as AddonFactory/Core/Tools.lua
	local version = AF.buildVersion
	if version >= 60000 then
		AF.isRetail = true
		AF.isMainline = true
	elseif version >= 50000 then
		AF.isMists = true
	elseif version >= 40000 then
		AF.isCata = true
	elseif version >= 30000 then
		AF.isWotLK = true
	elseif version >= 20000 then
		AF.isTBC = true
	elseif version >= 16000 and version < 20000 then
		AF.isForever = true
		AF.isMainline = true
	else
		AF.isClassic = true
	end

	-- Same logic as AddonFactory/Core/Tools.lua
	function AF:GetPlayerName()
		local firstName, lastName = env.UnitName("player")
		return lastName and string.format("%s %s", firstName, lastName) or firstName
	end

	function AF:OnAddonLoaded(name, callback)
		table.insert(sandbox.addonLoadedCallbacks, { name = name, callback = callback })
	end

	function AF:OnPlayerLogin(callback)
		table.insert(sandbox.loginCallbacks, callback)
	end

	function AF:GetTable() return {} end
	function AF:ReleaseTable() end

	function AF:ListenToEvent(owner, event, callback)
		sandbox.listeners[event] = callback
	end

	function AF:StopListeningToEvent(owner, event)
		sandbox.listeners[event] = nil
	end

	function AF:Broadcast(message, ...)
		table.insert(sandbox.broadcasts, { message = message, ... })
	end

	-- Locales : only enUS is active
	local locales = {}

	function AF:SetDefaultLocale(addonName, locale)
		locales[addonName] = setmetatable({}, {
			__newindex = function(t, k, v) rawset(t, k, v == true and k or v) end,
		})
		return locales[addonName]
	end

	function AF:SetLocale(addonName, locale)
		return nil			-- the client is enUS, so other locales are ignored
	end

	function AF:GetLocale(addonName)
		return locales[addonName]
	end

	return AF
end

-- ** Fake LibStub **

local function CreateLibStub(sandbox)
	-- LibSerialize : instead of serializing, keep the values aside, and return a token that refers to them.
	-- Messages sent through ChatThrottleLib can then be inspected in sandbox.sentMessages
	local LibSerialize = {}
	function LibSerialize:Serialize(...)
		table.insert(sandbox.serialized, { ... })
		return "LibSerialize#" .. #sandbox.serialized
	end

	-- Minimal "Dictionary" class from AddonFactory.Classes, used by API/AltGroups.lua
	local function NewDictionary()
		local dictionary = { data = {} }
		function dictionary:AttachTo(t) self.data = t end
		function dictionary:Count()
			local n = 0
			for _ in pairs(self.data) do n = n + 1 end
			return n
		end
		return dictionary
	end

	local libraries = {
		["LibSerialize"] = LibSerialize,
		["LibMVC-1.0"] = {
			GetService = function(self, name)
				return { New = function(self, className) return NewDictionary() end }
			end,
		},
	}

	local LibStub = { GetLibrary = function(self, name) return libraries[name] or Stub() end }
	return setmetatable(LibStub, { __call = function(self, name) return self:GetLibrary(name) end })
end

-- ** Fake WoW API **

local function CreateEnvironment(sandbox)
	local client = sandbox.client
	local env = {}

	-- Lua standard library, as exposed by the WoW client
	for _, name in ipairs({
		"assert", "error", "ipairs", "next", "pairs", "pcall", "print", "rawequal", "rawget", "rawset", "select",
		"setmetatable", "getmetatable", "tonumber", "tostring", "type", "unpack", "xpcall",
		"string", "table", "math", "coroutine",
	}) do
		env[name] = _G[name]
	end
	env._G = env

	-- WoW global aliases
	env.format, env.strlower, env.strupper, env.strsub = string.format, string.lower, string.upper, string.sub
	env.strfind, env.strmatch, env.gsub, env.gmatch, env.strlen = string.find, string.match, string.gsub, string.gmatch, string.len
	env.strtrim = function(s) return (s:match("^%s*(.-)%s*$")) end
	env.strsplit = strsplit
	env.strjoin = function(delimiter, ...) return table.concat({ ... }, delimiter) end
	env.tinsert, env.tremove, env.sort, env.wipe = table.insert, table.remove, table.sort, wipe
	env.max, env.min, env.floor, env.ceil, env.abs = math.max, math.min, math.floor, math.ceil, math.abs
	env.time, env.date = os.time, os.date

	-- Messages printed by the add-on are captured
	env.print = function(...)
		local parts = {}
		for i = 1, select("#", ...) do parts[i] = tostring(select(i, ...)) end
		table.insert(sandbox.printed, table.concat(parts, " "))
	end
	env.DEFAULT_CHAT_FRAME = { AddMessage = function(self, text) table.insert(sandbox.printed, text) end }

	-- Client & player
	env.GetBuildInfo = function() return "test", "0", "Jan 1 2026", client.buildVersion end
	env.GetLocale = function() return "enUS" end
	env.GetExpansionLevel = function() return client.expansionLevel end
	env.GetRealmName = function() return client.realm end
	env.GetNormalizedRealmName = function() return client.normalizedRealm end
	env.GetRealmID = function() return client.realmID end
	env.UnitName = function(unit)
		if unit == "player" then return client.playerName, client.playerSurname end
	end
	env.UnitFactionGroup = function(unit) return client.faction, client.faction end
	env.UnitGUID = function(unit) if unit == "player" then return client.guid end end
	env.GetAutoCompleteRealms = function() return client.connectedRealms end

	if client.regionalUniqueNames ~= nil then
		env.RegionalUniqueNamesEnabled = function() return client.regionalUniqueNames end
	end

	-- Guild
	-- On a normal login, GetGuildInfo("player") returns nil until the game sends the first guild event (see :FireEvent).
	-- After a /reload, the guild is known right away (see options.reload in Sandbox.Load).
	env.GetGuildInfo = function(unit)
		local guild = client.guild
		if unit == "player" and guild and sandbox.guildInfoReady then
			return guild.name, guild.rankName, guild.rankIndex, guild.realm
		end
	end
	env.IsInGuild = function() return client.guild ~= nil end
	env.GetNumGuildMembers = function() return 0, 0 end
	env.GetGuildRosterInfo = function() end

	-- Namespaced APIs
	env.C_AddOns = { GetAddOnMetadata = function(name, field) return field == "Version" and "test" or nil end }
	env.C_ChatInfo = Stub()
	env.C_Spell = { GetSpellName = function(id) return "Spell" .. id end }
	env.GetSpellInfo = env.C_Spell.GetSpellName
	env.C_Item = { GetItemSubClassInfo = function(class, subClass) return "SubClass" .. subClass end }
	env.GetItemSubClassInfo = env.C_Item.GetItemSubClassInfo

	env.Enum = { ItemClass = { Tradegoods = 7 } }

	-- Global strings (enUS)
	env.ERR_FRIEND_OFFLINE_S = "%s has gone offline."
	env.ERR_FRIEND_ONLINE_SS = "|Hplayer:%s|h[%s]|h has come online."

	-- Game rules (WoW Forever rulesets)
	if client.gameRules then
		env.Enum.GameRule = {}
		local ruleIDs = {}
		local nextID = 1
		for ruleName in pairs(client.gameRules) do
			env.Enum.GameRule[ruleName] = nextID
			ruleIDs[nextID] = ruleName
			nextID = nextID + 1
		end

		env.C_GameRules = {
			IsGameRuleActive = function(ruleID) return client.gameRules[ruleIDs[ruleID]] == true end,
		}
	end

	-- UI & libraries
	env.CreateFrame = function() return Stub() end
	env.UIParent = Stub()
	env.ChatThrottleLib = {
		SendAddonMessage = function(self, priority, prefix, message, distribution, target)
			local token = tonumber(message:match("^LibSerialize#(%d+)$"))
			table.insert(sandbox.sentMessages, {
				prefix = prefix, distribution = distribution, target = target,
				values = token and sandbox.serialized[token],
			})
		end,
	}
	env.LibStub = CreateLibStub(sandbox)
	env.AddonFactory = CreateAddonFactory(sandbox, env)

	return env
end

-- ** Sandbox **

-- Directory of the DataStore add-on, set by the test runner
Sandbox.addonDir = nil

-- Creates a sandbox and loads the add-on files, without triggering any event yet.
--		clientName : a profile name from clients.lua
--		options.client : overrides for that profile (ex: { gameRules = {...} })
--		options.savedVariables : the SavedVariables of a previous session, as returned by :SavedVariables()
--		options.reload : true to simulate a /reload instead of a normal login (guild info is available right away)
function Sandbox.Load(clientName, options)
	options = options or {}
	local clients = Sandbox.clients

	local sandbox = setmetatable({
		client = clients.Get(clientName, options.client),
		guildInfoReady = options.reload == true,
		addonLoadedCallbacks = {},
		loginCallbacks = {},
		listeners = {},
		broadcasts = {},
		serialized = {},
		sentMessages = {},
		printed = {},
	}, { __index = Sandbox })

	local env = CreateEnvironment(sandbox)
	sandbox.env = env

	local files, savedVariables = ParseToc(Sandbox.addonDir)
	sandbox.savedVariableNames = savedVariables

	-- 1) Restore the SavedVariables of the previous session
	for name, value in pairs(options.savedVariables or {}) do
		env[name] = DeepCopy(value)
	end

	-- 2) Execute the add-on files, in .toc order. Every file of an add-on receives the same (name, table) pair.
	local addonTable = {}

	local function Execute(path)
		local chunk = assert(loadfile(Sandbox.addonDir .. "/" .. path))
		setfenv(chunk, env)
		chunk(ADDON_NAME, addonTable)
	end

	for _, path in ipairs(files) do
		if path:find("%.xml$") then
			if not SKIPPED_XML[path] then
				for _, included in ipairs(ParseXml(Sandbox.addonDir, path)) do
					Execute(included)
				end
			end
		else
			Execute(path)
		end
	end

	sandbox.DataStore = env.DataStore
	return sandbox
end

-- Triggers ADDON_LOADED for DataStore
function Sandbox:FireAddonLoaded()
	for _, entry in ipairs(self.addonLoadedCallbacks) do
		if entry.name == ADDON_NAME then entry.callback() end
	end
	return self
end

-- Triggers PLAYER_LOGIN
function Sandbox:FireLogin()
	for _, callback in ipairs(self.loginCallbacks) do callback() end
	return self
end

-- Events after which the game returns the player's guild info
local GUILD_INFO_EVENTS = { PLAYER_GUILD_UPDATE = true, PLAYER_ALIVE = true }

-- Triggers a game event, as the game would. Like in the game, an event nobody listens to does nothing.
-- ex: ds:FireEvent("PLAYER_GUILD_UPDATE")
function Sandbox:FireEvent(event, ...)
	if GUILD_INFO_EVENTS[event] then
		self.guildInfoReady = true
	end

	local callback = self.listeners[event]
	if callback then callback(event, ...) end
	return self
end

-- Loads the add-on and goes through the whole login sequence
function Sandbox.Boot(clientName, options)
	return Sandbox.Load(clientName, options):FireAddonLoaded():FireLogin()
end

-- Returns a copy of the SavedVariables, as the game would write them to disk at logout
function Sandbox:SavedVariables()
	local sv = {}
	for _, name in ipairs(self.savedVariableNames) do
		sv[name] = DeepCopy(self.env[name])
	end
	return sv
end

return Sandbox

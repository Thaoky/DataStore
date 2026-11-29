-- Character API : keys, lookups, listing and deletion, on every realm based client.

for _, clientName in ipairs(clients.RealmBased) do
	local client = clients.Get(clientName)
	local realm = client.realm
	local player = client.playerName
	local OTHER_REALM = "Other Realm"
	local OTHER_ACCOUNT = "Shared"

	-- Characters known from previous sessions. The logged-in character is new, and will get ID 5.
	-- otherSavedVariables : optional, SavedVariables of other add-ons
	local function Boot(otherSavedVariables)
		local savedVariables = fixtures.SavedVariables({
			characters = {
				"Default." .. realm .. ".Zeph",				-- 1
				"Default." .. OTHER_REALM .. ".Kael",		-- 2
				OTHER_ACCOUNT .. "." .. realm .. ".Mira",	-- 3
				"Default." .. realm .. ".Ayla",				-- 4
			},
			guids = { "Player-1-0000000A", "Player-1-0000000B", "Player-1-0000000C", "Player-1-0000000D" },
		})
		for name, value in pairs(otherSavedVariables or {}) do savedVariables[name] = value end

		return Sandbox.Boot(clientName, { savedVariables = savedVariables })
	end

	describe("Characters (" .. clientName .. ")", function()

		describe("key format", function()
			it("is Account.Realm.Name", function()
				local DS = Boot().DataStore
				expect.equal(DS.ThisCharKey, "Default." .. realm .. "." .. player)
				expect.equal(DS:GetCharacter(), DS.ThisCharKey)
			end)

			it("splits back into account, realm and name", function()
				local DS = Boot().DataStore
				local account, keyRealm, name = DS:GetCharacterInfoByID(DS.ThisCharID)
				expect.equal(account, "Default")
				expect.equal(keyRealm, realm)
				expect.equal(name, player)
			end)
		end)

		describe("GetCharacter", function()
			it("finds a known character on the current realm by name", function()
				local DS = Boot().DataStore
				expect.equal(DS:GetCharacter("Zeph"), "Default." .. realm .. ".Zeph")
			end)

			it("finds characters on another realm or account when told where to look", function()
				local DS = Boot().DataStore
				expect.equal(DS:GetCharacter("Kael", OTHER_REALM), "Default." .. OTHER_REALM .. ".Kael")
				expect.equal(DS:GetCharacter("Mira", realm, OTHER_ACCOUNT), OTHER_ACCOUNT .. "." .. realm .. ".Mira")
			end)

			it("does not find characters of another realm or account by default", function()
				local DS = Boot().DataStore
				expect.isNil(DS:GetCharacter("Kael"))
				expect.isNil(DS:GetCharacter("Mira"))
			end)

			it("returns nil for an unknown character", function()
				local DS = Boot().DataStore
				expect.isNil(DS:GetCharacter("Nobody"))
			end)
		end)

		describe("IDs", function()
			it("keeps the IDs of known characters", function()
				local DS = Boot().DataStore
				expect.equal(DS:GetCharacterID("Default." .. realm .. ".Zeph"), 1)
				expect.equal(DS:GetCharacterID("Default." .. realm .. ".Ayla"), 4)
				expect.equal(DS:GetCharacterKey(2), "Default." .. OTHER_REALM .. ".Kael")
			end)

			it("gives the next ID to a new character", function()
				local DS = Boot().DataStore
				expect.equal(DS.ThisCharID, 5)
				expect.equal(DS:GetNumCharactersInDB(), 5)
			end)

			it("finds a character's ID from its GUID", function()
				local DS = Boot().DataStore
				expect.equal(DS:GetCharacterIDByGUID("Player-1-0000000C"), 3)
				expect.equal(DS:GetCharacterIDByGUID(client.guid), 5)
			end)
		end)

		describe("listing", function()
			it("GetCharacters lists the current realm and account by default", function()
				local DS = Boot().DataStore
				expect.same(DS:GetCharacters(), {
					Zeph = "Default." .. realm .. ".Zeph",
					Ayla = "Default." .. realm .. ".Ayla",
					[player] = "Default." .. realm .. "." .. player,
				})
			end)

			it("GetCharacters lists another realm or account", function()
				local DS = Boot().DataStore
				expect.same(DS:GetCharacters(OTHER_REALM), { Kael = "Default." .. OTHER_REALM .. ".Kael" })
				expect.same(DS:GetCharacters(realm, OTHER_ACCOUNT), { Mira = OTHER_ACCOUNT .. "." .. realm .. ".Mira" })
			end)

			it("GetRealms lists the realms of an account", function()
				local DS = Boot().DataStore
				expect.keys(DS:GetRealms(), { realm, OTHER_REALM })
				expect.keys(DS:GetRealms(OTHER_ACCOUNT), { realm })
			end)

			it("GetAccounts lists all accounts", function()
				local DS = Boot().DataStore
				expect.keys(DS:GetAccounts(), { "Default", OTHER_ACCOUNT })
			end)

			it("IterateCharactersSorted : current account first, current realm first, then names in alphabetical order", function()
				local DS = Boot().DataStore
				local visited = {}

				DS:IterateCharactersSorted(nil, nil, function(account, characterRealm, name, key)
					table.insert(visited, table.concat({ account, characterRealm, name, key }, " | "))
				end)

				local currentRealmNames = { "Ayla", "Zeph", player }
				table.sort(currentRealmNames)

				local expected = {}
				for _, name in ipairs(currentRealmNames) do
					table.insert(expected, table.concat({ "Default", realm, name, "Default." .. realm .. "." .. name }, " | "))
				end
				table.insert(expected, table.concat({ "Default", OTHER_REALM, "Kael", "Default." .. OTHER_REALM .. ".Kael" }, " | "))
				table.insert(expected, table.concat({ OTHER_ACCOUNT, realm, "Mira", OTHER_ACCOUNT .. "." .. realm .. ".Mira" }, " | "))

				expect.same(visited, expected)
			end)
		end)

		describe("current player", function()
			it("IsCurrentPlayer matches name, realm and account", function()
				local DS = Boot().DataStore
				expect.isTrue(DS:IsCurrentPlayer(player, realm, "Default"))
				expect.isFalsy(DS:IsCurrentPlayer(player, OTHER_REALM, "Default"))
				expect.isFalsy(DS:IsCurrentPlayer(player, realm, OTHER_ACCOUNT))
				expect.isFalsy(DS:IsCurrentPlayer("Zeph", realm, "Default"))
			end)

			it("IsCurrentPlayerKey matches the current key only", function()
				local DS = Boot().DataStore
				expect.isTrue(DS:IsCurrentPlayerKey("Default." .. realm .. "." .. player))
				expect.isFalsy(DS:IsCurrentPlayerKey("Default." .. realm .. ".Zeph"))
			end)
		end)

		describe("DeleteCharacter", function()
			it("forgets the character, but keeps the IDs of the others", function()
				local DS = Boot().DataStore
				DS:DeleteCharacter("Zeph")

				expect.isNil(DS:GetCharacter("Zeph"))
				expect.equal(DS:GetCharacterID("Default." .. realm .. ".Ayla"), 4)
				expect.equal(DS:GetCharacterKey(5), DS.ThisCharKey)
			end)

			it("deletes on another realm", function()
				local DS = Boot().DataStore
				DS:DeleteCharacter("Kael", OTHER_REALM)
				expect.isNil(DS:GetCharacter("Kael", OTHER_REALM))
			end)

			it("also deletes the character's data in the other DataStore modules", function()
				-- A module's per character data, indexed by character ID : Zeph is 1, Ayla is 4
				local function ModuleData() return { [1] = { owner = "Zeph" }, [4] = { owner = "Ayla" } } end
				local ds = Boot({
					DataStore_Containers_Characters = ModuleData(),
					DataStore_Containers_Keystones = ModuleData(),
				})
				local DS = ds.DataStore

				-- What the DataStore_Containers module does when it loads
				DS:RegisterModule({
					addon = {},
					addonName = "DataStore_Containers",
					characterTables = { DataStore_Containers_Characters = {} },
					characterIdTables = { DataStore_Containers_Keystones = {} },
				})

				DS:DeleteCharacter("Zeph")

				-- The module's data, as it would be written to disk
				for _, tableName in ipairs({ "DataStore_Containers_Characters", "DataStore_Containers_Keystones" }) do
					expect.same(ds.env[tableName], { [4] = { owner = "Ayla" } }, tableName)
				end
			end)

			it("never deletes the current character", function()
				local DS = Boot().DataStore
				DS:DeleteCharacter(player)
				expect.equal(DS:GetCharacter(), DS.ThisCharKey)
			end)
		end)
	end)
end

-- The add-on loads on every supported client, and identifies the current character.

describe("Loading", function()

	for _, clientName in ipairs(clients.RealmBased) do
		describe(clientName, function()
			local client = clients.Get(clientName)

			it("loads every file of the .toc without errors", function()
				local ds = Sandbox.Boot(clientName)
				expect.isTrue(ds.DataStore ~= nil, "DataStore global")
				expect.isTrue(#ds.loadedFiles > 5, "number of files loaded")
			end)

			it("sets the identity of the current character", function()
				local DS = Sandbox.Boot(clientName).DataStore

				expect.equal(DS.ThisAccount, "Default")
				expect.equal(DS.ThisRealm, client.realm)
				expect.equal(DS.ThisChar, client.playerName)
				expect.equal(DS.ThisFaction, client.faction)
				expect.equal(DS.ThisCharKey, "Default." .. client.realm .. "." .. client.playerName)
			end)

			it("registers the current character with ID 1 on a fresh install", function()
				local ds = Sandbox.Boot(clientName)
				local DS = ds.DataStore

				expect.equal(DS.ThisCharID, 1)
				expect.equal(DS:GetCharacterID(DS.ThisCharKey), 1)
				expect.equal(DS:GetCharacterKey(1), DS.ThisCharKey)
				expect.equal(DS:GetNumCharactersInDB(), 1)
				expect.equal(ds.env.DataStore_CharacterGUIDs[1], client.guid)
			end)

			it("records the realm's long name at login", function()
				local ds = Sandbox.Boot(clientName)
				local shortName = client.realm:gsub(" ", "")
				expect.equal(ds.env.DataStore_RealmNames[shortName], client.realm)
			end)

			it("prints nothing during a normal login", function()
				local ds = Sandbox.Boot(clientName)
				expect.same(ds.printed, {})
			end)
		end)
	end

	describe("Forever", function()
		-- Only what holds true regardless of how realms/rulesets are handled.
		it("loads every file of the .toc without errors", function()
			local ds = Sandbox.Boot("Forever")
			expect.isTrue(ds.DataStore ~= nil, "DataStore global")
		end)

		it("uses first name and surname as the character name", function()
			local DS = Sandbox.Boot("Forever").DataStore
			expect.equal(DS.ThisChar, "Elara Dawnwhisper")
		end)

		it("registers the current character with ID 1 on a fresh install", function()
			local DS = Sandbox.Boot("Forever").DataStore
			expect.equal(DS.ThisCharID, 1)
			expect.equal(DS:GetCharacterKey(1), DS.ThisCharKey)
		end)
	end)
end)

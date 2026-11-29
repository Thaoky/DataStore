-- The add-on loads on every supported client, and identifies the current character.

describe("Loading", function()

	for _, clientName in ipairs(clients.RealmBased) do
		describe(clientName, function()
			local client = clients.Get(clientName)

			it("loads every file of the .toc without errors", function()
				local ds = Sandbox.Boot(clientName)
				expect.isTrue(ds.DataStore ~= nil, "DataStore global")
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
				local DS = Sandbox.Boot(clientName).DataStore

				expect.equal(DS.ThisCharID, 1)
				expect.equal(DS:GetCharacterID(DS.ThisCharKey), 1)
				expect.equal(DS:GetCharacterKey(1), DS.ThisCharKey)
				expect.equal(DS:GetNumCharactersInDB(), 1)
				expect.equal(DS:GetCharacterIDByGUID(client.guid), 1)
			end)

			it("knows the long name of the current realm from its normalized name", function()
				local DS = Sandbox.Boot(clientName).DataStore
				expect.equal(DS:GetLongRealmName(client.normalizedRealm), client.realm)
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

		it("registers the current character with ID 1 on a fresh install", function()
			local DS = Sandbox.Boot("Forever").DataStore
			expect.equal(DS.ThisCharID, 1)
			expect.equal(DS:GetCharacterKey(1), DS.ThisCharKey)
		end)
	end)
end)

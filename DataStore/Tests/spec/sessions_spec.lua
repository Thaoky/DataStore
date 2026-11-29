-- Data survives from one session to the next : the SavedVariables written at logout are read at the next login.

for _, clientName in ipairs(clients.RealmBased) do
	local client = clients.Get(clientName)
	local realm = client.realm

	describe("Sessions (" .. clientName .. ")", function()

		it("the same character keeps its ID across sessions", function()
			local first = Sandbox.Boot(clientName)
			local second = Sandbox.Boot(clientName, { savedVariables = first:SavedVariables() })

			expect.equal(second.DataStore.ThisCharID, first.DataStore.ThisCharID)
			expect.equal(second.DataStore:GetNumCharactersInDB(), 1)
		end)

		it("an alt logging in after the main gets the next ID, and both are known", function()
			local main = Sandbox.Boot(clientName)
			local alt = Sandbox.Boot(clientName, {
				client = { playerName = "Altiana", guid = "Player-9-00000009" },
				savedVariables = main:SavedVariables(),
			})
			local DS = alt.DataStore

			expect.equal(DS.ThisCharID, 2)
			expect.equal(DS:GetCharacter(client.playerName), "Default." .. realm .. "." .. client.playerName)
			expect.equal(DS:GetCharacter("Altiana"), "Default." .. realm .. ".Altiana")
			expect.equal(alt.env.DataStore_CharacterGUIDs[1], client.guid)
			expect.equal(alt.env.DataStore_CharacterGUIDs[2], "Player-9-00000009")
		end)

		it("the main logging back in after the alt keeps ID 1", function()
			local main = Sandbox.Boot(clientName)
			local alt = Sandbox.Boot(clientName, {
				client = { playerName = "Altiana" },
				savedVariables = main:SavedVariables(),
			})
			local again = Sandbox.Boot(clientName, { savedVariables = alt:SavedVariables() })

			expect.equal(again.DataStore.ThisCharID, 1)
			expect.equal(again.DataStore:GetNumCharactersInDB(), 2)
		end)

		it("guild names are known in the next session", function()
			local first = Sandbox.Boot(clientName, { client = { guild = { name = "Order of Dawn" } } })
			first.listeners["PLAYER_GUILD_UPDATE"]()

			local second = Sandbox.Boot(clientName, { savedVariables = first:SavedVariables() })
			expect.equal(second.DataStore:GetGuildName(second.DataStore.ThisCharKey), "Order of Dawn")
		end)

		describe("character sanitization at login", function()
			-- When the DataStore_Characters module is installed, keys without character info are considered invalid.
			local function Boot()
				local sv = fixtures.SavedVariables({
					characters = { "Default." .. realm .. ".Zeph", "Default." .. realm .. ".Broken" },
				})
				sv.DataStore_Characters_Info = { [1] = { name = "Zeph" } }		-- no info for "Broken" (2), nor for the current character
				return Sandbox.Boot(clientName, { savedVariables = sv })
			end

			it("removes keys that have no character info", function()
				local DS = Boot().DataStore
				expect.isNil(DS:GetCharacter("Broken"))
				expect.equal(DS:GetCharacter("Zeph"), "Default." .. realm .. ".Zeph")
			end)

			it("never removes the current character", function()
				local DS = Boot().DataStore
				expect.equal(DS:GetCharacter(), DS.ThisCharKey)
			end)

			it("reports what it removed", function()
				local ds = Boot()
				expect.same(ds.printed, {
					"|cff33ff99DataStore|r: Invalid character key detected : Default." .. realm .. ".Broken",
					"|cff33ff99DataStore|r: Character key Default." .. realm .. ".Broken deleted !",
				})
			end)
		end)
	end)
end

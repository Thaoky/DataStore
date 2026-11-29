-- Guild API : guild keys, registration at login, connected realms, on every realm based client.

for _, clientName in ipairs(clients.RealmBased) do
	local client = clients.Get(clientName)
	local realm = client.realm
	local GUILD = "Order of Dawn"
	local CONNECTED_REALM = "Silver Tide"				-- long name
	local CONNECTED_REALM_SHORT = "SilverTide"		-- as returned by GetGuildInfo for a guild on a connected realm

	-- Boots, then triggers the event that registers the guild (as the game does shortly after login)
	local function BootInGuild(guildRealm, savedVariables)
		local ds = Sandbox.Boot(clientName, {
			client = { guild = { name = GUILD, rankName = "Member", rankIndex = 1, realm = guildRealm } },
			savedVariables = savedVariables,
		})
		ds.listeners["PLAYER_GUILD_UPDATE"]()
		return ds
	end

	describe("Guilds (" .. clientName .. ")", function()

		describe("guild on the character's realm", function()
			it("GetThisGuildKey is Account.Realm.Guild", function()
				local DS = BootInGuild().DataStore
				expect.equal(DS:GetThisGuildKey(), "Default." .. realm .. "." .. GUILD)
			end)

			it("registers the guild, its faction, and the character's membership", function()
				local ds = BootInGuild()
				local DS = ds.DataStore
				local guildKey = "Default." .. realm .. "." .. GUILD

				expect.equal(DS:GetGuild(), guildKey)
				expect.equal(DS:GetGuild(GUILD), guildKey)
				expect.same(DS:GetGuilds(), { [GUILD] = guildKey })
				expect.equal(DS:GetGuildFaction(GUILD), client.faction)

				local guildID = ds.env.DataStore_GuildIDs.Set[guildKey]
				expect.equal(ds.env.DataStore_CharacterGuilds[DS.ThisCharID], guildID)
				expect.equal(DS:GetCharacterGuildID(DS.ThisCharKey), guildID)
			end)

			it("broadcasts the login to the guild", function()
				local ds = BootInGuild()
				local found = false
				for _, broadcast in ipairs(ds.broadcasts) do
					if broadcast.message == "DATASTORE_ANNOUNCELOGIN" and broadcast[1] == GUILD then found = true end
				end
				expect.isTrue(found, "DATASTORE_ANNOUNCELOGIN broadcast")
			end)

			it("lists guilds of another realm", function()
				local DS = BootInGuild(nil, fixtures.SavedVariables({
					guilds = { "Default.Other Realm.Wanderers" },
				})).DataStore

				expect.same(DS:GetGuilds("Other Realm"), { Wanderers = "Default.Other Realm.Wanderers" })
				expect.same(DS:GetGuilds(), { [GUILD] = "Default." .. realm .. "." .. GUILD })
			end)
		end)

		describe("guild on a connected realm", function()
			local function Boot()
				return BootInGuild(CONNECTED_REALM_SHORT, fixtures.SavedVariables({
					realmNames = { [CONNECTED_REALM_SHORT] = CONNECTED_REALM },
				}))
			end

			it("uses the connected realm's long name in the guild key", function()
				local DS = Boot().DataStore
				expect.equal(DS:GetThisGuildKey(), "Default." .. CONNECTED_REALM .. "." .. GUILD)
			end)

			it("remembers the connection in both directions", function()
				local ds = Boot()
				expect.equal(ds.env.DataStore_ConnectedRealms[CONNECTED_REALM], realm)
				expect.equal(ds.env.DataStore_ConnectedRealms[realm], CONNECTED_REALM)
			end)

			it("registers the guild under the connected realm", function()
				local ds = Boot()
				local guildKey = "Default." .. CONNECTED_REALM .. "." .. GUILD
				local guildID = ds.env.DataStore_GuildIDs.Set[guildKey]

				expect.isTrue(guildID ~= nil, "guild ID")
				expect.equal(ds.env.DataStore_CharacterGuilds[ds.DataStore.ThisCharID], guildID)
				expect.equal(ds.DataStore:GetGuildFaction(GUILD, CONNECTED_REALM), client.faction)
			end)

			-- Not tested : GetGuild(GUILD) currently returns "Account.<character's realm>.Guild" here, because GetAlts()
			-- (API/GuildComm.lua) also stores a guild key built with the character's realm.
		end)

		describe("alts announced to the guild", function()
			-- Privacy : only alts of the same account, on the same realm, AND in the same guild may be sent to guild members.
			local function Boot()
				local guildKey = "Default." .. realm .. "." .. GUILD
				return BootInGuild(nil, fixtures.SavedVariables({
					characters = {
						"Default." .. realm .. ".Zeph",			-- 1 : same realm, same guild			=> announced
						"Default.Other Realm.Kael",				-- 2 : other realm, same guild ID	=> not announced
						"Default." .. realm .. ".Ayla",			-- 3 : same realm, no guild			=> not announced
						"Default." .. realm .. ".Mira",			-- 4 : same realm, other guild		=> not announced
						"Shared." .. realm .. ".Nyx",				-- 5 : other account, same guild		=> not announced
						"Default." .. realm .. ".Bram",			-- 6 : same realm, same guild			=> announced
					},
					guilds = { guildKey, "Default." .. realm .. ".Wanderers" },
					characterGuilds = { [1] = 1, [2] = 1, [4] = 2, [5] = 1, [6] = 1 },
				}))
			end

			it("only announces alts of the same account, realm and guild", function()
				local ds = Boot()
				local guildMessages = 0

				for _, message in ipairs(ds.sentMessages) do
					if message.distribution == "GUILD" then
						guildMessages = guildMessages + 1
						local messageType, alts = message.values[1], message.values[2]

						local names = {}
						for name in alts:gmatch("[^|]+") do table.insert(names, name) end

						expect.equal(messageType, 1, "MSG_ANNOUNCELOGIN")
						expect.sameItems(names, { "Zeph", "Bram" })
					end
				end

				expect.isTrue(guildMessages > 0, "at least one guild announcement")
			end)

			it("never announces anything outside of the guild channel", function()
				local ds = Boot()
				for _, message in ipairs(ds.sentMessages) do
					expect.equal(message.distribution, "GUILD")
				end
			end)
		end)

		describe("character without a guild", function()
			it("announces nothing", function()
				local ds = Sandbox.Boot(clientName)
				expect.same(ds.sentMessages, {})
			end)

			it("GetThisGuildKey returns nil", function()
				local DS = Sandbox.Boot(clientName).DataStore
				expect.isNil(DS:GetThisGuildKey())
			end)
		end)
	end)
end

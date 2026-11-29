-- Guild API : guild keys, registration at login, connected realms, on every realm based client.

for _, clientName in ipairs(clients.RealmBased) do
	local client = clients.Get(clientName)
	local realm = client.realm
	local GUILD = "Order of Dawn"
	local CONNECTED_REALM = "Silver Tide"				-- long name
	local CONNECTED_REALM_SHORT = "SilverTide"		-- as returned by GetGuildInfo for a guild on a connected realm

	local function GuildClient(guildRealm)
		return { guild = { name = GUILD, rankName = "Member", rankIndex = 1, realm = guildRealm } }
	end

	-- Normal login of a guild member : the guild becomes known with the first guild event, shortly after login
	local function BootInGuild(guildRealm, savedVariables)
		return Sandbox.Boot(clientName, { client = GuildClient(guildRealm), savedVariables = savedVariables })
			:FireEvent("PLAYER_GUILD_UPDATE")
	end

	-- The messages sent on the GUILD channel
	local function GuildMessages(ds)
		local messages = {}
		for _, message in ipairs(ds.sentMessages) do
			if message.distribution == "GUILD" then table.insert(messages, message) end
		end
		return messages
	end

	-- True if DataStore broadcast DATASTORE_ANNOUNCELOGIN for this guild
	local function AnnouncedLogin(ds)
		for _, broadcast in ipairs(ds.broadcasts) do
			if broadcast.message == "DATASTORE_ANNOUNCELOGIN" and broadcast[1] == GUILD then return true end
		end
		return false
	end

	describe("Guilds (" .. clientName .. ")", function()

		describe("guild on the character's realm", function()
			it("GetThisGuildKey is Account.Realm.Guild", function()
				local DS = BootInGuild().DataStore
				expect.equal(DS:GetThisGuildKey(), "Default." .. realm .. "." .. GUILD)
			end)

			it("registers the guild and its faction", function()
				local DS = BootInGuild().DataStore
				local guildKey = "Default." .. realm .. "." .. GUILD

				expect.equal(DS:GetGuild(), guildKey)
				expect.equal(DS:GetGuild(GUILD), guildKey)
				expect.same(DS:GetGuilds(), { [GUILD] = guildKey })
				expect.equal(DS:GetGuildFaction(GUILD), client.faction)
			end)

			it("remembers the character's guild in the next session", function()
				local first = BootInGuild()
				local DS = Sandbox.Boot(clientName, { savedVariables = first:SavedVariables() }).DataStore
				expect.equal(DS:GetGuildName(DS.ThisCharKey), GUILD)
			end)

			it("announces the login to the guild", function()
				local ds = BootInGuild()
				expect.equal(#GuildMessages(ds), 1, "guild messages")
				expect.equal(GuildMessages(ds)[1].values[1], 1, "MSG_ANNOUNCELOGIN")
				expect.isTrue(AnnouncedLogin(ds), "DATASTORE_ANNOUNCELOGIN broadcast")
			end)

			it("announces nothing before the game sends the guild info", function()
				local ds = Sandbox.Boot(clientName, { client = GuildClient() })
				expect.same(ds.sentMessages, {})
				expect.isFalsy(AnnouncedLogin(ds), "DATASTORE_ANNOUNCELOGIN broadcast")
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

			it("saves the connection in both directions", function()
				-- No API exposes this, but it is part of what DataStore writes to disk (read by other add-ons)
				local connectedRealms = Boot():SavedVariables().DataStore_ConnectedRealms
				expect.equal(connectedRealms[CONNECTED_REALM], realm)
				expect.equal(connectedRealms[realm], CONNECTED_REALM)
			end)

			it("registers the guild and its faction under the connected realm", function()
				local DS = Boot().DataStore
				local guildKey = "Default." .. CONNECTED_REALM .. "." .. GUILD

				expect.equal(DS:GetGuild(GUILD, CONNECTED_REALM), guildKey)
				expect.same(DS:GetGuilds(CONNECTED_REALM), { [GUILD] = guildKey })
				expect.equal(DS:GetGuildFaction(GUILD, CONNECTED_REALM), client.faction)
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
						"Default." .. realm .. ".Zeph",			-- 1 : same realm, same guild		=> announced
						"Default.Other Realm.Kael",				-- 2 : other realm, same guild ID	=> not announced
						"Default." .. realm .. ".Ayla",			-- 3 : same realm, no guild			=> not announced
						"Default." .. realm .. ".Mira",			-- 4 : same realm, other guild		=> not announced
						"Shared." .. realm .. ".Nyx",			-- 5 : other account, same guild	=> not announced
						"Default." .. realm .. ".Bram",			-- 6 : same realm, same guild		=> announced
					},
					guilds = { guildKey, "Default." .. realm .. ".Wanderers" },
					characterGuilds = { [1] = 1, [2] = 1, [4] = 2, [5] = 1, [6] = 1 },
				}))
			end

			it("only announces alts of the same account, realm and guild", function()
				local messages = GuildMessages(Boot())
				expect.equal(#messages, 1, "guild messages")

				local messageType, alts = messages[1].values[1], messages[1].values[2]
				local names = {}
				for name in alts:gmatch("[^|]+") do table.insert(names, name) end

				expect.equal(messageType, 1, "MSG_ANNOUNCELOGIN")
				expect.sameItems(names, { "Zeph", "Bram" })
			end)

			it("never announces anything outside of the guild channel", function()
				local ds = Boot()
				expect.isTrue(#ds.sentMessages > 0, "at least one message sent")
				for _, message in ipairs(ds.sentMessages) do
					expect.equal(message.distribution, "GUILD")
				end
			end)
		end)

		describe("after a /reload", function()
			-- The game sends no guild event after a /reload, but the guild info is available as soon as the player logs in.
			local function Boot()
				return Sandbox.Boot(clientName, { reload = true, client = GuildClient() })
			end

			it("announces the login to the guild", function()
				local ds = Boot()
				expect.equal(#GuildMessages(ds), 1, "guild messages")
				expect.equal(GuildMessages(ds)[1].values[1], 1, "MSG_ANNOUNCELOGIN")
				expect.isTrue(AnnouncedLogin(ds), "DATASTORE_ANNOUNCELOGIN broadcast")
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

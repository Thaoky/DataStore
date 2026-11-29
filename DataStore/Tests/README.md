# DataStore tests

Automated tests for the main DataStore module, run outside of the game with a plain Lua 5.1 interpreter
(the Lua version of the WoW client). There are no other dependencies.

## Running

From the repository root:

```
lua DataStore/Tests/run.lua            all tests
lua DataStore/Tests/run.lua guilds     only spec files whose name contains "guilds"
```

The exit code is 0 when all tests pass, 1 otherwise.

On Windows, a Lua 5.1 interpreter can be installed with `winget install rjpcomputing.luaforwindows`.

## How it works

`harness/sandbox.lua` loads the **real** add-on files into an isolated environment that imitates a WoW client:

1. SavedVariables from a "previous session" are restored as globals
2. The files listed in `DataStore.toc` are executed in order (libraries and the options UI are replaced by stubs)
3. `ADDON_LOADED`, then `PLAYER_LOGIN` are triggered

The game API is simulated by small fakes. `harness/clients.lua` describes what each supported client returns
(realm name, player name, version flags, etc.), so the same tests run against **Retail, Mists, TBC and Classic Era**.

Game events that happen after login are triggered with `ds:FireEvent("PLAYER_GUILD_UPDATE")`. As in the game, the
player's guild is unknown (`GetGuildInfo("player")` returns nil) until such an event, except after a `/reload`:
`Sandbox.Boot("Retail", { reload = true })`.

A test can also simulate several sessions: `ds:SavedVariables()` returns what the game would write at logout,
and can be passed to the next `Sandbox.Boot()`.

## Writing a test

```lua
describe("Characters", function()
	it("finds a known character by name", function()
		local ds = Sandbox.Boot("Retail", {
			savedVariables = fixtures.SavedVariables({ characters = { "Default.Marécage de Zangar.Zeph" } }),
		})

		expect.equal(ds.DataStore:GetCharacter("Zeph"), "Default.Marécage de Zangar.Zeph")
	end)
end)
```

Available assertions: `expect.equal`, `expect.same` (deep comparison), `expect.isTrue`, `expect.isFalsy`,
`expect.isNil`, `expect.sameItems` (same values in any order), `expect.keys` (keys of a table).

New spec files go in `spec/`, and must be added to the list in `run.lua`.

## Layout

| Path | Content |
|---|---|
| `run.lua` | Test runner |
| `harness/testlib.lua` | `describe`, `it`, assertions |
| `harness/sandbox.lua` | Simulated client, loads the add-on |
| `harness/clients.lua` | Supported clients, and what their API returns |
| `harness/fixtures.lua` | SavedVariables builders |
| `spec/*_spec.lua` | The tests |

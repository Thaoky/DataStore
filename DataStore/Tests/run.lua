--[[	*** DataStore test runner ***

Runs DataStore's tests outside of the game. Requires a Lua 5.1 interpreter (the Lua version of the WoW client).

	lua DataStore/Tests/run.lua						(from the repository root)
	lua DataStore/Tests/run.lua guilds				(only spec files whose name contains "guilds")

Exit code is 0 when all tests pass, 1 otherwise.
--]]

assert(_VERSION == "Lua 5.1", "Please use a Lua 5.1 interpreter (the WoW client uses Lua 5.1), found: " .. _VERSION)

-- Folder of this script, regardless of the current directory
local testsDir = (arg and arg[0] or ""):match("^(.*)[/\\]") or "."
local filter = arg and arg[1]

local T = dofile(testsDir .. "/harness/testlib.lua")
local Sandbox = dofile(testsDir .. "/harness/sandbox.lua")
Sandbox.clients = dofile(testsDir .. "/harness/clients.lua")
Sandbox.addonDir = testsDir .. "/.."

-- Spec files, in execution order
local specs = {
	"utility_spec",
	"loading_spec",
	"characters_spec",
	"guilds_spec",
	"sessions_spec",
}

-- Globals available to every spec file
local specEnv = setmetatable({
	describe = T.describe,
	it = T.it,
	expect = T.expect,
	Sandbox = Sandbox,
	clients = Sandbox.clients,
	fixtures = dofile(testsDir .. "/harness/fixtures.lua"),
	Serialize = T.Serialize,
}, { __index = _G })

-- Run all the tests in the spec files
for _, name in ipairs(specs) do
	if not filter or name:find(filter, 1, true) then
		local chunk = assert(loadfile(testsDir .. "/spec/" .. name .. ".lua"))
		setfenv(chunk, specEnv)
		chunk()
	end
end

io.write("\n\n")

-- Print test results
for _, failure in ipairs(T.failures) do
	io.write("FAILED: ", failure.name, "\n", failure.err, "\n\n")
end

io.write(string.format("%d passed, %d failed\n", T.passed, T.failed))
os.exit(T.failed == 0 and 0 or 1)

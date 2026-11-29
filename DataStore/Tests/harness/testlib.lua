--[[	*** DataStore test library ***

A deliberately tiny, dependency-free test library, so the tests run with nothing but a Lua 5.1 interpreter
(the Lua version used by the WoW client).

	describe("group name", function()
		it("does something", function()
			expect.equal(actual, expected)
		end)
	end)
--]]

local T = {
	passed = 0,
	failed = 0,
	failures = {},
}

local groupStack = {}

-- ** Pretty printing (for failure messages) **

local function Serialize(value, indent, seen)
	indent = indent or ""
	seen = seen or {}

	if type(value) == "string" then
		return string.format("%q", value)
	elseif type(value) ~= "table" then
		return tostring(value)
	elseif seen[value] then
		return "<cycle>"
	end

	seen[value] = true

	-- sort keys so that output is stable
	local keys = {}
	for k in pairs(value) do table.insert(keys, k) end
	table.sort(keys, function(a, b)
		if type(a) == type(b) and (type(a) == "number" or type(a) == "string") then return a < b end
		return type(a) < type(b)
	end)

	if #keys == 0 then return "{}" end

	local inner = indent .. "  "
	local lines = {}
	for _, k in ipairs(keys) do
		local keyText = type(k) == "string" and string.format("[%q]", k) or "[" .. tostring(k) .. "]"
		table.insert(lines, inner .. keyText .. " = " .. Serialize(value[k], inner, seen))
	end

	seen[value] = nil
	return "{\n" .. table.concat(lines, ",\n") .. "\n" .. indent .. "}"
end

T.Serialize = Serialize

local function DeepEqual(a, b)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end

	for k, v in pairs(a) do
		if not DeepEqual(v, b[k]) then return false end
	end
	for k in pairs(b) do
		if a[k] == nil then return false end
	end
	return true
end

-- ** Assertions **

local function Fail(message, level)
	error(message, (level or 1) + 2)
end

local expect = {}
T.expect = expect

-- Shallow equality (==)
function expect.equal(actual, expected, label)
	if actual ~= expected then
		Fail(string.format("%sexpected %s, got %s", label and (label .. ": ") or "", Serialize(expected), Serialize(actual)))
	end
end

-- Deep equality, for tables
function expect.same(actual, expected, label)
	if not DeepEqual(actual, expected) then
		Fail(string.format("%sexpected\n%s\ngot\n%s", label and (label .. ": ") or "", Serialize(expected), Serialize(actual)))
	end
end

function expect.isTrue(value, label)
	if value ~= true then Fail(string.format("%sexpected true, got %s", label and (label .. ": ") or "", Serialize(value))) end
end

function expect.isFalsy(value, label)
	if value then Fail(string.format("%sexpected nil or false, got %s", label and (label .. ": ") or "", Serialize(value))) end
end

function expect.isNil(value, label)
	if value ~= nil then Fail(string.format("%sexpected nil, got %s", label and (label .. ": ") or "", Serialize(value))) end
end

-- The list (array part of a table) contains exactly these values, in any order
function expect.sameItems(actual, expected, label)
	local a, b = {}, {}
	for _, v in ipairs(actual) do table.insert(a, tostring(v)) end
	for _, v in ipairs(expected) do table.insert(b, tostring(v)) end
	table.sort(a)
	table.sort(b)
	expect.same(a, b, label)
end

-- The keys of a hash table are exactly these, in any order
function expect.keys(hash, expected, label)
	local keys = {}
	for k in pairs(hash) do table.insert(keys, k) end
	expect.sameItems(keys, expected, label)
end

-- ** Structure **

function T.describe(name, fn)
	table.insert(groupStack, name)
	fn()
	table.remove(groupStack)
end

function T.it(name, fn)
	local fullName = table.concat(groupStack, " > ") .. " > " .. name
	local ok, err = xpcall(fn, function(e)
		-- keep the traceback up to the test itself, the test library frames are noise
		local trace = debug.traceback(tostring(e), 2)
		return (trace:gsub("\n%s*%[C%]: in function 'xpcall'.*$", ""))
	end)

	if ok then
		T.passed = T.passed + 1
	else
		T.failed = T.failed + 1
		table.insert(T.failures, { name = fullName, err = err })
		io.write("F")
		return
	end
	io.write(".")
end

return T

-- API/Utility.lua : client independent helpers.

describe("Utility", function()
	local DS = Sandbox.Boot("Retail").DataStore

	describe("Set & List", function()
		it("CreateSetAndList initializes an empty container", function()
			expect.same(DS:CreateSetAndList({}), { Set = {}, List = {}, Count = 0 })
		end)

		it("CreateSetAndList keeps existing content", function()
			local container = fixtures.SetAndList({ "a", "b" })
			DS:CreateSetAndList(container)
			expect.same(container, fixtures.SetAndList({ "a", "b" }))
		end)

		it("StoreToSetAndList gives each new value the next index", function()
			local container = DS:CreateSetAndList({})
			expect.equal(DS:StoreToSetAndList(container, "a"), 1)
			expect.equal(DS:StoreToSetAndList(container, "b"), 2)
			expect.same(container, fixtures.SetAndList({ "a", "b" }))
		end)

		it("StoreToSetAndList returns the existing index of a known value", function()
			local container = fixtures.SetAndList({ "a", "b" })
			expect.equal(DS:StoreToSetAndList(container, "a"), 1)
			expect.equal(container.Count, 2)
		end)
	end)

	describe("hashes & arrays", function()
		it("HashToSortedArray returns the sorted keys", function()
			expect.same(DS:HashToSortedArray({ b = true, c = true, a = true }), { "a", "b", "c" })
		end)

		it("GetHashSize counts the keys", function()
			expect.equal(DS:GetHashSize({ a = 1, b = 2 }), 2)
		end)

		it("AddOrGetAutoID gives stable increasing IDs", function()
			local hash = {}
			expect.equal(DS:AddOrGetAutoID(hash, "x"), 1)
			expect.equal(DS:AddOrGetAutoID(hash, "y"), 2)
			expect.equal(DS:AddOrGetAutoID(hash, "x"), 1)
		end)

		it("ArrayInsertUnique does not insert duplicates", function()
			local array = { "a" }
			DS:ArrayInsertUnique(array, "a")
			DS:ArrayInsertUnique(array, "b")
			expect.same(array, { "a", "b" })
		end)
	end)
end)

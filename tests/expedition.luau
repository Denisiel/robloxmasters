--!strict
local R = require("../src/Shared/RunRules")
local M = require("../src/Shared/Inventory")
return function(T: any)
	T.test("Portal threshold", function()
		T.ok(not R.eligible(42) and R.eligible(48) and not R.eligible(61))
	end)
	for _, ok in { true, false } do
		T.test("Settlement once: " .. tostring(ok), function()
			local s = M.new()
			T.ok(M.depart(s))
			T.eq(R.award(s, { k = "ore", n = 8 }, {}, M.catalog), 8)
			local loot = R.finish(s, ok, 12)
			T.eq(#loot, 1)
			T.eq(loot[1].n, 8)
			T.eq(s.items[3].n, if ok then 14 else 6)
			T.eq(R.finish(s, ok, 13), nil)
		end)
	end
	T.test("Inbox expiry and order", function()
		local s = { capacity = 1, items = { { p = "inbox", expires = 10 }, { p = "inbox", expires = 11 }, {
			p = "inbox",
			expires = 12,
		} } }
		R.refresh(s, 10)
		T.eq(#s.items, 2)
		T.eq(s.items[1].p, "store")
		T.eq(s.items[2].p, "inbox")
	end)
	T.test("Busy hands only fill existing stack", function()
		local s = M.new()
		M.depart(s)
		T.eq(R.award(s, { k = "ore", n = 20 }, { L = true, R = true }, M.catalog), 14)
	end)
end

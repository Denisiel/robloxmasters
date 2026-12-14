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
		local s = {
			capacity = 1,
			items = {
				{ p = "inbox", expires = 10 },
				{ p = "inbox", expires = 11 },
				{
					p = "inbox",
					expires = 12,
				},
			},
		}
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
	T.test("100 coins, no second charge", function()
		local s = M.new()
		local it = s.items[8]
		T.eq(it.origin, 1)
		T.ok(R.identify(s, it))
		T.eq(s.coins, 0)
		T.ok(not R.identify(s, it))
		local other = M.new().items[8]
		table.insert(s.items, other)
		T.ok(not R.identify(s, other))
		T.eq(other.k, "relic")
	end)
	T.test("Bulk sale and duplicate", function()
		local s = M.new()
		T.eq(R.sale(s, { 5, 5 }), 0)
		T.eq(R.sale(s, { 1, 5 }), 0)
		T.eq(R.sale(s, { 5, 6 }), 34)
		T.eq(s.coins, 134)
		T.eq(R.sale(s, { 5, 6 }), 0)
	end)
	T.test("Trade stack, coins and origin", function()
		local a, b = M.new(), M.new()
		local first = { coins = 0, items = { [8] = 1 } }
		local second = { coins = 5, items = { [5] = 2 } }
		b.capacity = 4
		T.ok(not R.trade(a, b, first, second))
		T.eq(a.coins, 100)
		T.eq(#a.items, 8)
		b.capacity = 40
		T.ok(R.trade(a, b, first, second))
		T.eq(a.coins, 105)
		T.eq(b.coins, 95)
		T.eq(b.items[5].n, 1)
		T.eq(b.items[9].origin, 1)
		T.eq(b.items[9].k, "relic")
		T.eq(a.items[8].n, 2)
		T.ok(not R.trade(a, b, first, second))
	end)
	T.test("Inbox cannot be sold, moved, traded or identified", function()
		local a, b = M.new(), M.new()
		local it = a.items[8]
		it.p = "inbox"
		it.expires = 100
		T.eq(R.sale(a, { 8 }), 0)
		T.ok(not R.identify(a, it))
		T.ok(M.move(a, it, "L", 0, 0, true, {}) ~= nil)
		T.ok(not R.trade(a, b, { coins = 0, items = { [8] = 1 } }, { coins = 0, items = {} }))
		T.eq(a.coins, 100)
		T.eq(it.k, "relic")
	end)
	T.test("Overflow, deletion and promotion preserve order", function()
		local s = M.new()
		s.capacity = 4
		M.depart(s)
		R.finish(s, true, 5)
		local a, b = s.items[1], s.items[2]
		T.eq(a.p, "inbox")
		T.eq(b.p, "inbox")
		T.eq(a.expires, 86405)
		M.remove(s, a)
		M.remove(s, M.byId(s, 5))
		R.refresh(s, 10)
		T.eq(b.p, "store")
		T.eq(s.items[2].expires, 86405)
		T.ok(M.depart(s))
		T.eq(s.items[2].safe, 0)
	end)
	T.test("Trade rejects invalid amounts and bound items", function()
		local a, b = M.new(), M.new()
		for _, v in { 0, -1, 0.5, 10, math.huge, 0 / 0 } do
			T.ok(not R.trade(a, b, { coins = 0, items = { [5] = v } }, { coins = 0, items = {} }))
		end
		a.items[5].bound = true
		T.ok(not R.trade(a, b, { coins = 0, items = { [5] = 1 } }, { coins = 0, items = {} }))
		T.eq(a.items[5].n, 3)
		T.eq(#b.items, 8)
	end)
	T.test("Origin sets cost after trade", function()
		local a, b = M.new(), M.new()
		a.items[8].origin = 2
		T.ok(R.trade(a, b, { coins = 0, items = { [8] = 1 } }, { coins = 0, items = {} }))
		local it = b.items[9]
		T.eq(R.cost(it), 125)
		T.ok(not R.identify(b, it))
		T.eq(b.coins, 100)
		b.coins = 125
		T.ok(R.identify(b, it))
		T.eq(b.coins, 0)
		T.ok(not R.identify(b, it))
	end)
end

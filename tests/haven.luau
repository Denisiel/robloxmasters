--!strict
local M = require("../src/Shared/Inventory")
local B = require("../src/Server/Bag")
local P = require("../src/Server/Profiles")
return function(T: any)
	T.test("Pack layout preserves identity and avoids overlap", function()
		local s = M.new()
		for _, i in { 5, 6 } do
			T.eq(B.transfer(M, s, s.items[i], true, {}), nil)
		end
		T.ok(B.transfer(M, s, s.items[7], true, {}) ~= nil)
		T.eq(B.arrange(M, s), nil)
		for _, it in s.items do
			if it.p == "bag" then
				T.ok(M.fits(s, it, it.x, it.y))
			end
		end
		T.eq(M.count(s), 6)
	end)
	T.test("Chest and grip permissions", function()
		local s = M.new()
		T.ok(B.transfer(M, s, s.items[5], false, {}) ~= nil)
		T.ok(B.move(M, s, s.items[5], "1", 0, 0, false, {}) ~= nil)
		M.quick(s, 1, {})
		M.move(s, s.items[1], "2", 0, 0, false, {})
		T.ok(B.move(M, s, s.items[4], "2", 0, 0, false, { L = true }) ~= nil)
		T.eq(M.at(s, "L").k, "compass")
	end)
	T.test("Occupied slots + 100 quick exchanges", function()
		local s = M.new()
		T.eq(B.move(M, s, s.items[1], "1", 0, 0, false, {}), nil)
		T.eq(M.at(s, "1").k, "lamp")
		M.quick(s, 1, {})
		M.move(s, s.items[2], "1", 0, 0, false, {})
		for i = 1, 100 do
			T.eq(M.quick(s, 1, {}), nil)
		end
		T.eq(M.at(s, "L").k, "lamp")
		T.eq(#s.items, 8)
	end)
	T.test("Stored inventory copy", function()
		local db = P.new(nil, "studio", M.new)
		local s = db.open(1)
		M.quick(s, 1, {})
		s.coins = 12
		db.write(1, s, true)
		s.coins = 0
		s.items[4].p = "store"
		local t = db.open(1)
		T.eq(t.coins, 12)
		T.eq(M.at(t, "L").k, "compass")
	end)
	T.test("Session lock and stale saves", function()
		local mock: any = {}
		function mock:UpdateAsync(k, f)
			local value = f(self[k])
			if value then
				self[k] = value
			end
			return value
		end
		local a = P.new(mock, "one", M.new)
		local b = P.new(mock, "two", M.new)
		local s = a.open(1)
		T.eq(b.open(1), nil)
		s.rev = 3
		s.coins = 57
		T.ok(a.write(1, s, false))
		T.ok(not a.write(1, M.new(), false))
		T.ok(a.write(1, s, true))
		T.eq(b.open(1).coins, 57)
		T.ok(not a.write(1, s, true))
	end)
	T.test("Stow equipped item without losing quick binding", function()
		local s = M.new()
		M.quick(s, 1, {})
		local it = M.at(s, "L")
		T.ok(B.stow(M, s, it, { L = true }) ~= nil)
		T.eq(B.stow(M, s, it, {}), nil)
		T.eq(M.at(s, "1"), it)
		M.move(s, s.items[1], "R", 0, 0, false, {})
		T.eq(B.stow(M, s, s.items[1], {}), nil)
		T.eq(s.items[1].p, "bag")
	end)
end

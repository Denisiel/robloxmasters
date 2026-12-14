--!strict
local M = require("../src/Shared/Inventory")
return function(T: any)
	T.test("IN-02/04: отказ сохраняет предмет в руке", function()
		local s = M.new()
		local lamp = s.items[1]
		T.eq(M.move(s, lamp, "L", 0, 0, false, {}), nil)
		for _, pt in { { 150, 0 }, { 42, -58 }, { -20, 0 }, { 0 / 0, 0 }, { math.huge, 0 } } do
			T.ok(M.move(s, lamp, "bag", pt[1], pt[2], false, {}) ~= nil)
			T.eq(M.at(s, "L"), lamp)
		end
		T.eq(M.move(s, lamp, "bag", -72, -38, false, {}), nil)
		T.eq(M.at(s, "L"), nil)
	end)
	T.test("IN-06: хват и занятая рука имеют приоритет", function()
		local s = M.new()
		local c = M.at(s, "1")
		T.ok(M.quick(s, 1, { L = true }) ~= nil)
		T.eq(M.at(s, "1"), c)
		T.eq(M.quick(s, 1, {}), nil)
		T.eq(M.at(s, "L"), c)
		T.ok(M.move(s, s.items[1], "L", 0, 0, false, {}) ~= nil)
		T.eq(M.quick(s, 1, {}), nil)
		T.eq(M.at(s, "1"), c)
		T.eq(#s.items, 8)
	end)
	T.test("IN-06: сто обменов сохраняют обе стопки и вторую руку", function()
		local s = M.new()
		local ore = s.items[3]
		local lamp = s.items[1]
		T.eq(M.move(s, lamp, "R", 0, 0, false, {}), nil)
		T.eq(M.move(s, ore, "L", 0, 0, false, {}), nil)
		local second = { id = 9, p = "3", k = "ore", n = 8, safe = 2 }
		table.insert(s.items, second)
		ore.safe = 5
		for i = 1, 100 do
			T.eq(M.quick(s, 3, {}), nil)
			T.eq(M.at(s, "L"), if i % 2 == 1 then second else ore)
			T.eq(M.at(s, "3"), if i % 2 == 1 then ore else second)
			T.eq(M.at(s, "R"), lamp)
			T.eq(#s.items, 9)
		end
		T.eq(ore.n, 6)
		T.eq(ore.safe, 5)
		T.eq(second.n, 8)
		T.eq(second.safe, 2)
	end)
	T.test("IN-06: активный фонарь убирается, хват блокирует обмен", function()
		local s = M.new()
		local lamp = s.items[1]
		local compass = M.at(s, "1")
		T.eq(M.move(s, lamp, "L", 0, 0, false, {}), nil)
		lamp.on = true
		T.ok(M.quick(s, 1, { L = true }) ~= nil)
		T.eq(lamp.on, true)
		T.eq(M.quick(s, 1, {}), nil)
		T.eq(M.at(s, "L"), compass)
		T.eq(M.at(s, "1"), lamp)
		T.eq(lamp.on, nil)
		T.eq(M.quick(s, 1, {}), nil)
		T.eq(M.at(s, "L"), lamp)
		T.eq(M.at(s, "1"), compass)
	end)
	T.test("IN-15: расстояние, лимит и возврат", function()
		local s = M.new()
		T.ok(M.move(s, s.items[5], "2", 0, 0, false, {}) ~= nil)
		for i = 5, 6 do
			T.eq(M.move(s, s.items[i], tostring(i - 3), 0, 0, true, {}), nil)
		end
		T.eq(M.count(s), 6)
		T.ok(M.move(s, s.items[7], "4", 0, 0, true, {}) ~= nil)
		T.eq(M.move(s, s.items[5], "store", 0, 0, true, {}), nil)
		T.eq(M.move(s, s.items[7], "4", 0, 0, true, {}), nil)
		T.ok(M.depart(s))
		T.ok(not M.depart(s))
		T.ok(M.move(s, s.items[5], "R", 0, 0, true, {}) ~= nil)
	end)
	T.test(
		"IN-07/08: расход сначала из найденных, защита не копируется",
		function()
			local s = M.new()
			M.depart(s)
			local ore = s.items[3]
			local found = { id = 9, p = "R", n = 8, k = "ore", safe = 0 }
			table.insert(s.items, found)
			T.eq(M.move(s, found, "bag", ore.x, ore.y, false, {}), nil)
			T.eq(ore.n, 14)
			T.eq(M.at(s, "R"), nil)
			for _ = 1, 3 do
				M.consume(s, ore)
			end
			T.eq(ore.n, 11)
			T.eq(ore.safe, 6)
			M.returnHome(s)
			T.eq(ore.n, 6)
			T.eq(ore.p, "store")
			T.eq(M.count(s), 0)
			T.ok(M.depart(s))
		end
	)
	T.test("IN-08: неполное слияние не теряет остаток", function()
		local s = M.new()
		local ore = s.items[3]
		local found = { id = 9, p = "L", n = 18, k = "ore", safe = 0 }
		table.insert(s.items, found)
		T.eq(M.move(s, found, "bag", ore.x, ore.y, false, {}), nil)
		T.eq(ore.n, 20)
		T.eq(found.n, 4)
		T.eq(M.at(s, "L"), found)
	end)
end

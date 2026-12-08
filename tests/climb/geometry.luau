--!strict

local Config = require("../../src/Shared/Config")
local GripMath = require("../../src/Shared/Climb/GripMath")

local function v(x: number, y: number, z: number): vector
	return vector.create(x, y, z)
end

return function(T: any)
	T.test("ближайшая точка на отрезке", function()
		local t, point = GripMath.closestOnSegment(v(5, 1, 0), v(0, 0, 0), v(10, 0, 0))
		T.near(t, 0.5, 1e-6)
		T.near(point.x, 5, 1e-6)
	end)

	T.test("концы отрезка", function()
		T.eq((GripMath.closestOnSegment(v(-5, 0, 0), v(0, 0, 0), v(10, 0, 0))), 0)
		T.eq((GripMath.closestOnSegment(v(15, 0, 0), v(0, 0, 0), v(10, 0, 0))), 1)
	end)

	T.test("точечная деталь: нулевой отрезок", function()
		local t, point = GripMath.closestOnSegment(v(1, 1, 1), v(2, 2, 2), v(2, 2, 2))
		T.eq(t, 0)
		T.eq(point.x, 2)
	end)

	T.test("луч через середину отрезка", function()
		local t, distance = GripMath.closestToRay(v(5, 0, -10), v(0, 0, 1), 48, v(0, 0, 0), v(10, 0, 0))
		T.near(t, 0.5, 1e-6)
		T.near(distance, 0, 1e-6)
	end)

	T.test("луч мимо отрезка: расстояние до него", function()
		local _, distance = GripMath.closestToRay(v(5, 1.5, -10), v(0, 0, 1), 48, v(0, 0, 0), v(10, 0, 0))
		T.near(distance, 1.5, 1e-6)
	end)

	T.test("луч параллельно отрезку", function()
		local t, distance = GripMath.closestToRay(v(0, 1, 0), v(1, 0, 0), 48, v(0, 0, 0), v(10, 0, 0))
		T.ok(t >= 0 and t <= 1)
		T.near(distance, 1, 1e-6)
	end)

	T.test("отрезок за началом луча", function()
		local _, distance = GripMath.closestToRay(v(0, 0, 0), v(0, 0, 1), 48, v(-5, 0, -3), v(5, 0, -3))
		T.near(distance, 3, 1e-5)
	end)

	T.test("отрезок дальше конца луча", function()
		local _, distance = GripMath.closestToRay(v(0, 0, 0), v(0, 0, 1), 10, v(-5, 0, 13), v(5, 0, 13))
		T.near(distance, 3, 1e-5)
	end)

	local origin, direction, shoulder = v(0, 0, -5), v(0, 0, 1), v(0, 0, -4)

	T.test("выбор: ближайшая к лучу цель в досягаемости", function()
		local far = { id = "far", a = v(-1, 1.5, 0), b = v(1, 1.5, 0) }
		local near = { id = "near", a = v(-1, 0.5, 0), b = v(1, 0.5, 0) }
		local target = GripMath.selectTarget({ far, near }, origin, direction, shoulder, Config)
		T.ok(target)
		T.eq((target :: any).id, "near")
	end)

	T.test("выбор: при равенстве ближе к плечу", function()
		local far = { id = "far", a = v(-1, 0, 2), b = v(1, 0, 2) }
		local near = { id = "near", a = v(-1, 0, 0), b = v(1, 0, 0) }
		local target = GripMath.selectTarget({ far, near }, origin, direction, shoulder, Config)
		T.eq((target :: any).id, "near")
	end)

	T.test(
		"выбор: вне досягаемости и вне радиуса прицела отклоняются",
		function()
			local tooFar = { id = "tooFar", a = shoulder + v(-1, 0, Config.Climb.reach + 1), b = shoulder + v(1, 0, Config.Climb.reach + 1) }
			local offAim = { id = "offAim", a = v(-1, 3, 0), b = v(1, 3, 0) }
			T.eq(GripMath.selectTarget({ tooFar, offAim }, origin, direction, shoulder, Config), nil)
		end
	)

	T.test("выбор: препятствие отклоняет цель", function()
		local blocked = { id = "blocked", a = v(-1, 0, 0), b = v(1, 0, 0) }
		local target = GripMath.selectTarget({ blocked }, origin, direction, shoulder, Config, function()
			return false
		end)
		T.eq(target, nil)
	end)

	T.test("выбор: вторая рука не берёт ту же точку", function()
		local grip = { id = "grip", a = v(0, 0, 0), b = v(0, 0, 0) }
		T.eq(GripMath.selectTarget({ grip }, origin, direction, shoulder, Config, nil, v(0, 0, 0.5)), nil)
		T.ok(GripMath.selectTarget({ grip }, origin, direction, shoulder, Config, nil, v(0, 0, 3)))
	end)

	T.test("разметка: верная и неверная", function()
		local good = { surfaceType = "Dry", anchored = true, longestAxis = 10, shape = nil }
		T.eq(GripMath.validateGrip(good, Config), nil)
		T.ok(GripMath.validateGrip({ surfaceType = nil, anchored = true, longestAxis = 10, shape = nil }, Config))
		T.ok(GripMath.validateGrip({ surfaceType = "Lava", anchored = true, longestAxis = 10, shape = nil }, Config))
		T.ok(GripMath.validateGrip({ surfaceType = "Dry", anchored = false, longestAxis = 10, shape = nil }, Config))
		T.ok(GripMath.validateGrip({ surfaceType = "Dry", anchored = true, longestAxis = 65, shape = nil }, Config))
		T.ok(GripMath.validateGrip({ surfaceType = "Dry", anchored = true, longestAxis = 1, shape = "Blob" }, Config))
		T.eq(
			GripMath.validateGrip({ surfaceType = "Dry", anchored = true, longestAxis = 1, shape = "Point" }, Config),
			nil
		)
	end)

	T.test("сетка: ячейки области", function()
		local keys = GripMath.cellsInBox(v(0, 0, 0), v(17, 1, 1), 16)
		table.sort(keys)
		T.eq(#keys, 2)
		T.eq(keys[1], "0,0,0")
		T.eq(keys[2], "1,0,0")
		T.eq(GripMath.cellsInBox(v(-1, -1, -1), v(-1, -1, -1), 16)[1], "-1,-1,-1")
	end)
end

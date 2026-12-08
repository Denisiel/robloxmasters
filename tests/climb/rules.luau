--!strict

local ClimbRules = require("../../src/Shared/Climb/ClimbRules")
local Config = require("../../src/Shared/Config")

return function(T: any)
	T.test("окно после срыва 0,7 с", function()
		T.eq(ClimbRules.grabWindowOpen("tear", 10, 10.7, Config), true)
		T.eq(ClimbRules.grabWindowOpen("tear", 10, 10.71, Config), false)
	end)

	T.test("окно после отпускания и рывка 1,5 с", function()
		T.eq(ClimbRules.grabWindowOpen("release", 10, 11.5, Config), true)
		T.eq(ClimbRules.grabWindowOpen("release", 10, 11.51, Config), false)
		T.eq(ClimbRules.grabWindowOpen("dash", 10, 11.5, Config), true)
		T.eq(ClimbRules.grabWindowOpen("dash", 10, 11.51, Config), false)
	end)

	T.test("смещение за шаг", function()
		local dt = 0.1
		local limit = Config.Climb.speedLimitAny * dt + Config.Climb.reachTolerance
		T.eq(ClimbRules.displacementOk(limit, dt, Config), true)
		T.eq(ClimbRules.displacementOk(limit + 0.01, dt, Config), false)
	end)

	T.test("предел досягаемости с поправкой на задержку", function()
		T.eq(ClimbRules.reachLimit(0, 0.2, Config), 17)
		T.near(ClimbRules.reachLimit(10, 0.2, Config), 19, 1e-9)
		T.eq(ClimbRules.reachLimit(1000, 1, Config), 23, "поправка ограничена")
	end)

	T.test("проверка аргументов намерения", function()
		T.eq(ClimbRules.validHandId("L"), true)
		T.eq(ClimbRules.validHandId("R"), true)
		T.eq(ClimbRules.validHandId("X"), false)
		T.eq(ClimbRules.validHandId(nil), false)
		T.eq(ClimbRules.validT(0.5), true)
		T.eq(ClimbRules.validT(5), false)
		T.eq(ClimbRules.validT(0 / 0), false)
		T.eq(ClimbRules.validT(math.huge), false)
		T.eq(ClimbRules.validT("0.5"), false)
	end)
end

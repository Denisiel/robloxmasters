--!strict

local Config = require("../../src/Shared/Config")
local GripRules = require("../../src/Shared/Climb/GripRules")

return function(T: any)
	local cooldown = 0.3
	T.test("повторный хват без задержки", function()
		T.eq(Config.SpriteHands.GRIP_COOLDOWN, 0)
		T.eq(GripRules.CanGrab(10, 10, Config.SpriteHands.GRIP_COOLDOWN), true)
	end)

	T.test("CanGrab: первый хват без перезарядки", function()
		T.eq(GripRules.CanGrab(0, nil, cooldown), true)
	end)

	T.test("CanGrab: до, на границе и после перезарядки", function()
		T.eq(GripRules.CanGrab(10 + cooldown / 2, 10, cooldown), false, "до")
		T.eq(GripRules.CanGrab(10 + cooldown, 10, cooldown), true, "на границе")
		T.eq(GripRules.CanGrab(10 + cooldown + 1, 10, cooldown), true, "после")
	end)

	T.test("CooldownRemaining: убывает до нуля и не уходит ниже", function()
		T.eq(GripRules.CooldownRemaining(0, nil, cooldown), 0)
		T.near(GripRules.CooldownRemaining(10 + cooldown / 2, 10, cooldown), cooldown / 2, 1e-6)
		T.eq(GripRules.CooldownRemaining(10 + cooldown + 1, 10, cooldown), 0)
	end)

	T.test("CanRepositionHand: одна рука в воздухе нельзя", function()
		T.eq(GripRules.CanRepositionHand({ "Gripping", "Free" }, false), false)
		T.eq(GripRules.CanRepositionHand({ "Free", "Gripping" }, false), false)
	end)

	T.test("CanRepositionHand: две руки можно", function()
		T.eq(GripRules.CanRepositionHand({ "Gripping", "Gripping" }, false), true)
	end)

	T.test("CanRepositionHand: стоя на поверхности можно", function()
		T.eq(GripRules.CanRepositionHand({ "Gripping", "Free" }, true), true)
		T.eq(GripRules.CanRepositionHand({ "Free", "Free" }, true), true)
	end)

	T.test("CanRepositionHand: в воздухе без рук нельзя", function()
		T.eq(GripRules.CanRepositionHand({ "Free", "Free" }, false), false)
	end)
end

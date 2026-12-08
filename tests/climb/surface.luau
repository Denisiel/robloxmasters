--!strict

local Config = require("../../src/Shared/Config")
local HandMachine = require("../../src/Shared/Climb/HandMachine")
local SurfaceModel = require("../../src/Shared/Climb/SurfaceModel")

local DT = 0.01

local function holding(surface: any): any
	local hand = HandMachine.newHand(Config)
	hand.state = "Holding"
	hand.surface = surface
	return hand
end

local function secondsToTear(surface: any, heldCount: number, glove: any): number
	local hand = holding(surface)
	local ctx = { heldCount = heldCount, standing = false, glove = glove }
	local elapsed = 0
	while elapsed < 120 do
		elapsed += DT
		if SurfaceModel.stepHand(hand, ctx, DT, Config) then
			return elapsed
		end
	end
	return math.huge
end

return function(T: any)
	T.test("время до срыва на одной руке", function()
		T.near(secondsToTear("Rust", 1, "Base"), 10, 0.05, "Rust")
		T.near(secondsToTear("Wet", 1, "Base"), 4, 0.05, "Wet")
		T.near(secondsToTear("Ice", 1, "Base"), 1, 0.05, "Ice")
		T.near(secondsToTear("Ice", 1, "Claw"), 6.67, 0.05, "Ice Claw")
	end)

	T.test("вторая рука замедляет вдвое", function()
		T.near(secondsToTear("Rust", 2, "Base"), 20, 0.05)
	end)

	T.test("Rubber хуже держит лёд", function()
		T.ok(secondsToTear("Ice", 1, "Rubber") < secondsToTear("Ice", 1, "Base"))
	end)

	T.test("сухой металл и изоляция не скользят", function()
		T.eq(secondsToTear("Dry", 1, "Base"), math.huge)
		T.eq(secondsToTear("Insulation", 1, "Base"), math.huge)
		T.eq(secondsToTear("Fragile", 1, "Base"), math.huge)
	end)

	T.test("опора отключает скольжение", function()
		local hand = holding("Ice")
		for _ = 1, 500 do
			T.eq(SurfaceModel.stepHand(hand, { heldCount = 1, standing = true, glove = "Base" }, DT, Config), nil)
		end
		T.eq(hand.slip, 0)
		T.eq(hand.state, "Holding")
	end)

	T.test(
		"без нагрузки Slipping возвращается в Holding, накопление сохраняется",
		function()
			local hand = holding("Ice")
			SurfaceModel.stepHand(hand, { heldCount = 1, standing = false, glove = "Base" }, 0.1, Config)
			T.eq(hand.state, "Slipping")
			local slip = hand.slip
			T.ok(slip > 0)
			SurfaceModel.stepHand(hand, { heldCount = 1, standing = true, glove = "Base" }, 0.1, Config)
			T.eq(hand.state, "Holding")
			T.eq(hand.slip, slip)
		end
	)

	T.test("новый хват сбрасывает накопление", function()
		local hand = holding("Ice")
		hand.slip = 2
		hand.state = "Reaching"
		hand.reachStartedAt = 0
		HandMachine.reachFinished(hand, 0, 1, Config)
		T.eq(hand.slip, 0)
	end)

	T.test("свободная рука не скользит", function()
		local hand = HandMachine.newHand(Config)
		T.eq(SurfaceModel.stepHand(hand, { heldCount = 0, standing = false, glove = "Base" }, 1, Config), nil)
		T.eq(hand.slip, 0)
	end)

	T.test("сдвиг вдоль отрезка", function()
		local t, atEnd = SurfaceModel.slide(0.5, 1, 1, 1, 10)
		T.near(t, 0.6, 1e-9)
		T.eq(atEnd, false)
		t, atEnd = SurfaceModel.slide(0.95, 1, 1, 1, 10)
		T.eq(t, 1)
		T.eq(atEnd, true)
	end)

	T.test(
		"горизонтальный отрезок: рука на месте, срыва по концу нет",
		function()
			local t, atEnd = SurfaceModel.slide(1, 4, 1, 0, 10)
			T.eq(t, 1)
			T.eq(atEnd, false)
		end
	)

	T.test("время слома в пределах 1-2 с", function()
		T.eq(SurfaceModel.fragileDelay(0, Config), 1)
		T.eq(SurfaceModel.fragileDelay(1, Config), 2)
		T.eq(SurfaceModel.fragileDelay(0.5, Config), 1.5)
	end)
end

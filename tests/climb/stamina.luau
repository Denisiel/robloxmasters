--!strict

local Config = require("../../src/Shared/Config")
local HandMachine = require("../../src/Shared/Climb/HandMachine")
local StaminaModel = require("../../src/Shared/Climb/StaminaModel")

local function hands(left: any, right: any, surface: any): any
	local result = HandMachine.newHands(Config)
	result.L.state = left
	result.R.state = right
	if left == "Holding" then
		result.L.surface = surface
	end
	if right == "Holding" then
		result.R.surface = surface
	end
	return result
end

local AIR = { standing = false, onRest = false, glove = "Base" }

return function(T: any)
	T.test("одна рука -4/с, свободная +6/с", function()
		local h = hands("Holding", "Free", "Dry")
		h.R.stamina = 50
		StaminaModel.step(h, AIR, 1, Config)
		T.near(h.L.stamina, 96, 1e-9, "L")
		T.near(h.R.stamina, 56, 1e-9, "R")
	end)

	T.test("две руки -1,5/с на каждую", function()
		local h = hands("Holding", "Holding", "Dry")
		StaminaModel.step(h, AIR, 1, Config)
		T.near(h.L.stamina, 98.5, 1e-9)
		T.near(h.R.stamina, 98.5, 1e-9)
	end)

	T.test("площадка +20/с", function()
		local h = hands("Free", "Free", "Dry")
		h.L.stamina = 10
		StaminaModel.step(h, { standing = true, onRest = true, glove = "Base" }, 1, Config)
		T.near(h.L.stamina, 30, 1e-9)
	end)

	T.test("игрок стоит: расхода на руку нет", function()
		local h = hands("Holding", "Free", "Dry")
		StaminaModel.step(h, { standing = true, onRest = false, glove = "Base" }, 10, Config)
		T.eq(h.L.stamina, 100)
	end)

	T.test("ограничение 0-100", function()
		local h = hands("Holding", "Free", "Dry")
		h.L.stamina = 1
		h.R.stamina = 99
		StaminaModel.step(h, AIR, 10, Config)
		T.eq(h.L.stamina, 0)
		T.eq(h.R.stamina, 100)
	end)

	T.test("ноль стамины сообщается один раз", function()
		local h = hands("Holding", "Free", "Dry")
		h.L.stamina = 1
		local emptied = StaminaModel.step(h, AIR, 1, Config)
		T.eq(#emptied, 1)
		T.eq(emptied[1], "L")
		T.eq(#StaminaModel.step(h, AIR, 1, Config), 0)
	end)

	T.test("перчатки умножают расход и цены", function()
		local h = hands("Holding", "Free", "Dry")
		StaminaModel.step(h, { standing = false, onRest = false, glove = "Claw" }, 1, Config)
		T.near(h.L.stamina, 100 - 4 * 1.2, 1e-9)
		T.near(StaminaModel.grabCost("Claw", false, Config), 9.6, 1e-9)
		T.near(StaminaModel.grabCost("Claw", true, Config), 27.6, 1e-9)
		T.near(StaminaModel.dashCost("Soft", Config), 13.5, 1e-9)
	end)

	T.test("цена хвата 8, при скорости выше предела добавка 15", function()
		T.eq(StaminaModel.grabCost("Base", false, Config), 8)
		T.eq(StaminaModel.grabCost("Base", true, Config), 23)
	end)

	T.test("изоляция: расход вдвое меньше, свободная рука +9/с", function()
		local h = hands("Holding", "Free", "Insulation")
		h.R.stamina = 50
		StaminaModel.step(h, AIR, 5, Config)
		T.near(h.L.stamina, 90, 1e-9, "L")
		T.near(h.R.stamina, 95, 1e-9, "R")
	end)

	T.test("рывок: нужна держащая рука и цена на обеих", function()
		local h = hands("Holding", "Free", "Dry")
		T.eq(StaminaModel.canDash(h, "Base", Config), true)
		h.R.stamina = 14
		T.eq(StaminaModel.canDash(h, "Base", Config), false)
		T.eq(StaminaModel.canDash(hands("Free", "Free", "Dry"), "Base", Config), false)
	end)
end

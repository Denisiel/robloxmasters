--!strict

local Config = require("../../src/Shared/Config")
local FallModel = require("../../src/Shared/Climb/FallModel")
local HandMachine = require("../../src/Shared/Climb/HandMachine")

local function newHand(): any
	return HandMachine.newHand(Config)
end

local function holdingHand(): any
	local hand = newHand()
	HandMachine.press(hand, true, "Dry", 0)
	HandMachine.reachFinished(hand, 8, 1, Config)
	return hand
end

return function(T: any)
	T.test("Free -> Reaching при цели", function()
		local hand = newHand()
		T.eq(HandMachine.press(hand, true, "Dry", 5), true)
		T.eq(hand.state, "Reaching")
		T.eq(hand.reachStartedAt, 5)
	end)

	T.test("Free без цели: поиск, затем схватил первую цель", function()
		local hand = newHand()
		T.eq(HandMachine.press(hand, false, nil, 0), false)
		T.eq(hand.state, "Free")
		T.eq(hand.searching, true)
		T.eq(HandMachine.searchFound(hand, "Rust", 1), true)
		T.eq(hand.state, "Reaching")
		T.eq(hand.surface, "Rust")
	end)

	T.test("Reaching -> Holding только после reachTime, цена списана", function()
		local hand = newHand()
		HandMachine.press(hand, true, "Dry", 0)
		T.eq(HandMachine.reachFinished(hand, 8, 0.1, Config), false)
		T.eq(hand.state, "Reaching")
		T.eq(HandMachine.reachFinished(hand, 8, 0.15, Config), true)
		T.eq(hand.state, "Holding")
		T.eq(hand.stamina, 92)
	end)

	T.test("Reaching, Holding, Slipping -> Free при отпускании", function()
		local reaching = newHand()
		HandMachine.press(reaching, true, "Dry", 0)
		T.eq(HandMachine.release(reaching), true)
		T.eq(reaching.state, "Free")

		local holding = holdingHand()
		T.eq(HandMachine.release(holding), true)
		T.eq(holding.state, "Free")

		local slipping = holdingHand()
		slipping.state = "Slipping"
		T.eq(HandMachine.release(slipping), true)
		T.eq(slipping.state, "Free")
	end)

	T.test("отпускание в Free и поиске не шлёт намерение", function()
		local hand = newHand()
		HandMachine.press(hand, false, nil, 0)
		T.eq(HandMachine.release(hand), false)
		T.eq(hand.searching, false)
	end)

	T.test("срыв из Holding и Slipping", function()
		local hand = holdingHand()
		T.eq(HandMachine.tear(hand, 3), true)
		T.eq(hand.state, "Torn")
		T.eq(hand.tornAt, 3)

		local slipping = holdingHand()
		slipping.state = "Slipping"
		T.eq(HandMachine.tear(slipping, 3), true)
	end)

	T.test("срыв запрещён из Free, Reaching и Torn", function()
		local hand = newHand()
		T.eq(HandMachine.tear(hand, 1), false)
		hand.state = "Reaching"
		T.eq(HandMachine.tear(hand, 1), false)
		hand.state = "Torn"
		T.eq(HandMachine.tear(hand, 1), false)
	end)

	T.test("отказ сервера возвращает в Free", function()
		local hand = newHand()
		HandMachine.press(hand, true, "Dry", 0)
		T.eq(HandMachine.reject(hand), true)
		T.eq(hand.state, "Free")
		T.eq(hand.surface, nil)
	end)

	T.test("Torn -> Free только после tornLockout и отпускания", function()
		local hand = holdingHand()
		hand.pressed = true
		HandMachine.tear(hand, 10)
		HandMachine.update(hand, 11, Config)
		T.eq(hand.state, "Torn", "кнопка нажата")
		HandMachine.release(hand)
		HandMachine.update(hand, 10.1, Config)
		T.eq(hand.state, "Torn", "рано")
		HandMachine.update(hand, 10.25, Config)
		T.eq(hand.state, "Free")
	end)

	T.test(
		"нажатие в Torn не начинает хват, поиск после срыва отключён",
		function()
			local hand = holdingHand()
			HandMachine.tear(hand, 0)
			T.eq(HandMachine.press(hand, true, "Dry", 0.1), false)
			T.eq(hand.state, "Torn")
			T.eq(HandMachine.searchFound(hand, "Dry", 0.2), false)
		end
	)

	T.test("повторное нажатие на держащую руку ничего не меняет", function()
		local hand = holdingHand()
		T.eq(HandMachine.press(hand, true, "Rust", 2), false)
		T.eq(hand.state, "Holding")
		T.eq(hand.surface, "Dry")
	end)

	T.test("состояния тела", function()
		local hands = HandMachine.newHands(Config)
		T.eq(HandMachine.bodyState(hands, false, false), "Falling")
		T.eq(HandMachine.bodyState(hands, true, false), "Grounded")
		T.eq(HandMachine.bodyState(hands, false, true), "Dead")
		hands.L.state = "Holding"
		T.eq(HandMachine.bodyState(hands, false, false), "Hanging")
		T.eq(HandMachine.bodyState(hands, true, false), "Grounded", "стоит и держится")
		T.eq(HandMachine.heldCount(hands), 1)
	end)

	T.test("падение: 0 при 30, половина при 90, полный при 150", function()
		T.eq(FallModel.damage(25, Config), 0)
		T.eq(FallModel.damage(30, Config), 0)
		T.near(FallModel.damage(90, Config), 0.5, 1e-9)
		T.eq(FallModel.damage(150, Config), 1)
		T.eq(FallModel.damage(400, Config), 1)
	end)
end

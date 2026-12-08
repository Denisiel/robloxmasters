--!strict
-- Бюджет стамины, docs/climbing.md, раздел 5: модель поочерёдного хвата на настоящем StaminaModel.

local Config = require("../../src/Shared/Config")
local HandMachine = require("../../src/Shared/Climb/HandMachine")
local StaminaModel = require("../../src/Shared/Climb/StaminaModel")

local CTX = { standing = false, onRest = false, glove = "Base" }
local DT = 0.002

-- Высота, на которой кончается полная стамина при шаге step и скорости speed.
local function climbUntilEmpty(step: number, speed: number): number
	local hands: any = HandMachine.newHands(Config)
	hands.L.state, hands.L.surface = "Holding", "Dry"
	hands.R.state, hands.R.surface = "Holding", "Dry"

	local period = step / speed
	local reachTime = Config.Climb.reachTime
	local cost = Config.Climb.grabCost
	local moving = "L"
	local phase = 0
	local charged = false
	local height = 0

	while height < 5000 do
		local hand, other = hands[moving], hands[if moving == "L" then "R" else "L"]
		local reaching = phase < reachTime
		if reaching then
			hand.state = "Reaching"
			hand.surface = nil
		else
			if not charged then
				hand.state = "Holding"
				hand.surface = "Dry"
				hand.stamina = math.max(hand.stamina - cost, 0)
				charged = true
			end
		end
		StaminaModel.step(hands, CTX, DT, Config)
		height += speed * DT
		phase += DT
		if hand.stamina <= 0 or other.stamina <= 0 then
			return height
		end
		if phase >= period then
			phase = 0
			charged = false
			moving = if moving == "L" then "R" else "L"
		end
	end
	return height
end

-- Прирост стамины в секунду при отдыхе на проводе со сменой рук каждые swap секунд.
local function wireRest(swap: number): number
	local hands: any = HandMachine.newHands(Config)
	hands.L.stamina, hands.R.stamina = 50, 50
	hands.L.state, hands.L.surface = "Holding", "Dry"
	hands.R.state, hands.R.surface = "Free", nil
	local start = hands.L.stamina + hands.R.stamina
	local cycles = 20
	local dt = 0.01
	for _ = 1, cycles do
		for _ = 1, math.round(swap / dt) do
			StaminaModel.step(hands, CTX, dt, Config)
		end
		-- Смена рук: свободная берётся, держащая отпускает.
		local holding, free = hands.L, hands.R
		if hands.R.state == "Holding" then
			holding, free = hands.R, hands.L
		end
		free.state, free.surface = "Holding", "Dry"
		free.stamina -= Config.Climb.grabCost
		holding.state, holding.surface = "Free", nil
	end
	return (hands.L.stamina + hands.R.stamina - start) / 2 / (cycles * swap)
end

local TABLE = {
	{ step = 3, speed = 1.5, height = 42 },
	{ step = 3, speed = 2, height = 48 },
	{ step = 3, speed = 3, height = 54 },
	{ step = 4, speed = 1.5, height = 49 },
	{ step = 4, speed = 2, height = 56 },
	{ step = 4, speed = 3, height = 68 },
	{ step = 6, speed = 1.5, height = 60 },
	{ step = 6, speed = 2, height = 72 },
	{ step = 6, speed = 3, height = 84 },
	{ step = 8, speed = 1.5, height = 64 },
	{ step = 8, speed = 2, height = 80 },
	{ step = 8, speed = 3, height = 97 },
}

return function(T: any)
	T.test("таблица бюджета, допуск 5 студов", function()
		for _, row in TABLE do
			T.near(
				climbUntilEmpty(row.step, row.speed),
				row.height,
				5,
				`шаг {row.step} скорость {row.speed}`
			)
		end
	end)

	T.test("шаг площадок: 40 студов проходят все сочетания", function()
		for _, row in TABLE do
			T.ok(
				climbUntilEmpty(row.step, row.speed) >= Config.Climb.platformSpacingMin,
				`шаг {row.step} скорость {row.speed}`
			)
		end
	end)

	T.test(
		"шаг площадок: 60 студов при шаге 4 и скорости 3, шаге 6 и скорости 2",
		function()
			T.ok(climbUntilEmpty(4, 3) >= Config.Climb.platformSpacingMax, "4 и 3")
			T.ok(climbUntilEmpty(6, 2) >= Config.Climb.platformSpacingMax, "6 и 2")
		end
	)

	T.test(
		"отдых на проводе: смена рук каждые 4 с даёт 0 ± 0,05 в секунду",
		function()
			T.near(wireRest(4), 0, 0.05)
		end
	)
end

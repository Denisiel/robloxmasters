--!strict

local Config = require("../../src/Shared/Config")
local HandStamina = require("../../src/Shared/Climb/HandStamina")

return function(T: any)
	local def = Config.HandDefs.Default

	T.test("на хвате стамина убывает и не уходит ниже нуля", function()
		T.near(HandStamina.step(100, true, 0, 1, def), 100 - def.DrainPerSecond, 1e-6)
		T.eq(HandStamina.step(1, true, 0, 10, def), 0)
	end)

	T.test("свободная рука ждёт RegenDelay", function()
		T.eq(HandStamina.step(50, false, def.RegenDelay / 2, 1, def), 50)
	end)

	T.test(
		"после задержки восстанавливается и не выше максимума",
		function()
			T.near(HandStamina.step(50, false, def.RegenDelay, 1, def), 50 + def.RegenPerSecond, 1e-6)
			T.eq(HandStamina.step(def.MaxStamina - 1, false, def.RegenDelay, 10, def), def.MaxStamina)
		end
	)

	T.test("значения берутся из переданной записи", function()
		local other = { MaxStamina = 10, DrainPerSecond = 1, RegenPerSecond = 2, RegenDelay = 0 }
		T.near(HandStamina.step(5, true, 0, 1, other), 4, 1e-6)
		T.near(HandStamina.step(5, false, 0, 1, other), 7, 1e-6)
	end)

	T.test("QA-02: две руки делят нагрузку", function()
		local mult = Config.SpriteHands.TWO_HAND_DRAIN_MULT
		local a, b = HandStamina.stepPair(30, 90, def, def, 1, mult)
		T.near(a + b, 116, 1e-6, "общий расход 4/с")
		T.near(a, b, 1e-6, "при равных максимумах доли равны")
	end)

	T.test("QA-02: одна рука держит 24 с, две — 48 с", function()
		for _, hz in { 30, 60, 144 } do
			local single, a, b = def.MaxStamina, def.MaxStamina, def.MaxStamina
			for tick = 1, 48 * hz do
				single = HandStamina.step(single, true, 0, 1 / hz, def)
				a, b = HandStamina.stepPair(a, b, def, def, 1 / hz, Config.SpriteHands.TWO_HAND_DRAIN_MULT)
				if tick == 24 * hz then
					T.near(single, 0, 1e-6)
					T.near(a + b, 96, 1e-6)
				end
			end
			T.near(a + b, 0, 1e-6)
		end
	end)

	T.test("QA-02: частая смена хвата до регенерации не создаёт запас", function()
		local a, b = 23, 85
		for i = 1, 40 do
			a, b = HandStamina.stepPair(a, b, def, def, 0.125, 1)
			a, b = b, HandStamina.step(a, true, 0, 0.125, def)
			T.near(a + b, 108 - i, 1e-6)
		end
	end)

	T.test("деление запаса по доле максимума", function()
		local a, b = HandStamina.split(120, 100, 100)
		T.near(a, 60, 1e-6)
		T.near(b, 60, 1e-6)
		local c, d = HandStamina.split(75, 100, 50)
		T.near(c, 50, 1e-6, "доля 50% от 100")
		T.near(d, 25, 1e-6, "доля 50% от 50")
	end)

	T.test("при нуле общего запаса обе руки на нуле", function()
		local a, b = HandStamina.stepPair(1, 1, def, def, 10, 1)
		T.eq(a, 0)
		T.eq(b, 0)
	end)

	T.test("покраснение: 0 при полной стамине, MAX_RED_OPACITY при нуле", function()
		local opacity = Config.SpriteHands.MAX_RED_OPACITY
		T.eq(HandStamina.redTransparency(1, opacity), 1)
		T.near(HandStamina.redTransparency(0, opacity), 1 - opacity, 1e-6)
		T.near(HandStamina.redTransparency(0.5, opacity), 1 - opacity / 2, 1e-6)
	end)

	T.test("запись Default задаёт все поля руки", function()
		for _, key in { "ModelName", "MaxStamina", "DrainPerSecond", "RegenPerSecond", "RegenDelay", "GripReach" } do
			T.ok(def[key] ~= nil, key)
		end
		T.ok(Config.HandDefs[Config.Hang.handId] ~= nil, "handId указывает на запись")
	end)
end

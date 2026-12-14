--!strict

local Config = require("../../src/Shared/Config")

return function(T: any)
	T.test("P1: Space не перехватывается рывком, действия не конфликтуют", function()
		local used: { [string]: string } = {}
		for action, keys in Config.Controls do
			for _, key in keys do
				T.ok(not used[key], key .. " назначена дважды")
				used[key] = action
			end
		end
		T.eq(used.Space, "Mantle")
		T.eq(used.LeftAlt, "Dash")
		T.eq(used.RightAlt, "Dash")
		T.eq(Config.SpriteHands.DASH_COOLDOWN, 10)
		T.eq(Config.Prototype.mantleTime, 0.3)
	end)
	T.test("значения ТЗ 4.3, 4.4, 4.10", function()
		local climb = Config.Climb
		T.eq(climb.staminaMax, 100)
		T.eq(climb.hangOneHand, 4)
		T.eq(climb.hangTwoHands, 1.5)
		T.eq(climb.grabCost, 8)
		T.eq(climb.regenFree, 6)
		T.eq(climb.regenRest, 20)
		T.eq(climb.reach, 15)
		T.eq(climb.reachTime, 0.15)
		T.eq(climb.inputLatencyMax, 0.1)
		T.eq(climb.fallRegrabWindow, 0.7)
		T.eq(climb.fallLethalHeight, 150)
	end)

	T.test("диапазон расхода перчаток 0,6-1,2 (ТЗ 4.4)", function()
		for name, glove in Config.Gloves do
			T.ok(glove.staminaMult >= 0.6 and glove.staminaMult <= 1.2, name)
		end
	end)

	T.test("время слома 1-2 с (ТЗ 4.6)", function()
		T.eq(Config.Surfaces.fragileBreakMin, 1)
		T.eq(Config.Surfaces.fragileBreakMax, 2)
	end)

	T.test("шесть поверхностей", function()
		for _, name in { "Dry", "Rust", "Wet", "Ice", "Insulation", "Fragile" } do
			T.ok((Config.Surfaces.types :: any)[name], name)
		end
	end)

	T.test("стенд: участки идут без разрывов от 0 до 360", function()
		local height = 0
		for _, section in Config.DevStand.sections do
			T.eq(section.from, height, "начало участка")
			height = section.to
		end
		T.eq(height, 360, "вершина")
	end)

	T.test("стенд: поверхности участков и вид описаны", function()
		for _, section in Config.DevStand.sections do
			T.ok((Config.Surfaces.types :: any)[section.surface], section.surface)
			T.ok((Config.DevStand.looks :: any)[section.surface], section.surface)
		end
	end)

	T.test(
		"стенд: участки поверхностей на высотах сценария 260-360",
		function()
			local expected = { Rust = 260, Wet = 280, Ice = 300, Insulation = 320, Fragile = 340 }
			for _, section in Config.DevStand.sections do
				local from = (expected :: any)[section.surface]
				if from then
					T.eq(section.from, from, section.surface)
				end
			end
		end
	)

	T.test("стенд: площадки 0, 40, 90, 150, 230, 260, 360", function()
		local heights = Config.DevStand.platformHeights
		local expected = { 0, 40, 90, 150, 230, 260, 360 }
		T.eq(#heights, #expected)
		for index, height in expected do
			T.eq(heights[index], height)
		end
	end)

	T.test("стенд: куски провода короче предела детали", function()
		T.ok(Config.DevStand.wirePieceMax <= Config.Surfaces.gripMaxLength)
	end)
end

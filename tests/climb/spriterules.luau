--!strict

local Config = require("../../src/Shared/Config")
local SpriteRules = require("../../src/Shared/Climb/SpriteRules")

return function(T: any)
	T.test("полёт только без хвата и без опоры", function()
		T.eq(SpriteRules.isFlying(false, false), true)
		T.eq(SpriteRules.isFlying(true, false), false, "закреплена рука")
		T.eq(SpriteRules.isFlying(false, true), false, "стоит на поверхности")
	end)

	T.test("спрайт свободной руки: 10 при ожидании хвата, иначе 9", function()
		T.eq(SpriteRules.freeSprite(true), 10)
		T.eq(SpriteRules.freeSprite(false), 9)
	end)

	T.test("слияние рук по MERGE_MAX_DISTANCE", function()
		local max = Config.SpriteHands.MERGE_MAX_DISTANCE
		local origin = vector.create(0, 0, 0)
		T.eq(SpriteRules.shouldMerge(origin, vector.create(max, 0, 0), max), true, "на пороге")
		T.eq(SpriteRules.shouldMerge(origin, vector.create(max + 0.01, 0, 0), max), false, "дальше порога")
	end)
end

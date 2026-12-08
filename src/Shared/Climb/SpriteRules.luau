--!strict
-- Выбор спрайтов рук: полёт и хват в одну точку, см. docs/climbing.md раздел 13. Без Roblox API.

local SpriteRules = {}

-- vector хранит числа одинарной точности: порог сравнивается с этим запасом.
local FLOAT_TOLERANCE = 1e-4

-- Полёт: ни одна рука не закреплена и игрок не стоит на поверхности.
function SpriteRules.isFlying(anyGripping: boolean, grounded: boolean): boolean
	return not anyGripping and not grounded
end

-- Номер спрайта свободной руки: 10 в ожидании хвата, иначе 9.
function SpriteRules.freeSprite(waiting: boolean): number
	return if waiting then 10 else 9
end

-- Две закреплённые руки рисуются одним спрайтом, если точки хвата не дальше maxDistance.
function SpriteRules.shouldMerge(a: vector, b: vector, maxDistance: number): boolean
	return vector.magnitude(a - b) <= maxDistance + FLOAT_TOLERANCE
end

return SpriteRules

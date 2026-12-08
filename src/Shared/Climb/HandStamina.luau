--!strict
-- Стамина рук за шаг: одной руки и общего запаса двух рук. Значения берутся из атрибутов модели руки. Без Roblox API.

export type Params = {
	MaxStamina: number,
	DrainPerSecond: number,
	RegenPerSecond: number,
	RegenDelay: number,
}

local HandStamina = {}

-- freeTime: сколько секунд рука свободна.
function HandStamina.step(stamina: number, gripping: boolean, freeTime: number, dt: number, params: Params): number
	if gripping then
		return math.max(stamina - params.DrainPerSecond * dt, 0)
	end
	if freeTime < params.RegenDelay then
		return stamina
	end
	return math.min(stamina + params.RegenPerSecond * dt, params.MaxStamina)
end

-- Деление общего запаса обратно по рукам: доля каждой руки равна её доле в общем максимуме.
-- Пример: руки 30 из 100 и 90 из 100 дают запас 120 из 200, то есть 60%; каждая рука получает 60 из 100.
function HandStamina.split(total: number, maxA: number, maxB: number): (number, number)
	local totalMax = maxA + maxB
	if totalMax <= 0 then
		return 0, 0
	end
	local fraction = math.clamp(total / totalMax, 0, 1)
	return maxA * fraction, maxB * fraction
end

-- Обе руки закреплены: запас общий, текущее значение равно сумме, расход равен сумме расходов,
-- умноженной на drainMult. Возвращает доли рук после шага; при нуле запаса обе получают 0.
function HandStamina.stepPair(
	a: number,
	b: number,
	pa: Params,
	pb: Params,
	dt: number,
	drainMult: number
): (number, number)
	local drain = (pa.DrainPerSecond + pb.DrainPerSecond) * drainMult * dt
	local total = math.max(a + b - drain, 0)
	return HandStamina.split(total, pa.MaxStamina, pb.MaxStamina)
end

-- Доля для покраснения: 0 при полной стамине, maxOpacity при нуле. Возвращает ImageTransparency.
function HandStamina.redTransparency(fraction: number, maxOpacity: number): number
	return 1 - maxOpacity * (1 - math.clamp(fraction, 0, 1))
end

return HandStamina

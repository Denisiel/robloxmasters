--!strict
-- Геометрия хвата, выбор цели, проверка разметки и сетка поиска. Без Roblox API.

local GripMath = {}

export type Candidate = {
	id: any,
	a: vector,
	b: vector,
}

export type Target = {
	id: any,
	t: number,
	point: vector,
	rayDistance: number,
	shoulderDistance: number,
}

export type GripData = {
	surfaceType: unknown,
	anchored: boolean,
	longestAxis: number,
	shape: unknown,
}

local EPSILON = 1e-9

-- Ближайшая точка отрезка к точке: параметр t и сама точка.
function GripMath.closestOnSegment(point: vector, a: vector, b: vector): (number, vector)
	local axis = b - a
	local lengthSquared = vector.dot(axis, axis)
	if lengthSquared < EPSILON then
		return 0, a
	end
	local t = math.clamp(vector.dot(point - a, axis) / lengthSquared, 0, 1)
	return t, a + axis * t
end

-- Ближайшая к лучу точка отрезка: t на отрезке, расстояние до луча, точка.
-- direction единичной длины, луч идёт от origin на length.
function GripMath.closestToRay(
	origin: vector,
	direction: vector,
	length: number,
	a: vector,
	b: vector
): (number, number, vector)
	local axis = b - a
	local offset = a - origin
	local axisSquared = vector.dot(axis, axis)

	local t = 0
	if axisSquared >= EPSILON then
		local alongDir = vector.dot(axis, direction)
		local denominator = axisSquared - alongDir * alongDir
		if denominator >= EPSILON then
			t = math.clamp((alongDir * vector.dot(offset, direction) - vector.dot(offset, axis)) / denominator, 0, 1)
		end
	end

	local point = a + axis * t
	local s = math.clamp(vector.dot(point - origin, direction), 0, length)
	local onRay = origin + direction * s

	-- На конце луча ближайшая точка отрезка могла сместиться: уточняем один раз.
	local refinedT = select(1, GripMath.closestOnSegment(onRay, a, b))
	local refinedPoint = a + axis * refinedT
	local refinedS = math.clamp(vector.dot(refinedPoint - origin, direction), 0, length)
	local refinedDistance = vector.magnitude(refinedPoint - (origin + direction * refinedS))
	local distance = vector.magnitude(point - onRay)
	if refinedDistance < distance then
		return refinedT, refinedDistance, refinedPoint
	end
	return t, distance, point
end

-- Выбор цели, docs/climbing.md, раздел 6. hasLineOfSight проверяет препятствия и вызывается только для подходящих.
function GripMath.selectTarget(
	candidates: { Candidate },
	origin: vector,
	direction: vector,
	shoulder: vector,
	cfg: any,
	hasLineOfSight: ((Candidate, vector) -> boolean)?,
	excludedPoint: vector?
): Target?
	local climb = cfg.Climb
	local rayLength = climb.reach + climb.aimRayExtra
	local best: Target? = nil

	for _, candidate in candidates do
		local t, rayDistance, point = GripMath.closestToRay(origin, direction, rayLength, candidate.a, candidate.b)
		local shoulderDistance = vector.magnitude(point - shoulder)
		local suitable = rayDistance <= climb.aimAssistRadius and shoulderDistance <= climb.reach
		if suitable and excludedPoint and vector.magnitude(point - excludedPoint) < climb.sameGripMinDist then
			suitable = false
		end
		if suitable then
			local current = best
			local better = current == nil
				or rayDistance < current.rayDistance - EPSILON
				or (
					math.abs(rayDistance - current.rayDistance) <= EPSILON
					and shoulderDistance < current.shoulderDistance
				)
			if better and (hasLineOfSight == nil or hasLineOfSight(candidate, point)) then
				best = {
					id = candidate.id,
					t = t,
					point = point,
					rayDistance = rayDistance,
					shoulderDistance = shoulderDistance,
				}
			end
		end
	end
	return best
end

-- Проверка разметки, docs/surfaces.md, раздел 1. Возвращает причину ошибки или nil.
function GripMath.validateGrip(data: GripData, cfg: any): string?
	local surfaceType = data.surfaceType
	if type(surfaceType) ~= "string" or cfg.Surfaces.types[surfaceType] == nil then
		return "неверный SurfaceType"
	end
	if not data.anchored then
		return "деталь не закреплена"
	end
	if data.longestAxis > cfg.Surfaces.gripMaxLength then
		return "ось длиннее предела"
	end
	if data.shape ~= nil and data.shape ~= "Segment" and data.shape ~= "Point" then
		return "неверный GripShape"
	end
	return nil
end

function GripMath.cellKey(x: number, y: number, z: number): string
	return `{x},{y},{z}`
end

-- Ключи ячеек сетки, пересекающих прямоугольную область.
function GripMath.cellsInBox(minimum: vector, maximum: vector, cellSize: number): { string }
	local keys = {}
	for x = math.floor(minimum.x / cellSize), math.floor(maximum.x / cellSize) do
		for y = math.floor(minimum.y / cellSize), math.floor(maximum.y / cellSize) do
			for z = math.floor(minimum.z / cellSize), math.floor(maximum.z / cellSize) do
				table.insert(keys, GripMath.cellKey(x, y, z))
			end
		end
	end
	return keys
end

return GripMath

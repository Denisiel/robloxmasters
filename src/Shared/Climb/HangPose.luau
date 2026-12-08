--!strict
-- Положение тела на хвате: якорь, плавные переходы и смещение WASD, см. docs/climbing.md. Без Roblox API и без физики.

local Types = require("../Types")

type LeanKey = Types.LeanKey

export type Pose = {
	base: vector,
	from: vector,
	to: vector,
	elapsed: number,
	duration: number,
	-- Смещение тела от якоря клавишами: текущее значение и твин от moveFrom к moveTo.
	move: vector,
	moveFrom: vector,
	moveTo: vector,
	moveElapsed: number,
	moveDuration: number,
}

local HangPose = {}

local EPSILON = 1e-6
local ZERO = vector.create(0, 0, 0)

-- Середина точек хвата: одна точка даёт её саму.
function HangPose.anchorOf(points: { vector }): vector
	local sum = ZERO
	for _, point in points do
		sum += point
	end
	return sum / #points
end

-- Средняя нормаль хватов. Противоположные нормали гасят друг друга: тогда берётся fallback.
function HangPose.normalOf(normals: { vector }, fallback: vector): vector
	local sum = ZERO
	for _, normal in normals do
		sum += normal
	end
	if vector.magnitude(sum) < EPSILON then
		return fallback
	end
	return vector.normalize(sum)
end

function HangPose.hangTarget(anchor: vector, normal: vector, cfg: any): vector
	return anchor + vector.create(0, -cfg.Hang.hangOffset, 0) + normal * cfg.Hang.wallStandoff
end

-- Плавность без перелёта: монотонно растёт от 0 до 1.
function HangPose.easeOut(alpha: number): number
	local rest = 1 - math.clamp(alpha, 0, 1)
	return 1 - rest * rest
end

-- Sine InOut: медленно, быстро, снова медленно.
function HangPose.sineInOut(alpha: number): number
	return (1 - math.cos(math.pi * math.clamp(alpha, 0, 1))) / 2
end

function HangPose.new(position: vector): Pose
	return {
		base = position,
		from = position,
		to = position,
		elapsed = 0,
		duration = 0,
		move = ZERO,
		moveFrom = ZERO,
		moveTo = ZERO,
		moveElapsed = 0,
		moveDuration = 0,
	}
end

-- Новая цель: движение начинается с текущего положения, без телепорта.
function HangPose.retarget(pose: Pose, to: vector, duration: number): ()
	pose.from = pose.base
	pose.to = to
	pose.elapsed = 0
	pose.duration = duration
end

local function unitOrZero(direction: vector): vector
	if vector.magnitude(direction) < EPSILON then
		return ZERO
	end
	return vector.normalize(direction)
end

-- Движение по взгляду в 3D: компоненты сохраняют пропорции угла камеры.
function HangPose.moveDirection(key: LeanKey?, look: vector, right: vector): vector
	if key == nil then
		return ZERO
	end
	local side = unitOrZero(right)
	local forward = unitOrZero(look)
	if key == "W" then
		return forward
	elseif key == "S" then
		return -forward
	elseif key == "D" then
		return side
	end
	return -side
end

-- Длина смещения с упором: hitDistance — расстояние до препятствия по лучу или nil.
function HangPose.clampOffset(maxOffset: number, hitDistance: number?, clearance: number): number
	if hitDistance == nil then
		return maxOffset
	end
	return math.clamp(hitDistance - clearance, 0, maxOffset)
end

-- Новая цель смещения. Твин стартует из текущего смещения, длительность = расстояние / speed,
-- поэтому средняя скорость за всё смещение равна speed. Та же цель твин не перезапускает.
function HangPose.setMoveTarget(pose: Pose, target: vector, speed: number): ()
	if vector.magnitude(target - pose.moveTo) < EPSILON then
		return
	end
	local distance = vector.magnitude(target - pose.move)
	pose.moveFrom = pose.move
	pose.moveTo = target
	pose.moveElapsed = 0
	pose.moveDuration = if speed > 0 then distance / speed else 0
end

-- Шаг позы, возвращает позицию тела.
function HangPose.step(pose: Pose, dt: number): vector
	pose.elapsed += dt
	local alpha = if pose.duration > 0 then pose.elapsed / pose.duration else 1
	pose.base = pose.from + (pose.to - pose.from) * HangPose.easeOut(alpha)

	pose.moveElapsed += dt
	local moveAlpha = if pose.moveDuration > 0 then pose.moveElapsed / pose.moveDuration else 1
	pose.move = pose.moveFrom + (pose.moveTo - pose.moveFrom) * HangPose.easeOut(moveAlpha)

	return pose.base + pose.move
end

return HangPose

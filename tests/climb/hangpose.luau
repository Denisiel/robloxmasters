--!strict

local Config = require("../../src/Shared/Config")
local HangPose = require("../../src/Shared/Climb/HangPose")

local function v(x: number, y: number, z: number): vector
	return vector.create(x, y, z)
end

local WALL_NORMAL = v(0, 0, 1)
local LOOK = v(0, 0, -1)
local RIGHT = v(1, 0, 0)
local FRAME = 1 / 60

return function(T: any)
	T.test("движение замедляется к цели", function()
		local pose = HangPose.new(vector.create(0, 0, 0))
		HangPose.setMoveTarget(pose, vector.create(4, 0, 0), 4)
		local previous = 0
		local lastStep = math.huge
		for _ = 1, 4 do
			local x = HangPose.step(pose, 0.25).x
			local step = x - previous
			T.ok(step > 0 and step < lastStep, "скорость уменьшается")
			lastStep = step
			previous = x
		end
		T.near(previous, 4, 1e-6)
	end)
	local hang = Config.Hang
	local sprite = Config.SpriteHands

	T.test("якорь: одна рука и середина двух", function()
		T.eq(HangPose.anchorOf({ v(1, 2, 3) }).y, 2)
		local middle = HangPose.anchorOf({ v(0, 10, 0), v(4, 20, 0) })
		T.near(middle.x, 2, 1e-6)
		T.near(middle.y, 15, 1e-6)
	end)

	T.test("поза висения: ниже руки и с отступом от поверхности", function()
		local target = HangPose.hangTarget(v(0, 10, 0), WALL_NORMAL, Config)
		T.near(target.y, 10 - hang.hangOffset, 1e-6)
		T.near(target.z, hang.wallStandoff, 1e-6)
	end)

	T.test("нормаль двух хватов и встречные нормали", function()
		local normal = HangPose.normalOf({ v(1, 0, 0), v(0, 0, 1) }, WALL_NORMAL)
		T.near(vector.magnitude(normal), 1, 1e-6)
		local fallback = HangPose.normalOf({ v(1, 0, 0), v(-1, 0, 0) }, WALL_NORMAL)
		T.eq(fallback.z, 1)
	end)

	T.test("Sine InOut: края и середина, монотонно", function()
		T.eq(HangPose.sineInOut(0), 0)
		T.near(HangPose.sineInOut(0.5), 0.5, 1e-6)
		T.near(HangPose.sineInOut(1), 1, 1e-6)
		T.ok(HangPose.sineInOut(0.1) < 0.1, "в начале медленно")
		T.ok(HangPose.sineInOut(0.9) > 0.9, "в конце медленно")
	end)

	T.test("подтягивание за anchorBlendTime, монотонно и без перелёта", function()
		local pose = HangPose.new(v(0, 0, 0))
		HangPose.retarget(pose, v(0, 8, 0), hang.anchorBlendTime)
		local previous = 0
		local elapsed = 0
		while elapsed < hang.anchorBlendTime * 2 do
			local y = HangPose.step(pose, FRAME).y
			T.ok(y >= previous - 1e-6, "тело не идёт назад")
			T.ok(y <= 8 + 1e-6, "нет перелёта")
			previous = y
			elapsed += FRAME
			if elapsed >= hang.anchorBlendTime + FRAME then
				T.near(y, 8, 1e-6, "достигнута цель")
			end
		end
		T.near(previous, 8, 1e-6)
	end)

	T.test("смена цели начинается с текущего положения", function()
		local pose = HangPose.new(v(0, 0, 0))
		HangPose.retarget(pose, v(0, 8, 0), hang.anchorBlendTime)
		local before = HangPose.step(pose, FRAME * 3).y
		HangPose.retarget(pose, v(0, 2, 0), hang.anchorBlendTime)
		local after = HangPose.step(pose, 0).y
		T.near(after, before, 1e-6, "нет телепорта")
	end)

	T.test("в покое позиция не меняется", function()
		local pose = HangPose.new(v(1, 2, 3))
		for _ = 1, 120 do
			local position = HangPose.step(pose, FRAME)
			T.eq(position.x, 1)
			T.eq(position.y, 2)
			T.eq(position.z, 3)
		end
	end)

	T.test("WASD по взгляду в 3D", function()
		local function dir(key: any, look: vector?): vector
			return HangPose.moveDirection(key, look or LOOK, RIGHT)
		end
		T.near(dir("W").z, -1, 1e-6, "W вперёд")
		T.near(dir("S").z, 1, 1e-6, "S назад")
		T.near(dir("D").x, 1, 1e-6, "D вправо")
		T.near(dir("A").x, -1, 1e-6, "A влево")
		T.eq(vector.magnitude(dir(nil)), 0, "нет клавиши")
		local tilted = dir("W", vector.normalize(v(0, -1, -1)))
		T.near(tilted.y, -math.sqrt(0.5), 1e-6, "вертикальная скорость пропорциональна наклону")
		T.near(tilted.z, -math.sqrt(0.5), 1e-6)
		local vertical = dir("W", v(0, 1, 0))
		T.near(vertical.y, 1, 1e-6)
		T.near(vertical.z, 0, 1e-6)
		local angle = math.rad(5)
		local small = dir("W", v(math.sin(angle), 0, -math.cos(angle)))
		T.near(small.x, math.sin(angle), 1e-6, "малый угол сохраняет малое боковое движение")
		local smallUp = dir("W", v(0, math.sin(angle), -math.cos(angle)))
		T.near(smallUp.y, math.sin(angle), 1e-6, "малый наклон даёт медленный подъём")
	end)

	T.test("упор в стену уменьшает смещение", function()
		T.eq(HangPose.clampOffset(2.5, nil, 1), 2.5)
		T.near(HangPose.clampOffset(2.5, 2, 1), 1, 1e-6)
		T.eq(HangPose.clampOffset(2.5, 0.5, 1), 0)
	end)

	T.test("смещение: средняя скорость равна speed и без перелёта", function()
		local pose = HangPose.new(v(0, 0, 0))
		local speed = 8
		local target = sprite.MOVE_MAX_OFFSET
		HangPose.setMoveTarget(pose, v(target, 0, 0), speed)
		T.near(
			pose.moveDuration,
			target / speed,
			1e-6,
			"длительность = расстояние / скорость"
		)
		local previous = 0
		local elapsed = 0
		while elapsed < pose.moveDuration + FRAME do
			local x = HangPose.step(pose, FRAME).x
			T.ok(x >= previous - 1e-6 and x <= target + 1e-6, "монотонно и без перелёта")
			previous = x
			elapsed += FRAME
		end
		T.near(previous, target, 1e-6, "дошёл")
	end)

	T.test(
		"смена направления посреди смещения стартует с текущего места",
		function()
			local pose = HangPose.new(v(0, 0, 0))
			HangPose.setMoveTarget(pose, v(2, 0, 0), 8)
			local before = HangPose.step(pose, FRAME * 5)
			HangPose.setMoveTarget(pose, v(0, 0, 0), 8)
			local after = HangPose.step(pose, 0)
			T.near(after.x, before.x, 1e-6, "нет рывка")
			HangPose.step(pose, 5)
			T.near(pose.move.x, 0, 1e-6, "вернулся к якорю")
		end
	)

	T.test("та же цель не перезапускает твин", function()
		local pose = HangPose.new(v(0, 0, 0))
		HangPose.setMoveTarget(pose, v(2, 0, 0), 8)
		HangPose.step(pose, FRAME * 5)
		local elapsed = pose.moveElapsed
		HangPose.setMoveTarget(pose, v(2, 0, 0), 8)
		T.eq(pose.moveElapsed, elapsed)
	end)
end

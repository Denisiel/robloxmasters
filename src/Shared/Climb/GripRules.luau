--!strict
-- Правила хвата: перезарядка и смена положения руки, см. docs/climbing.md. Без Roblox API.
-- TODO(server): сервер проверяет те же правила, когда появится серверная проверка.

local Types = require("../Types")

local GripRules = {}

-- lastGripTime равен nil, пока рука ни разу не крепилась.
function GripRules.CanGrab(now: number, lastGripTime: number?, cooldown: number): boolean
	return lastGripTime == nil or now - lastGripTime >= cooldown
end

function GripRules.CooldownRemaining(now: number, lastGripTime: number?, cooldown: number): number
	if lastGripTime == nil then
		return 0
	end
	return math.max(cooldown - (now - lastGripTime), 0)
end

-- Сменить положение руки можно стоя на поверхности или когда закреплены обе руки.
-- Контроллер это не вызывает: закреплённая рука переставляется только через отпускание кнопки.
function GripRules.CanRepositionHand(handStates: { Types.GripState }, isGrounded: boolean): boolean
	if isGrounded then
		return true
	end
	local gripping = 0
	for _, state in handStates do
		if state == "Gripping" then
			gripping += 1
		end
	end
	return gripping == #handStates and gripping > 0
end

return GripRules

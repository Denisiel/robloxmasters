--!strict
-- Переходы состояний рук и тела, см. docs/climbing.md, раздел 4. Без Roblox API.

local Types = require("../Types")

local HandMachine = {}

function HandMachine.newHand(cfg: any): Types.Hand
	return {
		state = "Free",
		stamina = cfg.Climb.staminaMax,
		slip = 0,
		surface = nil,
		pressed = false,
		searching = false,
		reachStartedAt = 0,
		tornAt = -math.huge,
	}
end

function HandMachine.newHands(cfg: any): Types.Hands
	return { L = HandMachine.newHand(cfg), R = HandMachine.newHand(cfg) }
end

-- Нажата кнопка. Возвращает true, если рука начала движение к цели.
function HandMachine.press(hand: Types.Hand, hasTarget: boolean, surface: Types.SurfaceType?, now: number): boolean
	hand.pressed = true
	if hand.state ~= "Free" then
		return false
	end
	if not hasTarget then
		hand.searching = true
		return false
	end
	assert(surface, "цель без поверхности")
	hand.searching = false
	hand.state = "Reaching"
	hand.surface = surface
	hand.reachStartedAt = now
	return true
end

-- Рука в поиске нашла цель.
function HandMachine.searchFound(hand: Types.Hand, surface: Types.SurfaceType, now: number): boolean
	if hand.state ~= "Free" or not hand.searching or not hand.pressed then
		return false
	end
	return HandMachine.press(hand, true, surface, now)
end

-- Прошло reachTime: рука держит. cost списывается с руки, скольжение обнуляется.
function HandMachine.reachFinished(hand: Types.Hand, cost: number, now: number, cfg: any): boolean
	if hand.state ~= "Reaching" or now - hand.reachStartedAt < cfg.Climb.reachTime then
		return false
	end
	hand.state = "Holding"
	hand.slip = 0
	hand.stamina = math.max(hand.stamina - cost, 0)
	return true
end

-- Кнопка отпущена. Возвращает true, если рука отпустила цель и об этом нужно сообщить серверу.
function HandMachine.release(hand: Types.Hand): boolean
	hand.pressed = false
	hand.searching = false
	if hand.state == "Reaching" or hand.state == "Holding" or hand.state == "Slipping" then
		hand.state = "Free"
		hand.surface = nil
		hand.slip = 0
		return true
	end
	return false
end

-- Срыв решает сервер.
function HandMachine.tear(hand: Types.Hand, now: number): boolean
	if hand.state ~= "Holding" and hand.state ~= "Slipping" then
		return false
	end
	hand.state = "Torn"
	hand.surface = nil
	hand.slip = 0
	hand.searching = false
	hand.tornAt = now
	return true
end

-- Сервер отклонил хват.
function HandMachine.reject(hand: Types.Hand): boolean
	if hand.state ~= "Reaching" and hand.state ~= "Holding" and hand.state ~= "Slipping" then
		return false
	end
	hand.state = "Free"
	hand.surface = nil
	hand.slip = 0
	return true
end

-- После срыва нужно отпустить кнопку и подождать tornLockout.
function HandMachine.update(hand: Types.Hand, now: number, cfg: any): ()
	if hand.state == "Torn" and not hand.pressed and now - hand.tornAt >= cfg.Climb.tornLockout then
		hand.state = "Free"
	end
end

function HandMachine.heldCount(hands: Types.Hands): number
	local function held(hand: Types.Hand): number
		return if hand.state == "Holding" or hand.state == "Slipping" then 1 else 0
	end
	return held(hands.L) + held(hands.R)
end

function HandMachine.bodyState(hands: Types.Hands, standing: boolean, dead: boolean): Types.BodyState
	if dead then
		return "Dead"
	end
	if standing then
		return "Grounded"
	end
	if HandMachine.heldCount(hands) > 0 then
		return "Hanging"
	end
	return "Falling"
end

return HandMachine

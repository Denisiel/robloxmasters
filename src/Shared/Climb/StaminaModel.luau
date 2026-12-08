--!strict
-- Расчёт стамины за шаг, см. docs/climbing.md, раздел 5. Без Roblox API.

local Types = require("../Types")

local StaminaModel = {}

local function isHeld(hand: Types.Hand): boolean
	return hand.state == "Holding" or hand.state == "Slipping"
end

local function stepHand(
	hand: Types.Hand,
	other: Types.Hand,
	heldCount: number,
	ctx: Types.StaminaContext,
	dt: number,
	cfg: any
): boolean
	local climb = cfg.Climb
	local glove = cfg.Gloves[ctx.glove]
	local wasAboveZero = hand.stamina > 0

	if isHeld(hand) then
		if not ctx.standing then
			local surface = hand.surface
			assert(surface, "рука на хвате без поверхности")
			local base = if heldCount == 1 then climb.hangOneHand else climb.hangTwoHands
			hand.stamina -= base * glove.staminaMult * cfg.Surfaces.types[surface].drainMult * dt
		end
	else
		local regen = if ctx.onRest then climb.regenRest else climb.regenFree
		if isHeld(other) and other.surface then
			regen *= cfg.Surfaces.types[other.surface].regenMult
		end
		hand.stamina += regen * dt
	end

	hand.stamina = math.clamp(hand.stamina, 0, climb.staminaMax)
	return isHeld(hand) and wasAboveZero and hand.stamina <= 0
end

-- Возвращает руки, у которых стамина стала нулём на этом шаге. Срыв решает вызывающий код.
function StaminaModel.step(hands: Types.Hands, ctx: Types.StaminaContext, dt: number, cfg: any): { Types.HandId }
	local heldCount = (if isHeld(hands.L) then 1 else 0) + (if isHeld(hands.R) then 1 else 0)
	local emptied: { Types.HandId } = {}
	if stepHand(hands.L, hands.R, heldCount, ctx, dt, cfg) then
		table.insert(emptied, "L")
	end
	if stepHand(hands.R, hands.L, heldCount, ctx, dt, cfg) then
		table.insert(emptied, "R")
	end
	return emptied
end

-- Цена хвата. overSpeed — тело быстрее catchSpeedMax.
function StaminaModel.grabCost(glove: Types.GloveName, overSpeed: boolean, cfg: any): number
	local base = cfg.Climb.grabCost + (if overSpeed then cfg.Climb.catchExtraCost else 0)
	return base * cfg.Gloves[glove].staminaMult
end

function StaminaModel.dashCost(glove: Types.GloveName, cfg: any): number
	return cfg.Climb.dashCost * cfg.Gloves[glove].staminaMult
end

function StaminaModel.canDash(hands: Types.Hands, glove: Types.GloveName, cfg: any): boolean
	local cost = StaminaModel.dashCost(glove, cfg)
	return (isHeld(hands.L) or isHeld(hands.R)) and hands.L.stamina >= cost and hands.R.stamina >= cost
end

return StaminaModel

--!strict
-- Скольжение и хрупкость поверхностей, см. docs/surfaces.md. Без Roblox API.

local Types = require("../Types")

export type SlipContext = {
	heldCount: number,
	standing: boolean,
	glove: Types.GloveName,
}

local SurfaceModel = {}

function SurfaceModel.isHolding(hand: Types.Hand): boolean
	return hand.state == "Holding" or hand.state == "Slipping"
end

-- Скорость накопления скольжения у руки на хвате, студы/с.
function SurfaceModel.slipRate(surface: string, ctx: SlipContext, cfg: any): number
	local load = if ctx.heldCount == 1 then cfg.Surfaces.slipLoadOne else cfg.Surfaces.slipLoadTwo
	if ctx.standing then
		load = 0
	end
	local glove = cfg.Gloves[ctx.glove]
	local gloveMult = glove.slipMult[surface] or 1
	return cfg.Surfaces.types[surface].slipRate * gloveMult * load
end

-- Шаг скольжения. Возвращает причину срыва, если предел достигнут.
function SurfaceModel.stepHand(hand: Types.Hand, ctx: SlipContext, dt: number, cfg: any): Types.TearReason?
	if not SurfaceModel.isHolding(hand) then
		return nil
	end
	assert(hand.surface, "рука на хвате без поверхности")
	local surface = hand.surface :: Types.SurfaceType

	local rate = SurfaceModel.slipRate(surface, ctx, cfg)
	if rate > 0 then
		hand.state = "Slipping"
		hand.slip += rate * dt
	else
		hand.state = "Holding"
	end

	if hand.slip >= cfg.Surfaces.types[surface].slipBreak then
		return "SlipBreak"
	end
	return nil
end

-- Новый параметр t руки на отрезке. gravityAlong — проекция силы тяжести на ось от 0 к 1, от -1 до 1.
function SurfaceModel.slide(
	t: number,
	rate: number,
	dt: number,
	gravityAlong: number,
	segmentLength: number
): (number, boolean)
	if segmentLength <= 0 then
		return t, false
	end
	local moved = t + rate * dt * gravityAlong / segmentLength
	if moved <= 0 or moved >= 1 then
		return math.clamp(moved, 0, 1), rate > 0 and gravityAlong ~= 0
	end
	return moved, false
end

-- Время до слома хрупкой детали. roll — случайное число от 0 до 1.
function SurfaceModel.fragileDelay(roll: number, cfg: any): number
	local surfaces = cfg.Surfaces
	return surfaces.fragileBreakMin + (surfaces.fragileBreakMax - surfaces.fragileBreakMin) * roll
end

return SurfaceModel

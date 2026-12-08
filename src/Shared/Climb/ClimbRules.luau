--!strict
-- Правила проверки хвата и движения на сервере, см. docs/climbing.md, разделы 9 и 10. Без Roblox API.

local Types = require("../Types")

local ClimbRules = {}

function ClimbRules.isFiniteNumber(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function ClimbRules.validHandId(value: unknown): boolean
	return value == "L" or value == "R"
end

function ClimbRules.validT(value: unknown): boolean
	return ClimbRules.isFiniteNumber(value) and (value :: number) >= 0 and (value :: number) <= 1
end

-- Открыто ли окно хвата в падении. Хват должен начаться внутри окна.
function ClimbRules.grabWindowOpen(kind: Types.LossKind, lostAt: number, now: number, cfg: any): boolean
	local window = if kind == "tear" then cfg.Climb.fallRegrabWindow else cfg.Climb.flightRegrabWindow
	return now - lostAt <= window
end

function ClimbRules.reachLimit(bodySpeed: number, ping: number, cfg: any): number
	local climb = cfg.Climb
	return climb.reach + climb.reachTolerance + math.min(bodySpeed * ping, climb.lagReachMax)
end

function ClimbRules.displacementOk(distance: number, dt: number, cfg: any): boolean
	return distance <= cfg.Climb.speedLimitAny * dt + cfg.Climb.reachTolerance
end

return ClimbRules

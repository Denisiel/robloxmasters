--!strict
-- Урон от падения, см. docs/climbing.md, раздел 10. Без Roblox API.

local FallModel = {}

-- Доля запаса здоровья от 0 до 1.
function FallModel.damage(height: number, cfg: any): number
	local safe = cfg.Climb.fallSafeHeight
	local lethal = cfg.Climb.fallLethalHeight
	return math.clamp((height - safe) / (lethal - safe), 0, 1)
end

return FallModel

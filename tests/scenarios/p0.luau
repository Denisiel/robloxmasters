--!strict
-- Run from the repository root with lune run tests/scenarios/p0.luau.
local config = require("../../src/Shared/Config")
local stamina = require("../../src/Shared/Climb/HandStamina")
local p = config.HandDefs.Default
for _, hz in { 30, 60, 144 } do
	for _, pair in { false, true } do
		local a, b = p.MaxStamina, p.MaxStamina
		local ticks = 0
		while a > 0 and ticks < 90 * hz do
			if pair then
				a, b = stamina.stepPair(a, b, p, p, 1 / hz, config.SpriteHands.TWO_HAND_DRAIN_MULT)
			else
				a = stamina.step(a, true, 0, 1 / hz, p)
			end
			ticks += 1
			if ticks == 12 * hz then
				print(string.format("%d Hz pair=%s 12s: %.3f / %.3f", hz, tostring(pair), a, b))
			end
		end
		print(string.format("empty: %.4fs", ticks / hz))
	end
end

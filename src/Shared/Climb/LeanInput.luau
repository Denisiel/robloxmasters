--!strict
-- Зажатые клавиши движения: суммирование направлений без ускорения по диагонали.

local Types = require("../Types")

type LeanKey = Types.LeanKey

export type LeanState = {
	stack: { LeanKey },
}

local LeanInput = {}

function LeanInput.new(): LeanState
	return { stack = {} }
end

function LeanInput.release(state: LeanState, key: LeanKey): ()
	local index = table.find(state.stack, key)
	if index then
		table.remove(state.stack, index)
	end
end

function LeanInput.press(state: LeanState, key: LeanKey): ()
	LeanInput.release(state, key)
	table.insert(state.stack, key)
end

function LeanInput.active(state: LeanState): LeanKey?
	return state.stack[#state.stack]
end

function LeanInput.clear(state: LeanState): ()
	table.clear(state.stack)
end

-- Камера задаёт ортогональные направления; высота сохраняет долю наклона взгляда.
function LeanInput.direction(state: LeanState, look: vector, right: vector): vector
 local forward, side = 0, 0
 for _, key in state.stack do
  if key == "W" then forward += 1
  elseif key == "S" then forward -= 1
  elseif key == "D" then side += 1
  elseif key == "A" then side -= 1 end
 end
 local direction = look * forward + right * side
 local magnitude = vector.magnitude(direction)
 return if magnitude > 1e-6 then direction / magnitude else vector.create(0, 0, 0)
end

function LeanInput.label(state: LeanState): string
 return if #state.stack > 0 then table.concat(state.stack, "+") else "-"
end

return LeanInput

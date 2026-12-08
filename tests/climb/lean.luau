--!strict

local LeanInput = require("../../src/Shared/Climb/LeanInput")

return function(T: any)
 T.test("все сочетания WASD: диагонали и компенсация", function()
  local keys = {"W", "A", "S", "D"}
  local look = vector.normalize(vector.create(0, 1, -1))
  local right = vector.create(1, 0, 0)
  for mask = 0, 15 do
   local state = LeanInput.new()
   local expected = vector.create(0, 0, 0)
   local dirs = {look, -right, -look, right}
   for i, key in keys do
    if bit32.band(mask, bit32.lshift(1, i - 1)) ~= 0 then
     LeanInput.press(state, key :: any)
     expected += dirs[i]
    end
   end
   local magnitude = vector.magnitude(expected)
   if magnitude > 0 then expected /= magnitude end
   T.near(vector.magnitude(LeanInput.direction(state, look, right) - expected), 0, 1e-6)
  end
 end)
 T.test("отпускание диагонали сохраняет оставшуюся клавишу", function()
  local state = LeanInput.new()
  local look, right = vector.create(0,0,-1), vector.create(1,0,0)
  LeanInput.press(state,"W"); LeanInput.press(state,"D"); LeanInput.press(state,"D")
  T.near(vector.magnitude(LeanInput.direction(state,look,right)),1,1e-6)
  LeanInput.release(state,"D")
  T.eq(LeanInput.direction(state,look,right),look)
  LeanInput.clear(state)
  T.eq(vector.magnitude(LeanInput.direction(state,look,right)),0)
 end)
	T.test("стек клавиш: W, +A, -A, -W", function()
		local state = LeanInput.new()
		T.eq(LeanInput.active(state), nil, "нейтраль в начале")
		LeanInput.press(state, "W")
		T.eq(LeanInput.active(state), "W", "зажата W")
		LeanInput.press(state, "A")
		T.eq(LeanInput.active(state), "A", "нажата A поверх W")
		LeanInput.release(state, "A")
		T.eq(LeanInput.active(state), "W", "возврат к W")
		LeanInput.release(state, "W")
		T.eq(LeanInput.active(state), nil, "нейтраль в конце")
	end)

	T.test("отпущена не последняя клавиша: активная не меняется", function()
		local state = LeanInput.new()
		LeanInput.press(state, "W")
		LeanInput.press(state, "D")
		LeanInput.release(state, "W")
		T.eq(LeanInput.active(state), "D")
		LeanInput.release(state, "D")
		T.eq(LeanInput.active(state), nil)
	end)

	T.test(
		"повторное нажатие поднимает клавишу наверх и не дублирует её",
		function()
			local state = LeanInput.new()
			LeanInput.press(state, "S")
			LeanInput.press(state, "A")
			LeanInput.press(state, "S")
			T.eq(LeanInput.active(state), "S")
			LeanInput.release(state, "S")
			T.eq(LeanInput.active(state), "A")
		end
	)

	T.test("любая комбинация из четырёх клавиш", function()
		local state = LeanInput.new()
		for _, key in { "W", "A", "S", "D" } do
			LeanInput.press(state, key :: any)
			T.eq(LeanInput.active(state), key)
		end
		for _, pair in { { "D", "S" }, { "S", "A" }, { "A", "W" } } do
			LeanInput.release(state, pair[1] :: any)
			T.eq(LeanInput.active(state), pair[2])
		end
	end)

	T.test("отпускание незажатой клавиши и очистка", function()
		local state = LeanInput.new()
		LeanInput.release(state, "W")
		T.eq(LeanInput.active(state), nil)
		LeanInput.press(state, "A")
		LeanInput.clear(state)
		T.eq(LeanInput.active(state), nil)
	end)
end

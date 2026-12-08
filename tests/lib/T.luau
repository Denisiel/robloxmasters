--!strict

local T = {}

local passed = 0
local failures: { string } = {}

function T.test(name: string, body: () -> ()): ()
	local ok, err = xpcall(body, function(message)
		return tostring(message)
	end)
	if ok then
		passed += 1
	else
		table.insert(failures, `{name}: {err}`)
	end
end

function T.eq(actual: any, expected: any, label: string?): ()
	if actual ~= expected then
		error(`{label or "значение"}: получено {actual}, ожидалось {expected}`, 2)
	end
end

function T.near(actual: number, expected: number, tolerance: number, label: string?): ()
	if math.abs(actual - expected) > tolerance then
		error(
			`{label or "значение"}: получено {actual}, ожидалось {expected} ± {tolerance}`,
			2
		)
	end
end

function T.ok(condition: any, label: string?): ()
	if not condition then
		error(label or "условие не выполнено", 2)
	end
end

function T.report(): number
	print(`Пройдено: {passed}, упало: {#failures}`)
	for _, failure in failures do
		print(`FAIL {failure}`)
	end
	return #failures
end

return T

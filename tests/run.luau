--!strict
-- Запуск чистых тестов: lune run tests/run.luau

local process = require("@lune/process")

local T = require("./lib/T")

local suites = {
	require("./inventory"),
	require("./haven"),
	require("./expedition"),
	require("./climb/edgegrip"),
	require("./climb/config"),
	require("./climb/surface"),
	require("./climb/stamina"),
	require("./climb/budget"),
	require("./climb/hand"),
	require("./climb/rules"),
	require("./climb/geometry"),
	require("./climb/lean"),
	require("./climb/hangpose"),
	require("./climb/handstamina"),
	require("./climb/griprules"),
	require("./climb/spriterules"),
}

for _, suite in suites do
	suite(T)
end

local failed = T.report()
process.exit(if failed > 0 then 1 else 0)

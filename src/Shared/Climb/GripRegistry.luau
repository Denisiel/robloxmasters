--!strict
-- Индекс деталей с тегом Grip и сетка поиска, см. docs/climbing.md, раздел 6, и docs/surfaces.md, раздел 1.

local CollectionService = game:GetService("CollectionService")

local Config = require("../Config")
local GripMath = require("./GripMath")

local TAG = "Grip"

type Entry = {
	part: BasePart,
	candidate: GripMath.Candidate,
	cells: { string },
}

local GripRegistry = {}

local entries: { [BasePart]: Entry } = {}
local grid: { [string]: { [BasePart]: boolean } } = {}
local started = false

local function toVector(value: Vector3): vector
	return vector.create(value.X, value.Y, value.Z)
end

local function longestAxis(part: BasePart): (Vector3, number)
	local size = part.Size
	if size.X >= size.Y and size.X >= size.Z then
		return part.CFrame.RightVector, size.X
	elseif size.Y >= size.Z then
		return part.CFrame.UpVector, size.Y
	end
	return part.CFrame.LookVector, size.Z
end

local function remove(part: BasePart): ()
	local entry = entries[part]
	if not entry then
		return
	end
	for _, key in entry.cells do
		local cell = grid[key]
		if cell then
			cell[part] = nil
			if next(cell) == nil then
				grid[key] = nil
			end
		end
	end
	entries[part] = nil
end

local function add(instance: Instance): ()
	if not instance:IsA("BasePart") then
		warn(`[GripInvalid] {instance:GetFullName()}: тег Grip не на детали`)
		return
	end
	local part = instance :: BasePart
	local axis, axisLength = longestAxis(part)
	local shape = part:GetAttribute("GripShape")
	local reason = GripMath.validateGrip({
		surfaceType = part:GetAttribute("SurfaceType"),
		anchored = part.Anchored,
		longestAxis = axisLength,
		shape = shape,
	}, Config)
	if reason then
		warn(`[GripInvalid] {part:GetFullName()}: {reason}`)
		return
	end

	local center = part.Position
	local half = if shape == "Point" then Vector3.zero else axis * (axisLength / 2)
	local a, b = toVector(center - half), toVector(center + half)
	local minimum = vector.min(a, b)
	local maximum = vector.max(a, b)
	local cells = GripMath.cellsInBox(minimum, maximum, Config.Climb.gridCell)

	entries[part] = { part = part, candidate = { id = part, a = a, b = b }, cells = cells }
	for _, key in cells do
		local cell = grid[key]
		if not cell then
			cell = {}
			grid[key] = cell
		end
		cell[part] = true
	end
end

function GripRegistry.start(): ()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(instance)
		if instance:IsA("BasePart") then
			remove(instance)
		end
	end)
	for _, instance in CollectionService:GetTagged(TAG) do
		add(instance)
	end
end

-- Концы отрезка детали с верной разметкой, иначе nil.
function GripRegistry.segment(part: BasePart): (vector?, vector?)
	local entry = entries[part]
	if entry == nil then
		return nil, nil
	end
	return entry.candidate.a, entry.candidate.b
end

-- Детали в кубе вокруг точки.
function GripRegistry.query(position: Vector3, radius: number): { GripMath.Candidate }
	local center = toVector(position)
	local extent = vector.create(radius, radius, radius)
	local keys = GripMath.cellsInBox(center - extent, center + extent, Config.Climb.gridCell)
	local seen: { [BasePart]: boolean } = {}
	local result: { GripMath.Candidate } = {}
	for _, key in keys do
		local cell = grid[key]
		if cell then
			for part in cell do
				if not seen[part] then
					seen[part] = true
					local entry = entries[part]
					if entry and part:GetAttribute("Broken") ~= true then
						table.insert(result, entry.candidate)
					end
				end
			end
		end
	end
	return result
end

return GripRegistry

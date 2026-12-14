--!strict
-- Тестовая вышка из docs/stage-1.md. Собирается кодом и только в Studio.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local shared_ = ReplicatedStorage:WaitForChild("Shared")
local Config: any = (require :: any)(shared_:WaitForChild("Config"))

local TestStand = {}

local function applyLook(part: BasePart, look: any): ()
	part.Material = (Enum.Material :: any)[look.material]
	part.Color = Color3.fromRGB(look.r, look.g, look.b)
end

local function newPart(name: string, size: Vector3, position: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function newGrip(name: string, size: Vector3, position: Vector3, surface: string, parent: Instance): Part
	local part = newPart(name, size, position, parent)
	applyLook(part, Config.DevStand.looks[surface])
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = true
	part:SetAttribute("SurfaceType", surface)
	CollectionService:AddTag(part, "Grip")
	CollectionService:AddTag(part, "Climbable")
	return part
end

local function buildSection(section: any, parent: Instance): ()
	local stand = Config.DevStand
	local thick = stand.wireThickness
	local height = section.to - section.from

	for _, side in { -1, 1 } do
		local pieces = math.ceil(height / stand.wirePieceMax)
		local pieceLength = height / pieces
		for index = 1, pieces do
			local y = section.from + pieceLength * (index - 0.5)
			newGrip(
				`Wire_{section.surface}`,
				Vector3.new(thick, pieceLength, thick),
				Vector3.new(side * stand.wireOffsetX, y, 0),
				section.surface,
				parent
			)
		end
	end

	local width = stand.wireOffsetX * 2
	local y = section.from + stand.barSpacing
	while y < section.to do
		newGrip(
			`Bar_{section.surface}`,
			Vector3.new(width, thick, thick),
			Vector3.new(0, y, 0),
			section.surface,
			parent
		)
		y += stand.barSpacing
	end
end

local function buildPlatform(height: number, parent: Instance): ()
	local stand = Config.DevStand
	local size = stand.platformSize
	local platform = newPart(
		`Platform_{height}`,
		Vector3.new(size.x, size.y, size.z),
		Vector3.new(0, height - size.y / 2, stand.platformOffsetZ),
		parent
	)
	applyLook(platform, stand.platformLook)
	CollectionService:AddTag(platform, "RestPlatform")
	CollectionService:AddTag(platform, "Climbable")
end

local function buildGround(parent: Instance): ()
	local stand = Config.DevStand
	if workspace:FindFirstChild("Baseplate") == nil then
		local size = stand.groundSize
		local ground = newPart("Ground", Vector3.new(size.x, size.y, size.z), Vector3.new(0, stand.groundY, 0), parent)
		applyLook(ground, stand.groundLook)
	end

	for _, descendant in workspace:GetDescendants() do
		if descendant:IsA("SpawnLocation") then
			descendant.Enabled = false
		end
	end
	local spawnPoint = Instance.new("SpawnLocation")
	spawnPoint.Name = "DevSpawn"
	spawnPoint.Anchored = true
	spawnPoint.Neutral = true
	spawnPoint.Duration = 0
	spawnPoint.Size = Vector3.new(stand.spawnSize.x, stand.spawnSize.y, stand.spawnSize.z)
	spawnPoint.Position = Vector3.new(0, stand.groundY, stand.spawnZ)
	spawnPoint.Parent = parent
end

local function buildGroundWires(parent: Instance): ()
	local stand = Config.DevStand
	local y = stand.groundWireHeight
	local size = Vector3.new(stand.groundWireLength, stand.wireThickness, stand.wireThickness)
	newGrip("SwingWire", size, Vector3.new(stand.swingWireX, y, 0), "Dry", parent)
	newGrip("DashWireA", size, Vector3.new(stand.dashWireX, y, 0), "Dry", parent)
	newGrip("DashWireB", size, Vector3.new(stand.dashWireX, y, stand.dashWireGap), "Dry", parent)
	newGrip("IceWire", size, Vector3.new(0, y, stand.iceWireZ), "Ice", parent)
end

local function buildWall(parent: Instance): ()
	local stand = Config.DevStand
	local wall = stand.wall
	local part = newPart(
		"ClimbWall",
		Vector3.new(wall.width, wall.height, wall.thickness),
		Vector3.new(0, wall.height / 2, wall.z),
		parent
	)
	applyLook(part, stand.wallLook)
	CollectionService:AddTag(part, "Climbable")
end

-- QA-01/02: два разных края в пределах досягаемости со старта.
local function buildGripCourse(parent: Instance): ()
	local z = Config.DevStand.wall.z + Config.DevStand.wall.thickness / 2 + 2
	for index, height in { 6, 8 } do
		local x = if index == 1 then -3 else 3
		local part = newPart(`P0Edge{index}`, Vector3.new(5, 2, 4), Vector3.new(x, height - 1, z), parent)
		part.Color = if index == 1 then Color3.fromRGB(29, 151, 152) else Color3.fromRGB(238, 154, 56)
		CollectionService:AddTag(part, "Climbable")
	end
	local t = Config.DevStand.wireThickness
	newGrip("P0Rod", Vector3.new(5, t, t), Vector3.new(-9, 7, z + 2), "Dry", parent)
end

function TestStand.build(): ()
	assert(RunService:IsStudio(), "тестовый стенд собирается только в Studio")
	if workspace:FindFirstChild(Config.DevStand.folderName) then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = Config.DevStand.folderName
	buildGround(folder)
	buildGroundWires(folder)
	buildWall(folder)
	buildGripCourse(folder)
	for _, x in { -8, 8 } do
		local crystal = newPart("Crystal", Vector3.new(2, 2, 2), Vector3.new(x, 5, -17), folder)
		crystal.Shape = Enum.PartType.Ball
		crystal.Material = Enum.Material.Neon
		crystal.Color = Color3.fromRGB(83, 233, 255)
		crystal.CanCollide = false
		CollectionService:AddTag(crystal, "PracticeCrystal")
	end
	for _, height in Config.DevStand.platformHeights do
		if height > 0 then
			buildPlatform(height, folder)
		end
	end
	for _, section in Config.DevStand.sections do
		buildSection(section, folder)
	end
	folder.Parent = workspace
end

return TestStand

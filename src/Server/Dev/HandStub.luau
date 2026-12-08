--!strict
-- Модель руки из сетки FBX, только Studio. Поза одна, поэтому PoseGrip и PoseOpen показывают одну сетку.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config: any = (require :: any)(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local HandStub = {}

local function ensureFolder(name: string, parent: Instance): Instance
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function newPart(name: string, cframe: CFrame, parent: Instance): Part
	local stub = Config.HandStub
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Size = Vector3.new(stub.palmSize.x, stub.palmSize.y, stub.palmSize.z)
	part.CFrame = cframe
	part.Color = Color3.fromRGB(stub.color.r, stub.color.g, stub.color.b)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- SpecialMesh: в отличие от MeshPart.MeshId, его сетку можно задать из кода.
local function buildPose(name: string, parent: Instance): ()
	local stub = Config.HandStub
	local pose = Instance.new("Model")
	pose.Name = name
	local part = newPart("Hand", CFrame.Angles(0, math.rad(stub.mesh.importedRotationY), 0), pose)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = stub.mesh.id
	mesh.Scale = Vector3.one * (stub.displayScale / stub.mesh.importedScale)
	mesh.Parent = part
	pose.Parent = parent
end

local function buildModel(modelName: string, parent: Instance): ()
	local stub = Config.HandStub
	local model = Instance.new("Model")
	model.Name = modelName

	-- Невидимая опорная деталь стоит в центре габаритов сетки.
	local palm = newPart("Palm", CFrame.identity, model)
	palm.Transparency = 1
	model.PrimaryPart = palm

	local point = stub.gripPoint
	local center = stub.mesh.center
	local gripPoint = Instance.new("Attachment")
	gripPoint.Name = "GripPoint"
	gripPoint.Position = Vector3.new(point.x - center.x, point.y - center.y, point.z - center.z) * stub.displayScale
	gripPoint.Parent = palm

	local slot = Instance.new("Attachment")
	slot.Name = "HeldItemSlot"
	slot.Position = Vector3.new(0, 0, -stub.heldItemOffsetZ)
	slot.Parent = palm

	buildPose("PoseGrip", model)
	buildPose("PoseOpen", model)
	model.Parent = parent
end

function HandStub.build(): ()
	assert(RunService:IsStudio(), "модель руки собирается только в Studio")
	local hands = ensureFolder("Hands", ensureFolder("Assets", ReplicatedStorage))
	for _, def in Config.HandDefs do
		if hands:FindFirstChild(def.ModelName) == nil then
			buildModel(def.ModelName, hands)
		end
	end
end

return HandStub

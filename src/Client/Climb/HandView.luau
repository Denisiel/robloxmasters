--!strict
-- Модель руки: не часть персонажа, появляется в точке хвата и исчезает при откреплении.
-- Модель хранит стамину в атрибутах. При USE_SPRITE_HANDS она в мир не попадает, руки рисует SpriteHands.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared_ = ReplicatedStorage:WaitForChild("Shared")
local Config: any = (require :: any)(shared_:WaitForChild("Config"))
local SpriteConfig: any = (require :: any)(shared_:WaitForChild("SpriteConfig"))

local FOLDER_NAME = "ClimbHands"
local ALMOST_VERTICAL = 0.99

local HandView = {}
HandView.__index = HandView

local function handsFolder(): Instance
	local existing = workspace:FindFirstChild(FOLDER_NAME)
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = workspace
	return folder
end

local function setPoseVisible(pose: Instance, visible: boolean): ()
	for _, item in pose:GetDescendants() do
		if item:IsA("BasePart") then
			item.Transparency = if visible then 0 else 1
		end
	end
end

-- side: -1 левая рука, 1 правая.
function HandView.new(defId: string, side: number): any
	local def = Config.HandDefs[defId]
	local assets = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Hands")
	local model = assets:WaitForChild(def.ModelName):Clone() :: Model
	model:SetAttribute("MaxStamina", def.MaxStamina)
	model:SetAttribute("Stamina", def.MaxStamina)
	model:SetAttribute("DrainPerSecond", def.DrainPerSecond)
	model:SetAttribute("RegenPerSecond", def.RegenPerSecond)
	model:SetAttribute("RegenDelay", def.RegenDelay)

	local palm = model.PrimaryPart :: BasePart
	local self = setmetatable({
		def = def,
		model = model,
		palm = palm,
		side = side,
		gripPoint = palm:WaitForChild("GripPoint") :: Attachment,
		slot = palm:WaitForChild("HeldItemSlot") :: Attachment,
		poseGrip = model:WaitForChild("PoseGrip"),
		poseOpen = model:WaitForChild("PoseOpen"),
		gripping = false,
		heldItem = nil :: Model?,
	}, HandView)
	self:_refresh()
	return self
end

function HandView:_showsFreeHand(): boolean
	return not self.gripping and (self.heldItem ~= nil or Config.Debug.ShowFreeHand)
end

function HandView:_refresh(): ()
	local visible = not SpriteConfig.USE_SPRITE_HANDS and (self.gripping or self:_showsFreeHand())
	setPoseVisible(self.poseGrip, self.gripping)
	setPoseVisible(self.poseOpen, not self.gripping)
	self.model.Parent = if visible then handsFolder() else nil
	local item = self.heldItem
	if item then
		item.Parent = if self:_showsFreeHand() then self.model else nil
	end
end

-- Рука закреплена: ладонь смотрит на поверхность, GripPoint стоит в точке хвата.
function HandView:ShowGrip(point: Vector3, normal: Vector3): ()
	local up = if math.abs(normal.Y) > ALMOST_VERTICAL then Vector3.xAxis else Vector3.yAxis
	local placed = CFrame.lookAt(point, point - normal, up)
	self.gripping = true
	self:_refresh()
	self.model:PivotTo(placed * self.gripPoint.CFrame:Inverse())
end

function HandView:Release(): ()
	self.gripping = false
	self:_refresh()
end

-- Предмет в свободной руке: с предметом рука видна, без него скрыта.
function HandView:SetHeldItem(item: Model?): ()
	local previous = self.heldItem
	if previous and previous ~= item then
		previous.Parent = nil
	end
	self.heldItem = item
	self:_refresh()
end

-- Свободная рука следует за камерой, если она сейчас показана.
function HandView:UpdateFree(cameraFrame: CFrame): ()
	if not self:_showsFreeHand() then
		return
	end
	local offset = Config.Hang.freeHandOffset
	self.model:PivotTo(cameraFrame * CFrame.new(self.side * offset.x, offset.y, offset.z))
	local item = self.heldItem
	if item then
		item:PivotTo(self.slot.WorldCFrame)
	end
end

function HandView:GetStamina(): number
	return self.model:GetAttribute("Stamina") :: number
end

function HandView:SetStamina(value: number): ()
	self.model:SetAttribute("Stamina", value)
end

function HandView:ResetStamina(): ()
	self:SetStamina(self.model:GetAttribute("MaxStamina") :: number)
end

-- Значения из атрибутов модели: их читает расчёт стамины.
function HandView:StaminaParams(): any
	local model = self.model
	return {
		MaxStamina = model:GetAttribute("MaxStamina"),
		DrainPerSecond = model:GetAttribute("DrainPerSecond"),
		RegenPerSecond = model:GetAttribute("RegenPerSecond"),
		RegenDelay = model:GetAttribute("RegenDelay"),
	}
end

return HandView

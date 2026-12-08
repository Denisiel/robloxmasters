--!strict
-- Руки-спрайты: свободные на экране (ImageLabel), закреплённые в мире (BillboardGui), см. docs/climbing.md.
-- Состояние рук сюда приходит от ClimbController каждый кадр, своего состояния хвата здесь нет.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared_ = ReplicatedStorage:WaitForChild("Shared")
local SpriteConfig: any = (require :: any)(shared_:WaitForChild("SpriteConfig"))
local HandStamina: any = (require :: any)(shared_:WaitForChild("Climb"):WaitForChild("HandStamina"))
local SpriteRules: any = (require :: any)(shared_:WaitForChild("Climb"):WaitForChild("SpriteRules"))

local CameraController = require(script.Parent.Parent:WaitForChild("CameraController"))

local FOLDER_NAME = "ClimbHandSprites"

export type HandState = {
	side: string, -- "Left" или "Right"
	gripping: boolean,
	waiting: boolean,
	point: Vector3,
	normal: Vector3,
	fraction: number, -- доля стамины от 0 до 1
}

local SpriteHands = {}
SpriteHands.__index = SpriteHands

local function imageId(number: number, side: string): string
	return SpriteConfig.images[`Hand{number}_{side}`]
end

local function redColor(): Color3
	local color = SpriteConfig.redColor
	return Color3.fromRGB(color.r, color.g, color.b)
end

-- Спрайт с покраснением: второй ImageLabel с тем же изображением поверх, красный ложится по форме руки.
local function newSprite(name: string, parent: Instance): (ImageLabel, ImageLabel)
	local base = Instance.new("ImageLabel")
	base.Name = name
	base.BackgroundTransparency = 1
	base.ResampleMode = Enum.ResamplerMode.Default
	base.Size = UDim2.fromScale(1, 1)
	local red = Instance.new("ImageLabel")
	red.Name = "Red"
	red.BackgroundTransparency = 1
	red.ResampleMode = Enum.ResamplerMode.Default
	red.Size = UDim2.fromScale(1, 1)
	red.ImageColor3 = redColor()
	red.ImageTransparency = 1
	red.ZIndex = 2
	red.Parent = base
	base.Parent = parent
	return base, red
end

local function setImage(base: ImageLabel, red: ImageLabel, image: string): ()
	base.Image = image
	red.Image = image
end

local function setRed(red: ImageLabel, fraction: number): ()
	red.ImageTransparency = HandStamina.redTransparency(fraction, SpriteConfig.MAX_RED_OPACITY)
end

local function worldFolder(): Instance
	local existing = workspace:FindFirstChild(FOLDER_NAME)
	if existing then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = workspace
	return folder
end

-- Невидимая опорная деталь в точке хвата и BillboardGui на ней. Под ним слоты под спрайты рук.
local function newBillboard(name: string): (Part, BillboardGui)
	local size = SpriteConfig.anchorPartSize
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(size, size, size)
	local gui = Instance.new("BillboardGui")
	gui.Adornee = part
	-- Решение владельца 2026-11-06: рука рисуется поверх геометрии, стены её не обрезают.
	-- Видна, когда точка хвата в поле зрения, в том числе сквозь препятствия.
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Parent = part
	return part, gui
end

local function worldSize(number: number, widthScale: number): UDim2
	local pixels = SpriteConfig.pixelSizes[`Hand{number}`]
	local height = SpriteConfig.worldHeight
	return UDim2.fromScale(height * pixels.x / pixels.y * widthScale, height)
end

function SpriteHands.new(): any
	local player = Players.LocalPlayer :: Player
	local gui = Instance.new("ScreenGui")
	gui.Name = "SpriteHands"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true

	local screen: { [string]: any } = {}
	local world: { [string]: any } = {}
	for _, side in { "Left", "Right" } do
		local base, red = newSprite(`Screen{side}`, gui)
		base.AnchorPoint = Vector2.new(0.5, 1)
		-- Точка расширения: сюда позже ляжет предмет в свободной руке.
		local itemSlot = Instance.new("Frame")
		itemSlot.Name = "ItemSlot"
		itemSlot.BackgroundTransparency = 1
		itemSlot.Size = UDim2.fromScale(1, 1)
		itemSlot.ZIndex = 3
		itemSlot.Parent = base
		screen[side] = { base = base, red = red, number = 0, itemSlot = itemSlot }

		local part, billboard = newBillboard(`Grip{side}`)
		billboard.Size = worldSize(11, 1)
		local worldBase, worldRed = newSprite("Hand", billboard)
		setImage(worldBase, worldRed, imageId(11, side))
		world[side] = { part = part, base = worldBase, red = worldRed }
	end

	-- Хват в одну точку: один BillboardGui, левая рука поверх правой, обе разведены вокруг середины.
	local mergedPart, mergedGui = newBillboard("GripMerged")
	local spread = SpriteConfig.mergeSpreadFraction
	mergedGui.Size = worldSize(11, 1 + spread)
	local merged: { [string]: any } = {}
	for _, side in { "Right", "Left" } do
		local base, red = newSprite(side, mergedGui)
		base.Size = UDim2.fromScale(1 / (1 + spread), 1)
		base.Position = if side == "Left" then UDim2.fromScale(0, 0) else UDim2.fromScale(spread / (1 + spread), 0)
		base.ZIndex = if side == "Left" then 3 else 1
		red.ZIndex = base.ZIndex + 1
		setImage(base, red, imageId(11, side))
		merged[side] = { base = base, red = red }
	end

	gui.Parent = player:WaitForChild("PlayerGui")
	local self = setmetatable({
		gui = gui,
		screen = screen,
		world = world,
		mergedPart = mergedPart,
		merged = merged,
		heldItems = {} :: { [string]: Instance? },
		viewport = Vector2.zero,
	}, SpriteHands)
	return self
end

-- Предметы в руках появятся позже: здесь только запоминается, что лежит в руке.
function SpriteHands:SetHeldItem(side: string, item: Instance?): ()
	self.heldItems[side] = item
end

function SpriteHands:_layoutScreen(viewport: Vector2): ()
	self.viewport = viewport
	local base9 = SpriteConfig.pixelSizes.Hand9
	-- Целый масштаб: каждый пиксель спрайта занимает одинаковое целое число пикселей экрана.
	local scale = math.max(1, math.floor(viewport.Y * SpriteConfig.screenHeightFraction / base9.y))
	self.pixelScale = scale
	for side, entry in self.screen do
		local centerX = if side == "Left" then SpriteConfig.screenCenterX.left else SpriteConfig.screenCenterX.right
		entry.centerX = math.floor(viewport.X * centerX)
		entry.number = 0
	end
end

function SpriteHands:_setScreenSprite(side: string, number: number): ()
	local entry = self.screen[side]
	if entry.number == number then
		return
	end
	entry.number = number
	local pixels = SpriteConfig.pixelSizes[`Hand{number}`]
	local width = pixels.x * self.pixelScale
	local height = pixels.y * self.pixelScale
	entry.base.Size = UDim2.fromOffset(width, height)
	entry.restPosition = UDim2.new(0, entry.centerX, 1, math.floor(height * SpriteConfig.screenSinkFraction))
	entry.base.Position = entry.restPosition
	setImage(entry.base, entry.red, imageId(number, side))
end

local function placeWorld(part: Part, point: Vector3, normal: Vector3): ()
	part.CFrame = CFrame.new(point + normal * SpriteConfig.worldSurfaceOffset)
	part.Parent = worldFolder()
end

-- Раскрытая ладонь только у свободной руки с зажатой кнопкой хвата.
function SpriteHands:Update(hands: { HandState }): ()
	local camera = workspace.CurrentCamera
	if camera and camera.ViewportSize ~= self.viewport then
		self:_layoutScreen(camera.ViewportSize)
	end

	local held: { HandState } = {}
	for _, hand in hands do
		local entry = self.screen[hand.side]
		entry.base.Visible = not hand.gripping
		if not hand.gripping then
			self:_setScreenSprite(hand.side, SpriteRules.freeSprite(hand.waiting))
			local offset = if hand.waiting then Vector2.zero else CameraController.getHandOffset(hand.side)
			entry.base.Position = entry.restPosition + UDim2.fromOffset(offset.X, offset.Y)
			setRed(entry.red, hand.fraction)
		else
			table.insert(held, hand)
		end
	end

	local mergedShown = #held == 2
		and SpriteRules.shouldMerge(
			vector.create(held[1].point.X, held[1].point.Y, held[1].point.Z),
			vector.create(held[2].point.X, held[2].point.Y, held[2].point.Z),
			SpriteConfig.MERGE_MAX_DISTANCE
		)
	if mergedShown then
		local middle = (held[1].point + held[2].point) / 2
		local normal = held[1].normal + held[2].normal
		-- Встречные нормали гасят друг друга: тогда берётся нормаль первой руки.
		placeWorld(self.mergedPart, middle, if normal.Magnitude > 1e-6 then normal.Unit else held[1].normal)
		for _, hand in held do
			setRed(self.merged[hand.side].red, hand.fraction)
		end
	else
		self.mergedPart.Parent = nil
	end

	for _, hand in hands do
		local entry = self.world[hand.side]
		if hand.gripping and not mergedShown then
			placeWorld(entry.part, hand.point, hand.normal)
			setRed(entry.red, hand.fraction)
		else
			entry.part.Parent = nil
		end
	end
end

return SpriteHands

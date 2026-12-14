--!strict
-- Небольшие локальные модели для ViewportFrame. Шаблоны создаются один раз на тип.
local Models = {}
local templates: { [string]: Model } = {}
local v = Vector3.new
local cf = CFrame.new
local rot = CFrame.Angles
local rgb = Color3.fromRGB
local brass = rgb(219, 153, 66)
local rim = rgb(255, 215, 132)
local steel = rgb(83, 83, 86)
local black = rgb(34, 30, 31)
local ivory = rgb(249, 231, 186)
local tau = math.pi * 2
local function build(k: string): Model
	local m = Instance.new("Model")
	m.Name = k
	local function piece(size: Vector3, c: CFrame, color: Color3, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Size = size
		p.CFrame = c
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Shape = shape or Enum.PartType.Block
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	local function disk(z: number, d: number, h: number, color: Color3)
		return piece(v(h, d, d), cf(0, 0, z) * rot(0, math.pi / 2, 0), color, Enum.PartType.Cylinder)
	end
	local function band(y: number, d: number, h: number, color: Color3)
		return piece(v(h, d, d), cf(0, y, 0) * rot(0, 0, math.pi / 2), color, Enum.PartType.Cylinder)
	end
	local function loop(c: CFrame, r: number, t: number, color: Color3, n: number)
		for j = 1, n do
			local a = tau * j / n
			piece(v(2 * (r + t / 2) * math.tan(math.pi / n), t, t), c * rot(0, 0, a) * cf(0, r, 0), color)
		end
	end
	if k == "lamp" then
		loop(cf(0, 1.36, 0), 0.38, 0.105, brass, 12)
		band(0, 1.15, 1.72, rgb(255, 168, 50)).Material = Enum.Material.Neon
		band(-1, 1.76, 0.28, steel)
		band(-0.79, 1.62, 0.16, brass)
		band(0.83, 1.8, 0.18, brass)
		band(1, 1.36, 0.2, steel)
		band(1.14, 0.86, 0.12, rim)
		for i = 0, 3 do
			local c = rot(0, i * math.pi / 2 + 0.78, 0) * cf(0.75, 0, 0)
			piece(v(0.14, 1.7, 0.14), c, steel)
		end
		piece(v(0.13, 1.21, 0.06), cf(-0.19, 0, 0.57), ivory)
		band(-1.16, 1.43, 0.09, rim)
	elseif k == "rope" then
		for i = -2, 2 do
			loop(cf(0, 0, i * 0.235), 1, 0.235, if i % 2 == 0 then rgb(194, 115, 49) else rgb(234, 167, 84), 16)
		end
		for i = -1, 1 do
			piece(v(0.23, 2.52, 1.39), cf(i * 0.22, 0, 0) * rot(0, 0, -0.08), if i == 0 then brass else ivory)
		end
		piece(v(0.21, 1.24, 0.23), cf(0.96, -0.73, 0.45) * rot(0, 0, 0.44), brass)
	elseif k == "compass" then
		loop(cf(0, 1.26, 0), 0.22, 0.11, brass, 10)
		disk(0, 2.4, 0.48, brass)
		disk(0.24, 2.22, 0.10, rim)
		disk(0.31, 2, 0.07, rgb(28, 51, 54))
		for j = 1, 16 do
			local a = tau * j / 16
			piece(v(0.06, if j % 4 == 0 then 0.26 else 0.13, 0.05), rot(0, 0, a) * cf(0, 0.82, 0.37), ivory)
		end
		for _, i in { -1, 1 } do
			local c = if i == 1 then rgb(237, 66, 34) else ivory
			piece(v(0.25, 0.79, 0.09), cf(0, i * 0.39, 0.43), c)
			piece(v(0.16, 0.18, 0.1), cf(0, i * 0.78, 0.43) * rot(0, 0, 0.78), c)
		end
		disk(0.52, 0.3, 0.14, rim)
	elseif k == "ore" then
		for i = -1, 1 do
			local c = cf(i * 0.62, -math.abs(i) * 0.27, if i == 0 then 0.25 else -0.15) * rot(0.17 * i, 0.5, -i * 0.57)
			local h = if i == 0 then 1.99 else 1.42
			piece(v(0.83, h, 0.83), c, if i == 0 then rgb(255, 149, 20) else rgb(215, 92, 22))
			piece(v(0.58, 0.58, 0.58), c * cf(0, h / 2, 0) * rot(0.78, 0, 0.78), rim)
			piece(v(0.14, h * 0.58, 0.07), c * cf(-0.22, 0.12, 0.43), rim)
		end
	elseif k == "gear" then
		loop(cf(), 0.82, 0.38, brass, 16)
		loop(cf(0, 0, 0.19), 0.68, 0.14, rim, 16)
		for j = 1, 10 do
			piece(v(0.41, 0.49, 0.42), rot(0, 0, tau * j / 10) * cf(0, 1.09, 0), steel)
		end
	elseif k == "food" then
		band(0, 1.86, 2.32, rgb(167, 67, 33))
		for _, i in { -1, 1 } do
			band(i * 1.14, 2, 0.15, steel)
			band(i * 0.79, 1.89, 0.1, rim)
		end
		band(1.24, 1.7, 0.06, brass)
		band(0, 1.88, 1.12, ivory)
		piece(v(0.61, 0.61, 0.09), cf(0, 0, 0.96) * rot(0, 0, 0.78), rgb(155, 57, 25))
	elseif k == "sun" or k == "moon" then
		loop(cf(0, 0, 0), 1.25, 0.18, brass, 18)
		piece(v(1.42, 1.42, 1.42), rot(0.62, 0.75, 0), if k == "sun" then rgb(255, 157, 48) else rgb(119, 204, 255))
	elseif k == "key" then
		loop(cf(-1.05, 0, 0), 0.57, 0.23, brass, 12)
		piece(v(2.24, 0.26, 0.27), cf(0.56, 0, 0), rim)
		for _, x in { 1.02, 1.54 } do
			piece(v(0.26, 0.64, 0.27), cf(x, -0.25, 0), brass)
		end
		piece(v(0.19, 0.54, 0.42), cf(-0.32, 0, 0), brass)
	else
		-- Неопознанная находка остаётся силуэтом.
		piece(v(1.5, 1.5, 1.5), rot(0.62, 0.75, 0), rgb(15, 13, 16))
	end
	return m
end

local library = game:GetService("ReplicatedStorage")
local tags = game:GetService("CollectionService")
local function imported(source: Instance): Model?
	if not (source:IsA("Model") or source:IsA("BasePart")) or not source.Archivable then
		return nil
	end
	local copy = source:Clone()
	local model: Model
	if copy:IsA("Model") then
		model = copy
	else
		model = Instance.new("Model")
		copy.Parent = model
	end
	for _, tag in model:GetTags() do
		model:RemoveTag(tag)
	end
	local count = 0
	for _, o in model:GetDescendants() do
		if not o:IsDescendantOf(model) then
			continue
		end
		for _, tag in o:GetTags() do
			o:RemoveTag(tag)
		end
		if o:IsA("BasePart") then
			count += 1
			o.Anchored = true
			o.CanCollide = false
			o.CanQuery = false
			o.CanTouch = false
			o.CastShadow = false
		elseif
			not (
				o:IsA("Folder")
				or o:IsA("Model")
				or o:IsA("DataModelMesh")
				or o:IsA("SurfaceAppearance")
				or o:IsA("Decal")
				or o:IsA("Bone")
				or o:IsA("Attachment")
			)
		then
			o:Destroy()
		end
	end
	if count == 0 then
		model:Destroy()
		return nil
	end
	local bounds, size = model:GetBoundingBox()
	local longest = math.max(size.X, size.Y, size.Z)
	if not (longest > 0 and longest < math.huge) then
		model:Destroy()
		return nil
	end
	model:PivotTo(CFrame.new(-bounds.Position) * model:GetPivot())
	model:ScaleTo(model:GetScale() * 3 / longest)
	return model
end

local function make(k: string): Model
	local assets = library:FindFirstChild("Assets")
	local items = assets and assets:FindFirstChild("Items")
	local source = items and items:FindFirstChild(k)
	if source then
		local ok, result = pcall(imported, source)
		if ok and result then
			return result
		end
		warn("Не удалось загрузить модель предмета " .. k)
	end
	return build(k)
end
local function clone(k: string): Model
	if not templates[k] then
		templates[k] = make(k)
	end
	return templates[k]:Clone()
end
local function decorate(o: Instance)
	if not o:IsA("BasePart") or not o:IsDescendantOf(workspace) or o:FindFirstChild("ItemVisual") then
		return
	end
	local k = o:GetAttribute("ItemKey")
	if type(k) ~= "string" then
		return
	end
	local model = clone(k)
	model.Name = "ItemVisual"
	local size = model:GetExtentsSize()
	model:ScaleTo(model:GetScale() * 1.65 / math.max(size.X, size.Y, size.Z))
	local bounds = model:GetBoundingBox()
	local target = o.CFrame * CFrame.Angles(0, 0.38, 0)
	model:PivotTo(target * CFrame.new(-bounds.Position) * model:GetPivot())
	model.Parent = o
	o.LocalTransparencyModifier = 1
end
function Models.start()
	tags:GetInstanceAddedSignal("ExpeditionPickup"):Connect(decorate)
	for _, o in tags:GetTagged("ExpeditionPickup") do
		decorate(o)
	end
end

function Models.draw(parent: Instance, k: string, x: number, y: number, scale: number): ViewportFrame
	local model = clone(k)
	local view = Instance.new("ViewportFrame")
	view.Name = "Item_" .. k
	view.BackgroundTransparency = 1
	view.AnchorPoint = Vector2.new(0.5, 0.5)
	view.Position = UDim2.fromOffset(x, y)
	local size = math.round(scale * 69)
	view.Size = UDim2.fromOffset(size, size)
	view.Ambient = rgb(146, 132, 126)
	view.LightColor = rgb(255, 241, 213)
	view.LightDirection = v(0.65, -1, -0.72)
	model.Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = 24
	local box = model:GetBoundingBox()
	local tilt = if k == "rope" then 0.74 elseif k == "compass" then 0.16 else 0.44
	local roll = if k == "key" then 0.46 elseif k == "compass" then 0 else -0.12
	local facing = rot(0, 0, roll) * rot(-0.34, tilt, 0)
	local radius = 0
	for _, p in model:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		for i = 0, 7 do
			local corner = p.CFrame:PointToWorldSpace(
				p.Size
					* v(if i % 2 == 0 then -0.5 else 0.5, if i % 4 < 2 then -0.5 else 0.5, if i < 4 then -0.5 else 0.5)
			)
			local d = facing:VectorToObjectSpace(corner - box.Position)
			radius = math.max(radius, math.max(math.abs(d.X), math.abs(d.Y)) * 5.04 + d.Z)
		end
	end
	camera.CFrame = cf(box.Position) * facing * cf(0, 0, radius)
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = parent
	return view
end
return Models

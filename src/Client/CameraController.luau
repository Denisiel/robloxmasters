--!strict
-- Камера от первого лица и захват мыши: прицел в центре экрана, см. docs/climbing.md, Р1.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config: any = (require :: any)(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local RENDER_NAME = "BezdushnyeCamera"

local CameraController = {}

local yaw, pitch = 0, 0
local started = false
local crosshairDot: Frame? = nil
local dashStart = -math.huge
local baseFov = 70
local dashLines: {Frame} = {}
local motionPhase = 0
local motionWeight = 0
local runWeight = 0
local handSway = 0
local motionSeed = Random.new():NextNumber(0, 1000)
local handOffsets = { Left = Vector2.zero, Right = Vector2.zero }
local eyeDistance: number? = nil
local eyeCharacter: Model? = nil

local function toColor(value: any): Color3
	return Color3.fromRGB(value.r, value.g, value.b)
end

local function createCrosshair(player: Player): ()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Crosshair"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	local dot = Instance.new("Frame")
	local size = Config.Camera.crosshairSize
	dot.Size = UDim2.fromOffset(size, size)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.BackgroundColor3 = toColor(Config.Camera.crosshairColor)
	dot.BorderSizePixel = 0
	dot.Parent = gui
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = dot
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(29, 21, 19)
	rim.Transparency = 0.25
	rim.Thickness = 1
	rim.Parent = dot
	crosshairDot = dot
	for i = 1, 12 do
		local line = Instance.new("Frame")
		line.Name = "DashLine"
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = Color3.fromRGB(255, 235, 194)
		line.BackgroundTransparency = 1
		line.ZIndex = 10
		line.Parent = gui
		table.insert(dashLines, line)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
end

-- Своё тело не закрывает обзор. Каждый кадр: стандартная камера Roblox сбрасывает это значение.
local function hideBody(character: Model): ()
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			(item :: any).LocalTransparencyModifier = 1
		end
	end
end

local function step(dt: number): ()
	local camera = workspace.CurrentCamera
	local player = Players.LocalPlayer
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or root == nil or not root:IsA("BasePart") then
		return
	end

	local settings = Config.Camera
	local age = os.clock() - dashStart
	local strength = if age < settings.dashEffectDuration then (1 - age / settings.dashEffectDuration)^2 else 0
	if dashStart > -math.huge then
		camera.FieldOfView = baseFov + settings.dashFovBoost * strength
		if strength == 0 then dashStart = -math.huge end
	end
	for i, line in dashLines do
		local a = (i - 1) * math.pi * 2 / #dashLines
		local radius = 0.43 + (1 - strength) * 0.1
		line.Position = UDim2.fromScale(0.5 + math.cos(a) * radius, 0.5 + math.sin(a) * radius)
		line.Size = UDim2.fromOffset(35 + strength * 85, 2)
		line.Rotation = math.deg(math.atan2(math.sin(a) * camera.ViewportSize.Y, math.cos(a) * camera.ViewportSize.X))
		line.BackgroundTransparency = 1 - strength * 0.65
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local cursorFree = Players.LocalPlayer:GetAttribute("RunModal") == true or Players.LocalPlayer:GetAttribute("BagOpen") == true
		or ((Players.LocalPlayer:GetAttribute("HubActive") == true or Players.LocalPlayer:GetAttribute("LootOpen")==true)
			and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)))
	UserInputService.MouseBehavior = if cursorFree then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = cursorFree

	local delta = if cursorFree then Vector2.zero else UserInputService:GetMouseDelta()
	yaw -= delta.X * settings.sensitivity
	pitch = math.clamp(pitch - delta.Y * settings.sensitivity, -settings.pitchLimit, settings.pitchLimit)

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local moving = humanoid and humanoid.Health > 0 and humanoid.FloorMaterial ~= Enum.Material.Air
		and humanoid.MoveDirection.Magnitude > 0.05 and speed > 0.5 and not root.Anchored and strength == 0
	local running = moving and humanoid and humanoid.WalkSpeed > Config.Movement.walkSpeed + 1
	local blend = 1 - math.exp(-10 * dt)
	motionWeight += ((if moving then math.clamp(speed / Config.Movement.walkSpeed, 0, 1) else 0) - motionWeight) * blend
	runWeight += ((if running then 1 else 0) - runWeight) * blend
	local frequency = settings.walkBobFrequency + (settings.runBobFrequency-settings.walkBobFrequency)*runWeight
	motionPhase += dt * frequency * math.pi * 2 * motionWeight
	handSway = math.sin(motionPhase) * (settings.handWalkSway + (settings.handRunSway-settings.handWalkSway)*runWeight) * motionWeight
	local vertical = settings.handWalkVertical + (settings.handRunVertical-settings.handWalkVertical)*runWeight
	local horizontal = settings.handWalkSway + (settings.handRunSway-settings.handWalkSway)*runWeight
	local randomFraction = settings.handRandomFraction
	local follow = 1 - math.exp(-settings.handMotionSmoothing * dt)
	for _, side in {"Left", "Right"} do
		local sign = if side == "Left" then 1 else -1
		local phase = motionPhase + (if side == "Left" then 0 else 0.65)
		local seed = motionSeed + (if side == "Left" then 0 else 29)
		-- Непрерывный шум вместо нового случайного числа каждый кадр.
		local nx = math.clamp(math.noise(motionPhase * 0.22, seed, 0) * 2, -1, 1)
		local ny = math.clamp(math.noise(motionPhase * 0.19, seed, 11) * 2, -1, 1)
		local x = ((1-randomFraction)*math.sin(phase)*sign + randomFraction*nx)*horizontal
		local y = ((1-randomFraction)*math.sin(phase*2+0.4) + randomFraction*ny)*vertical
		local target = Vector2.new(x,y)*motionWeight
		handOffsets[side] = handOffsets[side]:Lerp(target, follow)
	end
	local cameraWeight = if moving then runWeight else 0
	local bobY = math.sin(motionPhase*2) * settings.runCameraBob * cameraWeight
	local roll = math.rad(settings.runCameraRoll) * math.sin(motionPhase) * cameraWeight
	local rotation = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll)
	local offset = Vector3.new(0, settings.eyeHeight + bobY, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.CollisionGroup = root.CollisionGroup
	local hit = workspace:Spherecast(root.Position, settings.cameraCollisionRadius, offset, params)
	local targetDistance = if hit then math.max(0, hit.Distance - 0.05) else offset.Magnitude
	if eyeCharacter ~= character then eyeDistance = targetDistance; eyeCharacter = character end
	local previous = eyeDistance or targetDistance
	eyeDistance = if targetDistance < previous then targetDistance else previous + (targetDistance - previous) * (1 - math.exp(-12 * dt))
	local eye = root.Position + offset.Unit * (eyeDistance :: number)
	camera.CFrame = CFrame.new(eye) * rotation
	hideBody(character)
end

function CameraController.start(): ()
	if started then
		return
	end
	started = true
	createCrosshair(Players.LocalPlayer)
	RunService:BindToRenderStep(
		RENDER_NAME,
		Enum.RenderPriority.Camera.Value + Config.Camera.renderPriorityOffset,
		step
	)
end

-- Цвет точки прицела показывает перезарядку хвата. Значение приходит от таймера контроллера.
function CameraController.setCrosshairCooldown(active: boolean): ()
	local dot = crosshairDot
	if dot then
		dot.BackgroundColor3 =
			toColor(if active then Config.Camera.crosshairCooldownColor else Config.Camera.crosshairColor)
	end
end

-- Прямая установка прицела для плейтеста через MCP, вызывается только из PhysicsProbe.
function CameraController.setAim(newYaw: number, newPitch: number): ()
	yaw = newYaw
	pitch = math.clamp(newPitch, -Config.Camera.pitchLimit, Config.Camera.pitchLimit)
end

-- Луч прицела из центра экрана: начало и единичное направление.
function CameraController.aimRay(): (Vector3, Vector3)
	local camera = workspace.CurrentCamera
	return camera.CFrame.Position, camera.CFrame.LookVector
end

function CameraController.dashEffect(): ()
 if dashStart == -math.huge then baseFov = workspace.CurrentCamera.FieldOfView end
 dashStart = os.clock()
end
function CameraController.clearDashEffect(): ()
 if dashStart > -math.huge then workspace.CurrentCamera.FieldOfView = baseFov end
 dashStart = -math.huge
 for _, line in dashLines do line.BackgroundTransparency = 1 end
end
function CameraController.getHandSway(): number
 return handSway
end
function CameraController.getHandOffset(side: string): Vector2
 return handOffsets[side] or Vector2.zero
end
return CameraController

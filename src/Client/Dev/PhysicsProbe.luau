--!strict
-- Проба физики T7: два хвата, подтягивание, маятник. Только клиент и только Studio, стамины и сервера нет.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local shared_ = ReplicatedStorage:WaitForChild("Shared")
local climbFolder = shared_:WaitForChild("Climb")
local Config: any = (require :: any)(shared_:WaitForChild("Config"))
local GripMath: any = (require :: any)(climbFolder:WaitForChild("GripMath"))
local GripRegistry: any = (require :: any)(climbFolder:WaitForChild("GripRegistry"))
local HandMachine: any = (require :: any)(climbFolder:WaitForChild("HandMachine"))
local CameraController: any = (require :: any)(
	((script.Parent :: Instance).Parent :: Instance):WaitForChild("CameraController")
)

type Link = {
	gripAttachment: Attachment,
	rope: RopeConstraint,
	point: Vector3,
}

type Rig = {
	character: Model,
	root: BasePart,
	humanoid: Humanoid,
	shoulders: { [string]: Attachment },
	align: AlignOrientation,
	force: VectorForce,
}

local PhysicsProbe = {}

local climb = Config.Climb
local hands: any = HandMachine.newHands(Config)
local links: { [string]: Link? } = {}
local pending: { [string]: any } = {}
local rig: Rig? = nil
local lastGrabbed: string? = nil
local wasHanging = false
local label: TextLabel

local function toVector(value: Vector3): vector
	return vector.create(value.X, value.Y, value.Z)
end

local function toVector3(value: vector): Vector3
	return Vector3.new(value.x, value.y, value.z)
end

local function otherHand(id: string): string
	return if id == "L" then "R" else "L"
end

local function dropLink(id: string): ()
	local link = links[id]
	if link then
		link.rope:Destroy()
		link.gripAttachment:Destroy()
		links[id] = nil
	end
	pending[id] = nil
	if lastGrabbed == id then
		lastGrabbed = if links[otherHand(id)] then otherHand(id) else nil
	end
end

local function resetHands(): ()
	dropLink("L")
	dropLink("R")
	hands = HandMachine.newHands(Config)
	wasHanging = false
end

local function raycastParams(character: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	return params
end

local function isStanding(current: Rig): boolean
	local probe = current.humanoid.HipHeight + current.root.Size.Y / 2 + climb.groundProbeExtra
	return workspace:Raycast(current.root.Position, Vector3.new(0, -probe, 0), raycastParams(current.character)) ~= nil
end

local function findTarget(current: Rig, id: string): any
	local shoulder = current.shoulders[id].WorldPosition
	local origin, direction = CameraController.aimRay()
	local candidates = GripRegistry.query(shoulder, climb.reach + climb.gridRadiusExtra)
	local other = links[otherHand(id)]
	local params = raycastParams(current.character)
	return GripMath.selectTarget(
		candidates,
		toVector(origin),
		toVector(direction),
		toVector(shoulder),
		Config,
		function(_candidate: any, point: vector): boolean
			-- Препятствием считается всё, кроме деталей Grip (docs/climbing.md, раздел 6).
			local towards = toVector3(point) - shoulder
			local excluded: { Instance } = { current.character }
			for _ = 1, Config.Camera.losRetries do
				params.FilterDescendantsInstances = excluded
				local hit = workspace:Raycast(shoulder, towards, params)
				if hit == nil then
					return true
				end
				if not hit.Instance:HasTag("Grip") then
					return false
				end
				table.insert(excluded, hit.Instance)
			end
			return false
		end,
		if other then toVector(other.point) else nil
	)
end

local function beginGrab(id: string, target: any): ()
	local part: BasePart = target.id
	local surface = part:GetAttribute("SurfaceType")
	if hands[id].searching then
		HandMachine.searchFound(hands[id], surface, os.clock())
	else
		HandMachine.press(hands[id], true, surface, os.clock())
	end
	pending[id] = target
end

local function createLink(current: Rig, id: string, target: any): ()
	local part: BasePart = target.id
	local point = toVector3(target.point)
	local attachment = Instance.new("Attachment")
	attachment.Name = `Hand{id}`
	-- Сначала родитель: без него WorldPosition записывается как локальное смещение от детали.
	attachment.Parent = part
	attachment.WorldPosition = point

	local shoulder = current.shoulders[id]
	local rope = Instance.new("RopeConstraint")
	rope.Attachment0 = shoulder
	rope.Attachment1 = attachment
	rope.Length = math.max((shoulder.WorldPosition - point).Magnitude, climb.restLength)
	rope.Visible = false
	rope.Parent = current.root

	links[id] = { gripAttachment = attachment, rope = rope, point = point }
	lastGrabbed = id
end

local function onHandInput(id: string, state: Enum.UserInputState): Enum.ContextActionResult
	local current = rig
	if current == nil then
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin then
		local target = findTarget(current, id)
		if target then
			beginGrab(id, target)
		else
			HandMachine.press(hands[id], false, nil, os.clock())
		end
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		HandMachine.release(hands[id])
		dropLink(id)
	end
	return Enum.ContextActionResult.Sink
end

local function updateRopes(dt: number): ()
	local careful = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
	local speed = if careful then climb.pullSpeedCareful else climb.pullSpeedNormal
	for id, link in links do
		if link then
			if id == lastGrabbed then
				link.rope.Length = math.max(link.rope.Length - speed * dt, climb.restLength)
			else
				-- Длина отдаётся постепенно: мгновенная слабина роняет тело и дёргает новую верёвку.
				link.rope.Length = math.min(link.rope.Length + speed * dt, climb.reach)
			end
		end
	end
end

local function swingDirection(): Vector3
	local camera = workspace.CurrentCamera
	local forward = camera.CFrame.LookVector
	local flat = Vector3.new(forward.X, 0, forward.Z)
	if flat.Magnitude > 0 then
		flat = flat.Unit
	end
	local right = camera.CFrame.RightVector
	local direction = Vector3.zero
	if UserInputService:IsKeyDown(Enum.KeyCode.W) then
		direction += flat
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.S) then
		direction -= flat
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) then
		direction += right
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.A) then
		direction -= right
	end
	return if direction.Magnitude > 0 then direction.Unit else direction
end

local function updateBody(current: Rig, dt: number): ()
	local held = HandMachine.heldCount(hands)
	local standing = isStanding(current)
	local hanging = held > 0 and not standing

	if hanging and not wasHanging then
		current.humanoid.AutoRotate = false
		current.humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	elseif wasHanging and not hanging then
		current.humanoid.AutoRotate = true
		current.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	wasHanging = hanging

	current.align.Enabled = hanging
	current.force.Enabled = hanging
	if not hanging then
		return
	end

	local forward = workspace.CurrentCamera.CFrame.LookVector
	local flat = Vector3.new(forward.X, 0, forward.Z)
	if flat.Magnitude > 0 then
		current.align.CFrame = CFrame.lookAt(Vector3.zero, flat)
	end
	current.force.Force = swingDirection() * climb.swingForce * current.root.AssemblyMass

	local damp = if held == 1 then climb.swingDampOne else climb.swingDampTwo
	current.root.AssemblyLinearVelocity *= math.max(1 - damp * dt, 0)
end

local function step(dt: number): ()
	local current = rig
	if current == nil or current.humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	for _, id in { "L", "R" } do
		local hand = hands[id]
		HandMachine.update(hand, now, Config)
		if hand.state == "Free" and hand.searching then
			local target = findTarget(current, id)
			if target then
				beginGrab(id, target)
			end
		end
		if hand.state == "Reaching" and HandMachine.reachFinished(hand, 0, now, Config) then
			createLink(current, id, pending[id])
			pending[id] = nil
		end
	end
	updateRopes(dt)
	updateBody(current, dt)

	local velocity = current.root.AssemblyLinearVelocity
	label.Text =
		`L {hands.L.state}  R {hands.R.state}\nскорость {math.round(velocity.Magnitude)}  высота {math.round(
			current.root.Position.Y
		)}\nстоит {isStanding(current)}`
end

local function bindCharacter(character: Model): ()
	resetHands()
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid

	local shoulders: { [string]: Attachment } = {}
	local sides: { [string]: number } = { L = -1, R = 1 }
	for id, side in sides do
		local attachment = Instance.new("Attachment")
		attachment.Name = `Shoulder{id}`
		attachment.Position = Vector3.new(side * climb.shoulderOffsetX, climb.shoulderOffsetY, 0)
		attachment.Parent = root
		shoulders[id] = attachment
	end

	local center = Instance.new("Attachment")
	center.Name = "ClimbCenter"
	center.Parent = root

	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = center
	align.MaxTorque = climb.alignMaxTorque
	align.Responsiveness = climb.alignResponsiveness
	align.Enabled = false
	align.Parent = root

	local force = Instance.new("VectorForce")
	force.Attachment0 = center
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Enabled = false
	force.Parent = root

	rig = {
		character = character,
		root = root,
		humanoid = humanoid,
		shoulders = shoulders,
		align = align,
		force = force,
	}
end

local function createDebugUi(player: Player): ()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PhysicsProbeDebug"
	gui.ResetOnSpawn = false
	label = Instance.new("TextLabel")
	local camera = Config.Camera
	label.Size = UDim2.fromOffset(camera.debugPanelWidth, camera.debugPanelHeight)
	label.Position = UDim2.fromOffset(camera.debugPanelMargin, camera.debugPanelMargin)
	label.BackgroundTransparency = 0.4
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = Color3.new(1, 1, 1)
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")
end

function PhysicsProbe.start(): ()
	assert(RunService:IsStudio(), "проба физики работает только в Studio")
	local player = Players.LocalPlayer
	GripRegistry.start()
	CameraController.start()
	createDebugUi(player)

	ContextActionService:BindActionAtPriority("ProbeHandL", function(_, state)
		return onHandInput("L", state)
	end, false, Enum.ContextActionPriority.High.Value, Enum.UserInputType.MouseButton1)
	ContextActionService:BindActionAtPriority("ProbeHandR", function(_, state)
		return onHandInput("R", state)
	end, false, Enum.ContextActionPriority.High.Value, Enum.UserInputType.MouseButton2)

	player.CharacterAdded:Connect(bindCharacter)
	if player.Character then
		bindCharacter(player.Character)
	end
	RunService.PreSimulation:Connect(step)

	-- Для плейтеста через MCP. У execute_luau свой _G, поэтому команды идут через BindableFunction.
	local commands: { [string]: (...any) -> any } = {
		press = function(id: string)
			onHandInput(id, Enum.UserInputState.Begin)
			return nil
		end,
		release = function(id: string)
			onHandInput(id, Enum.UserInputState.End)
			return nil
		end,
		aim = function(yaw: number, pitch: number)
			CameraController.setAim(yaw, pitch)
			return nil
		end,
		state = function()
			local lengths: { [string]: number } = {}
			for id, link in links do
				if link then
					lengths[id] = link.rope.Length
				end
			end
			return { L = hands.L.state, R = hands.R.state, wasHanging = wasHanging, lengths = lengths }
		end,
	}
	local api = Instance.new("BindableFunction")
	api.Name = "ClimbProbeApi"
	api.OnInvoke = function(command: string, ...: any): any
		return commands[command](...)
	end
	api.Parent = player:WaitForChild("PlayerScripts")
end

return PhysicsProbe

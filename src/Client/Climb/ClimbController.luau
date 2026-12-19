--!strict
-- Лазание: состояния рук и позиция тела. Без физической раскачки, см. docs/climbing.md.
-- TODO(server): стамина и хват решаются на клиенте только в прототипе, позже их проверяет сервер.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local shared_ = ReplicatedStorage:WaitForChild("Shared")
local climbFolder = shared_:WaitForChild("Climb")
local Config: any = (require :: any)(shared_:WaitForChild("Config"))
local SpriteConfig: any = (require :: any)(shared_:WaitForChild("SpriteConfig"))
local GripRules: any = (require :: any)(climbFolder:WaitForChild("GripRules"))
local HandStamina: any = (require :: any)(climbFolder:WaitForChild("HandStamina"))
local HangPose: any = (require :: any)(climbFolder:WaitForChild("HangPose"))
local LeanInput: any = (require :: any)(climbFolder:WaitForChild("LeanInput"))
local SpriteRules: any = (require :: any)(climbFolder:WaitForChild("SpriteRules"))
local CameraController: any = (require :: any)(
	((script.Parent :: Instance).Parent :: Instance):WaitForChild("CameraController")
)
local HandView: any = (require :: any)((script.Parent :: Instance):WaitForChild("HandView"))
local SpriteHands: any = (require :: any)((script.Parent :: Instance):WaitForChild("SpriteHands"))

local EdgeGrip: any = (require :: any)(climbFolder:WaitForChild("EdgeGrip"))

local Collision = require(script.Parent:WaitForChild("Collision"))

local Bindings = require(script.Parent.Parent:WaitForChild("InputBindings"))

local CLIMBABLE_TAG = "Climbable"
local Hud = require(script.Parent.Parent:WaitForChild("PrototypeHud"))
local Inventory = require(script.Parent.Parent:WaitForChild("InventoryView"))
local action = ReplicatedStorage:WaitForChild("ClimbRemotes"):WaitForChild("PrototypeAction") :: RemoteEvent
local mantle: any = nil
local LEAN_KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.W] = "W",
	[Enum.KeyCode.A] = "A",
	[Enum.KeyCode.S] = "S",
	[Enum.KeyCode.D] = "D",
}

type Hand = {
	id: string,
	side: string,
	state: string,
	pressed: boolean,
	point: Vector3,
	normal: Vector3,
	gripOrder: number,
	freeTime: number,
	view: any,
}

type Rig = {
	character: Model,
	root: BasePart,
	humanoid: Humanoid,
}

local ClimbController = {}

local hands: { Hand } = {}
local leanInput: any = LeanInput.new()
local rig: Rig? = nil
local pose: any = nil
local leanVelocity=vector.zero
local bodyRotation = CFrame.identity
local gripCounter = 0
local lastGripTime: number? = nil
local lastDashTime: number? = nil
local dashUntil = 0
local dashDirection = Vector3.zero
local dashVelocity = Vector3.zero
local controlledRoot: BasePart? = nil
local wasAnchored = false
local function setKinematic(part: BasePart?, enabled: boolean): ()
 if enabled and part then
  if controlledRoot ~= part then
   if controlledRoot then controlledRoot.Anchored = wasAnchored end
   controlledRoot = part; wasAnchored = part.Anchored
  end
  part.Anchored = true
 elseif controlledRoot then
  controlledRoot.Anchored = wasAnchored; controlledRoot = nil
 end
end
local sprites: any = nil
local started = false


local function toVector(value: Vector3): vector
	return vector.create(value.X, value.Y, value.Z)
end

local function toVector3(value: vector): Vector3
	return Vector3.new(value.x, value.y, value.z)
end

local function grippingHands(): { Hand }
	local result: { Hand } = {}
	for _, hand in hands do
		if hand.state == "Gripping" then
			table.insert(result, hand)
		end
	end
	return result
end

local function surfaceNormal(held: { Hand }): vector
	local normals: { vector } = {}
	local latest = held[1]
	for _, hand in held do
		table.insert(normals, toVector(hand.normal))
		if hand.gripOrder > latest.gripOrder then
			latest = hand
		end
	end
	return HangPose.normalOf(normals, toVector(latest.normal))
end

-- Пол не даёт телу уйти под землю, когда хват ниже роста персонажа.
local function liftAboveFloor(current: Rig, target: vector, anchor: vector): vector
	local standHeight = current.humanoid.HipHeight + current.root.Size.Y / 2
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { current.character }
	params.RespectCanCollide = true
	local origin = Vector3.new(target.x, anchor.y, target.z)
	local depth = anchor.y - target.y + standHeight
	local hit = workspace:Raycast(origin, Vector3.new(0, -depth, 0), params)
	if hit and target.y < hit.Position.Y + standHeight then
		return vector.create(target.x, hit.Position.Y + standHeight, target.z)
	end
	return target
end

-- Любая смена якоря: плавно от текущего положения, без телепорта.
local function retargetBody(current: Rig): ()
	local held = grippingHands()
	local points: { vector } = {}
	for _, hand in held do
		table.insert(points, toVector(hand.point))
	end
	local anchor = HangPose.anchorOf(points)
	local target = HangPose.hangTarget(anchor, surfaceNormal(held), Config)
	-- Двумя руками подтягивание быстрее или медленнее в TWO_HAND_PULL_SPEED_MULT раз.
	local speedMult = if #held == 2 then SpriteConfig.TWO_HAND_PULL_SPEED_MULT else 1
	HangPose.retarget(pose, liftAboveFloor(current, target, anchor), Config.Hang.anchorBlendTime / speedMult)
end

local function enterHang(current: Rig): ()
	setKinematic(current.root, true)
	local look = current.root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	bodyRotation = if flat.Magnitude > 0 then CFrame.lookAt(Vector3.zero, flat) else CFrame.identity
	leanVelocity=vector.zero
 pose = HangPose.new(toVector(current.root.Position))
	current.humanoid.AutoRotate = false
	current.humanoid:ChangeState(Enum.HumanoidStateType.Physics)
end

local function exitHang(current: Rig): ()
	setKinematic(current.root, false)
	pose = nil
	current.humanoid.AutoRotate = true
	current.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
end

local function grab(current: Rig, hand: Hand, point: Vector3, normal: Vector3): ()
	-- TODO(server): здесь сервер проверит хват и перезарядку.
	local first = #grippingHands() == 0
	lastGripTime = os.clock()
	gripCounter += 1
	hand.state = "Gripping"
	action:FireServer("Grip", hand.id, point)
	hand.point = point
	hand.normal = normal
	hand.gripOrder = gripCounter
	hand.freeTime = 0
	hand.view:ShowGrip(point, normal)
	current.root.AssemblyLinearVelocity = Vector3.zero
	current.root.AssemblyAngularVelocity = Vector3.zero
	if first then
		enterHang(current)
	end
	retargetBody(current)
end

local function release(current: Rig?, hand: Hand): ()
	if hand.state ~= "Gripping" then
		return
	end
	-- TODO(server): здесь сервер узнает об отпускании.
	hand.state = "Free"
	action:FireServer("Release", hand.id)
	hand.freeTime = 0
	hand.view:Release()
	if current == nil then
		return
	end
	if #grippingHands() > 0 then
		retargetBody(current)
	else
		mantle = nil
		exitHang(current)
		if dashUntil > 0 then setKinematic(current.root,true) end
	end
end

-- Пока кнопка удерживается, свободная рука ищет край каждый кадр.
local function tryGrab(current: Rig, hand: Hand): ()
	if Inventory.open or Inventory.held(hand.id) then return end
	if os.clock() < dashUntil then return end
	if not GripRules.CanGrab(os.clock(), lastGripTime, SpriteConfig.GRIP_COOLDOWN) then
		return
	end
	local reach = hand.view.def.GripReach
	local origin, direction = CameraController.aimRay()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { current.character }
	-- Провода не сталкиваются с телом, но луч должен их находить.
	params.RespectCanCollide = false
	local hit = workspace:Raycast(origin, direction * (reach + Config.Climb.aimRayExtra), params)
	if hit == nil or not CollectionService:HasTag(hit.Instance, CLIMBABLE_TAG) then
		hit = workspace:Spherecast(origin, Config.Climb.grabRadius, direction * (reach + Config.Climb.aimRayExtra), params)
	end
	if hit == nil or not CollectionService:HasTag(hit.Instance, CLIMBABLE_TAG) then
		return
	end
	local part = hit.Instance
	-- У кривых и произвольных мешей границы bounding box не являются реальными краями.
	if not part:IsA("Part") then return end
	local narrow = EdgeGrip.isNarrow(toVector(part.Size), Config.Climb.gripHandWidth)
	if not narrow and part.Shape ~= Enum.PartType.Block then return end
	local localPoint = part.CFrame:PointToObjectSpace(hit.Position)
	local localNormal = part.CFrame:VectorToObjectSpace(hit.Normal)
	local edge, edgeNormal = EdgeGrip.find(toVector(localPoint), toVector(part.Size), part.CFrame.UpVector.Y,
		localNormal.Y, Config.Climb.edgeGrabTolerance, Config.Climb.edgeMinUpDot)
	if narrow or part:GetAttribute("Portal") then edge = toVector(localPoint); edgeNormal = toVector(localNormal) end
	if edge == nil or edgeNormal == nil then return end
	local point = part.CFrame:PointToWorldSpace(toVector3(edge))
	local normal = part.CFrame:VectorToWorldSpace(toVector3(edgeNormal))
	if (point - current.root.Position).Magnitude > reach or hand.view:GetStamina() <= 0 then return end
	-- Проверка видимости края: помощь прицеливания не позволяет хватать сквозь стену.
	local sight = workspace:Raycast(origin, point - origin, params)
	if sight and (sight.Instance ~= part or (sight.Position - point).Magnitude > Config.Climb.edgeGrabTolerance) then return end
	grab(current, hand, point, normal)
end

-- Стамина: две закреплённые руки тратят общий запас, иначе каждая рука своё. На нуле рука открепляется.
local function updateStamina(current: Rig, dt: number): ()
	for _, hand in hands do
		if hand.state ~= "Gripping" then
			local view = hand.view
			local params = view:StaminaParams()
			-- В кадре на границе задержки восстанавливаем только время после неё.
			hand.freeTime += dt
			local regenDt = math.clamp(hand.freeTime - params.RegenDelay, 0, dt)
			view:SetStamina(HandStamina.step(view:GetStamina(), false, hand.freeTime, regenDt, params))
		end
	end
	local held = grippingHands()
	if #held == 2 then
		local a, b = held[1].view, held[2].view
		local nextA, nextB = HandStamina.stepPair(
			a:GetStamina(),
			b:GetStamina(),
			a:StaminaParams(),
			b:StaminaParams(),
			dt,
			SpriteConfig.TWO_HAND_DRAIN_MULT
		)
		a:SetStamina(nextA)
		b:SetStamina(nextB)
	elseif #held == 1 then
		local view = held[1].view
		view:SetStamina(HandStamina.step(view:GetStamina(), true, 0, dt, view:StaminaParams()))
	end
	for _, hand in held do
		if hand.view:GetStamina() <= 0 then
			hand.pressed = false
			release(current, hand)
		end
	end
end

local function updateBody(current: Rig, dt: number): ()
	if pose == nil then
		return
	end
	local direction = LeanInput.direction(
		leanInput,
		toVector(workspace.CurrentCamera.CFrame.LookVector),
		toVector(workspace.CurrentCamera.CFrame.RightVector)
	)
	local speed = SpriteConfig.MOVE_SPEED_FACTOR * current.humanoid.WalkSpeed
	if Inventory.open or Players.LocalPlayer:GetAttribute("RunModal") then direction=vector.zero end
 leanVelocity+=(direction-leanVelocity)*(1-math.exp(-20*dt))
 HangPose.setMoveTarget(pose, leanVelocity * SpriteConfig.MOVE_MAX_OFFSET, speed)
	local desired = toVector3(HangPose.step(pose, dt))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { current.character }
	params.RespectCanCollide = true
	params.CollisionGroup = current.root.CollisionGroup
	local size = SpriteConfig.bodyCollisionSize
	local volume = Vector3.new(size.x, size.y, size.z)
	local origin = current.root.Position
	local delta = desired - origin
	-- Ограничение шага не даёт накопленной цели резко перебросить тело после упора.
	local maxStep = speed * 2 * math.min(dt, 0.05)
	if delta.Magnitude > maxStep then delta = delta.Unit * maxStep end
	local position = Collision.move(origin, delta, volume, params, SpriteConfig.collisionSkin, SpriteConfig.wallSlideFactor)
	current.root.CFrame = CFrame.new(position) * bodyRotation
	current.root.AssemblyLinearVelocity = Vector3.zero
	current.root.AssemblyAngularVelocity = Vector3.zero
end

-- Полёт: ни одна рука не закреплена и под ногами нет поверхности (Humanoid.FloorMaterial).
local function updateSprites(current: Rig): ()
	if sprites == nil then
		return
	end
	local states = {}
	
	for _, hand in hands do
		local view = hand.view
		local gripping = hand.state == "Gripping"
		table.insert(states, {
			side = hand.side,
			gripping = gripping,
			waiting = hand.pressed and not gripping,
			point = hand.point,
			normal = hand.normal,
			fraction = view:GetStamina() / view:StaminaParams().MaxStamina,
		})
	end
	sprites:Update(states)
end

local function startMantle(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if Inventory.open or Players.LocalPlayer:GetAttribute("RunModal") then return Enum.ContextActionResult.Sink end
 local current = rig
	if not current or not pose or state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
	if mantle or current.humanoid.Health <= 0 then return Enum.ContextActionResult.Sink end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = {current.character}
	params.RespectCanCollide = true
	local pos = current.root.Position
	local size = SpriteConfig.bodyCollisionSize
	local best = math.huge
	for _, hand in grippingHands() do
		local inward = -Vector3.new(hand.normal.X, 0, hand.normal.Z)
		if inward.Magnitude < 0.1 then continue end
		local probe = hand.point + inward.Unit * (size.x/2 + 0.3)
		local top = workspace:Raycast(probe + Vector3.yAxis * 0.5, -Vector3.yAxis, params)
		if not top or top.Normal.Y < Config.Climb.edgeMinUpDot then continue end
		local goal = top.Position + Vector3.yAxis * (math.max(size.y/2,current.humanoid.HipHeight + current.root.Size.Y/2) + 0.12)
		local pivot = Vector3.new(pos.X, math.max(pos.Y,goal.Y), pos.Z)
		local volume = Vector3.new(size.x,size.y,size.z)
		local dist = (goal-pos).Magnitude
		if dist >= best or dist > Config.HandDefs.Default.GripReach + size.y/2 then continue end
		if workspace:Blockcast(CFrame.new(pos),volume,pivot-pos,params)
			or workspace:Blockcast(CFrame.new(pivot),volume,goal-pivot,params) then continue end
		best = dist
		mantle = {up=pivot-pos, forward=goal-pivot, elapsed=0, params=params, volume=volume}
	end
	return Enum.ContextActionResult.Sink
end

local function advanceMantle(current: Rig, dt: number): ()
	local m = mantle
	if not m then return end
	local t = Config.Prototype.mantleTime
	local function offset(a: number): Vector3
		local lift = math.clamp(a/0.55,0,1)
		local forward = math.clamp((a-0.55)/0.45,0,1)
		return m.up * lift + m.forward * forward
	end
	local function move(delta: Vector3)
		local root = current.root
		local pos = Collision.move(root.Position, delta, m.volume, m.params, SpriteConfig.collisionSkin, 1)
		root.CFrame = CFrame.new(pos) * bodyRotation
	end
	local a = m.elapsed/t
	m.elapsed = math.min(t,m.elapsed+dt)
	local b = m.elapsed/t
	local mid = math.clamp(0.55,a,b)
	move(offset(mid)-offset(a))
	move(offset(b)-offset(mid))
	move(current.humanoid.MoveDirection * current.humanoid.WalkSpeed * dt * 0.35)
	if b >= 1 then
		mantle = nil
		for _, hand in hands do
			if hand.state == "Gripping" then hand.pressed = false; release(current,hand) end
		end
		if dashUntil > 0 then setKinematic(current.root,true) end
	end
end

-- PostSimulation: тело стоит на месте к моменту кадра, гравитация не успевает его сдвинуть.
local function step(dt: number): ()
	CameraController.setCrosshairCooldown(not GripRules.CanGrab(os.clock(), lastGripTime, SpriteConfig.GRIP_COOLDOWN))
	local current = rig
	if current == nil or current.humanoid.Health <= 0 then
		return
	end
	local climbing = mantle ~= nil
	if climbing then advanceMantle(current,dt) end
	if dashUntil > 0 then
		local remaining = dashUntil - os.clock()
		local dashDt = math.clamp(remaining + dt, 0, dt)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { current.character }
		params.RespectCanCollide = true
		params.CollisionGroup = current.root.CollisionGroup
		local size = SpriteConfig.bodyCollisionSize
		local origin = current.root.Position
		local target = Collision.move(origin, dashDirection * SpriteConfig.DASH_IMPULSE * dashDt,
			Vector3.new(size.x,size.y,size.z), params, SpriteConfig.collisionSkin, 1)
		current.root.CFrame = CFrame.new(target) * current.root.CFrame.Rotation
		dashVelocity = if dashDt > 0 then (target-origin)/dashDt else dashVelocity
		current.root.AssemblyLinearVelocity = Vector3.zero
		if remaining <= 0 then
			dashUntil = 0
			if not mantle then
				setKinematic(current.root, false)
				local speed = dashVelocity.Magnitude
				current.root.AssemblyLinearVelocity = if speed > 0.01 then dashVelocity.Unit * math.min(speed,SpriteConfig.DASH_EXIT_SPEED) else Vector3.zero
			end
		end
	end
	if not climbing then updateStamina(current, dt) end
	for _, hand in hands do
		if Inventory.held(hand.id) and hand.state == "Gripping" then
			hand.pressed = false
			release(current, hand)
		end
		if hand.pressed and hand.state ~= "Gripping" then
			tryGrab(current, hand)
		end
	end
	if not climbing then updateBody(current, dt) end
	local cameraFrame = workspace.CurrentCamera.CFrame
	for _, hand in hands do
		hand.view:UpdateFree(cameraFrame)
	end
	updateSprites(current)
	Hud.update(current.character, current.root.Position.Y)
end

local function onDash(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if Inventory.open or Players.LocalPlayer:GetAttribute("RunModal") then return Enum.ContextActionResult.Sink end
 local current = rig
	if state ~= Enum.UserInputState.Begin or current == nil or UserInputService:GetFocusedTextBox() then
		return Enum.ContextActionResult.Pass
	end
	if current.humanoid.Health <= 0 then
		return Enum.ContextActionResult.Pass
	end
	local now = os.clock()
	if not pose and current.humanoid:GetState() == Enum.HumanoidStateType.Freefall then
		return Enum.ContextActionResult.Sink
	end
	if not GripRules.CanGrab(now, lastDashTime, SpriteConfig.DASH_COOLDOWN) then
		return Enum.ContextActionResult.Sink
	end
	-- TODO(server): сервер узнает о деше вместе с отпусканием рук.
	lastDashTime = now
	Hud.cooldown("Dash", SpriteConfig.DASH_COOLDOWN)
	if not mantle then
		for _, hand in hands do
			if hand.state == "Gripping" then hand.pressed = false; release(current, hand) end
		end
	end
	dashDirection = workspace.CurrentCamera.CFrame.LookVector
	dashUntil = now + SpriteConfig.DASH_DURATION
	setKinematic(current.root, true)
	dashVelocity = Vector3.zero
	current.root.AssemblyLinearVelocity = Vector3.zero
	CameraController.dashEffect()
	return Enum.ContextActionResult.Sink
end

local function onHandInput(hand: Hand, state: Enum.UserInputState): Enum.ContextActionResult
	local current = rig
	if Inventory.input(hand.id, state) then return Enum.ContextActionResult.Sink end
	if state == Enum.UserInputState.Begin then
		hand.pressed = true
		-- Отпускание могло потеряться при потере фокуса окна: новое нажатие сперва отпускает руку.
		release(current, hand)
		if current and current.humanoid.Health > 0 then
			tryGrab(current, hand)
		end
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		hand.pressed = false
		release(current, hand)
	end
	return Enum.ContextActionResult.Sink
end

local function resetHands(): ()
	mantle = nil
	lastDashTime = nil
	setKinematic(nil, false)
	dashUntil = 0
	CameraController.clearDashEffect()
	local current = rig
	for _, hand in hands do
		hand.pressed = false
		release(current, hand)
		hand.view:ResetStamina()
	end
	pose = nil
end

local function bindCharacter(character: Model): ()
	local previous = rig
	rig = nil
	if previous then
		resetHands()
	end
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	rig = {
		character = character,
		root = character:WaitForChild("HumanoidRootPart") :: BasePart,
		humanoid = humanoid,
	}
	humanoid.Died:Connect(function()
		if rig and rig.character == character then
			local dead = rig
			rig = nil
			resetHands()
			rig = dead
		end
	end)
end

local function bindLeanKeys(): ()
	UserInputService.InputBegan:Connect(function(input)
		local key = LEAN_KEYS[input.KeyCode]
		if key and (UserInputService:GetFocusedTextBox() :: any) == nil then
			LeanInput.press(leanInput, key)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local key = LEAN_KEYS[input.KeyCode]
		if key then
			LeanInput.release(leanInput, key)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		LeanInput.clear(leanInput)
		for _, hand in hands do
			hand.pressed = false
			release(rig, hand)
		end
	end)
end


local function giveTestItem(hand: Hand): ()
	local size = Config.Debug.testItemSize
	local item = Instance.new("Model")
	item.Name = "TestItem"
	local cube = Instance.new("Part")
	cube.Name = "Cube"
	cube.Anchored = true
	cube.CanCollide = false
	cube.CanQuery = false
	cube.CanTouch = false
	cube.Size = Vector3.new(size, size, size)
	cube.Parent = item
	item.PrimaryPart = cube
	hand.view:SetHeldItem(item)
end

local function newHand(id: string, side: number, action: string): Hand
	local hand: Hand = {
		id = id,
		side = if side < 0 then "Left" else "Right",
		state = "Free",
		pressed = false,
		point = Vector3.zero,
		normal = Vector3.yAxis,
		gripOrder = 0,
		freeTime = math.huge,
		view = HandView.new(Config.Hang.handId, side),
	}
	Bindings.bind(action, function(_, state)
		return onHandInput(hand, state)
	end)
	return hand
end

function ClimbController.start(): ()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	table.insert(hands, newHand("L", -1, "GrabLeft"))
	table.insert(hands, newHand("R", 1, "GrabRight"))
	bindLeanKeys()
	Bindings.bind("Dash", onDash)
	if SpriteConfig.USE_SPRITE_HANDS then
		sprites = SpriteHands.new()
	end
	if Config.Debug.TestHeldItem then
		giveTestItem(hands[2])
	end
	Hud.start(player)
	Inventory.start(hands,function(pos:Vector3)
		resetHands()
		local current=rig
		if current then
			current.root.CFrame=CFrame.new(pos)
			current.root.AssemblyLinearVelocity=Vector3.zero
			CameraController.setAim(0,0.12)
		end
	end)
	Bindings.bind("Mantle",startMantle)


	player.CharacterAdded:Connect(bindCharacter)
	if player.Character then
		bindCharacter(player.Character)
	end
	RunService.PostSimulation:Connect(step)
end

return ClimbController

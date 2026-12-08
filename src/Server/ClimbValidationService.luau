--!strict
-- Сервер лазания: проверка намерений, стамина, срывы, падение, хрупкие детали.
-- См. docs/climbing.md, разделы 5, 8-12, и docs/surfaces.md, разделы 4-5.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local climbFolder = sharedFolder:WaitForChild("Climb")
local Config: any = (require :: any)(sharedFolder:WaitForChild("Config"))
local Remotes: any = (require :: any)(sharedFolder:WaitForChild("Remotes"))
local ClimbRules: any = (require :: any)(climbFolder:WaitForChild("ClimbRules"))
local FallModel: any = (require :: any)(climbFolder:WaitForChild("FallModel"))
local GripRegistry: any = (require :: any)(climbFolder:WaitForChild("GripRegistry"))
local HandMachine: any = (require :: any)(climbFolder:WaitForChild("HandMachine"))
local StaminaModel: any = (require :: any)(climbFolder:WaitForChild("StaminaModel"))
local SurfaceModel: any = (require :: any)(climbFolder:WaitForChild("SurfaceModel"))

type Grip = {
	part: BasePart,
	t: number,
	a: vector,
	b: vector,
	cost: number,
}

type Climber = {
	player: Player,
	hands: any,
	grips: { [string]: Grip? },
	lastSeq: number,
	rate: { [string]: { windowStart: number, count: number } },
	careful: boolean,
	lossKind: string?,
	lostAt: number,
	falling: boolean,
	peakY: number,
	lastPosition: Vector3?,
	violations: number,
	stillSince: number?,
	stillLogged: boolean,
}

local climb = Config.Climb
local HAND_IDS = { "L", "R" }

local ClimbValidationService = {}

local function newEvent(): BindableEvent
	return Instance.new("BindableEvent")
end

-- События для будущих систем (шум, ток, демоны). На этапе 1 подписчиков нет.
ClimbValidationService.Events = {
	Grabbed = newEvent(),
	Released = newEvent(),
	Torn = newEvent(),
	Dashed = newEvent(),
	Fell = newEvent(),
	MoveTick = newEvent(),
}

local climbers: { [Player]: Climber } = {}
local fragileDefaults: { [BasePart]: number } = {}
local random = Random.new()
local stateRemote: RemoteEvent
local staminaRemote: UnreliableRemoteEvent
local tickAccumulator = 0
local syncAccumulator = 0

local function newClimber(player: Player): Climber
	return {
		player = player,
		hands = HandMachine.newHands(Config),
		grips = {},
		lastSeq = 0,
		rate = {},
		careful = false,
		lossKind = nil,
		lostAt = -math.huge,
		falling = false,
		peakY = -math.huge,
		lastPosition = nil,
		violations = 0,
		stillSince = nil,
		stillLogged = false,
	}
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function getHumanoid(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function isStanding(player: Player, root: BasePart): boolean
	local humanoid = getHumanoid(player)
	if humanoid == nil or player.Character == nil then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Model }
	params.RespectCanCollide = true
	local probe = humanoid.HipHeight + root.Size.Y / 2 + climb.groundProbeExtra
	return workspace:Raycast(root.Position, Vector3.new(0, -probe, 0), params) ~= nil
end

local function onRestPlatform(player: Player, root: BasePart): boolean
	local humanoid = getHumanoid(player)
	if humanoid == nil or player.Character == nil then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Model }
	params.RespectCanCollide = true
	local probe = humanoid.HipHeight + root.Size.Y / 2 + climb.groundProbeExtra
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -probe, 0), params)
	return hit ~= nil and hit.Instance:HasTag("RestPlatform")
end

local function gloveOf(player: Player): string
	if RunService:IsStudio() and player.Character then
		local name = player.Character:GetAttribute("DevGloves")
		if type(name) == "string" and Config.Gloves[name] then
			return name
		end
	end
	return "Base"
end

local function gripPoint(grip: Grip): vector
	return grip.a + (grip.b - grip.a) * grip.t
end

local function toVector3(value: vector): Vector3
	return Vector3.new(value.x, value.y, value.z)
end

local function shoulderPosition(root: BasePart, id: string): Vector3
	local side = if id == "L" then -1 else 1
	return root.CFrame:PointToWorldSpace(Vector3.new(side * climb.shoulderOffsetX, climb.shoulderOffsetY, 0))
end

local function publishHands(state: Climber): ()
	local character = state.player.Character
	if character == nil then
		return
	end
	for _, id in HAND_IDS do
		character:SetAttribute(`Hand{id}State`, state.hands[id].state)
		local grip = state.grips[id]
		character:SetAttribute(`Hand{id}Pos`, if grip then toVector3(gripPoint(grip)) else nil)
	end
end

local function sendState(state: Climber, reason: string?): ()
	local root = getRoot(state.player)
	local standing = root ~= nil and isStanding(state.player, root)
	local humanoid = getHumanoid(state.player)
	local dead = humanoid == nil or humanoid.Health <= 0
	stateRemote:FireClient(state.player, state.lastSeq, {
		L = { state = state.hands.L.state, stamina = state.hands.L.stamina },
		R = { state = state.hands.R.state, stamina = state.hands.R.stamina },
	}, HandMachine.bodyState(state.hands, standing, dead), reason)
	publishHands(state)
end

local function reject(state: Climber, reason: string): ()
	print(`[ClimbReject] {state.player.Name}: {reason}`)
	sendState(state, reason)
end

local function noteLoss(state: Climber, kind: string, now: number): ()
	if HandMachine.heldCount(state.hands) == 0 then
		state.lossKind = kind
		state.lostAt = now
	end
end

local function tearHand(state: Climber, id: string, reason: string, now: number): ()
	if HandMachine.tear(state.hands[id], now) then
		state.grips[id] = nil
		noteLoss(state, "tear", now)
		ClimbValidationService.Events.Torn:Fire(state.player, id, reason)
		sendState(state, reason)
	end
end

local function allowRate(state: Climber, remoteName: string, now: number): boolean
	local entry = state.rate[remoteName]
	if entry == nil or now - entry.windowStart >= 1 then
		state.rate[remoteName] = { windowStart = now, count = 1 }
		return true
	end
	entry.count += 1
	return entry.count <= climb.remoteRateLimit
end

-- Общие условия всех Remote: частота и растущий seq. Типы проверяются до изменения состояния.
local function admit(state: Climber, remoteName: string, seq: unknown, now: number): boolean
	if not allowRate(state, remoteName, now) then
		return false
	end
	if not ClimbRules.isFiniteNumber(seq) or (seq :: number) <= state.lastSeq then
		return false
	end
	state.lastSeq = seq :: number
	return true
end

local function breakFragile(part: BasePart): ()
	if part.Parent == nil then
		return
	end
	local now = workspace:GetServerTimeNow()
	fragileDefaults[part] = part.Transparency
	part:SetAttribute("Broken", true)
	part.Transparency = 1
	for _, state in climbers do
		for _, id in HAND_IDS do
			local grip = state.grips[id]
			if grip and grip.part == part then
				tearHand(state, id, "GripLost", now)
			end
		end
	end
	task.delay(Config.Surfaces.fragileRespawn, function()
		if part.Parent then
			part.Transparency = fragileDefaults[part] or 0
			part:SetAttribute("Broken", nil)
			part:SetAttribute("FragileBreakAt", nil)
		end
		fragileDefaults[part] = nil
	end)
end

local function startFragile(part: BasePart): ()
	if part:GetAttribute("FragileBreakAt") ~= nil then
		return
	end
	local delayTime = SurfaceModel.fragileDelay(random:NextNumber(), Config)
	part:SetAttribute("FragileBreakAt", workspace:GetServerTimeNow() + delayTime)
	task.delay(delayTime, breakFragile, part)
end

local function onGrab(player: Player, seq: unknown, handId: unknown, gripPart: unknown, t: unknown): ()
	local state = climbers[player]
	local now = workspace:GetServerTimeNow()
	if state == nil or not admit(state, "ClimbGrab", seq, now) then
		return
	end
	if not ClimbRules.validHandId(handId) then
		return reject(state, "BadHand")
	end
	if not ClimbRules.validT(t) then
		return reject(state, "BadT")
	end
	if typeof(gripPart) ~= "Instance" or not (gripPart :: Instance):IsA("BasePart") then
		return reject(state, "BadGrip")
	end

	local part = gripPart :: BasePart
	local id = handId :: string
	local position = t :: number
	local a, b = GripRegistry.segment(part)
	if a == nil or b == nil or not part:IsDescendantOf(workspace) or part:GetAttribute("Broken") == true then
		return reject(state, "BadGrip")
	end

	local hand = state.hands[id]
	local humanoid = getHumanoid(player)
	local root = getRoot(player)
	if root == nil or humanoid == nil or humanoid.Health <= 0 then
		return reject(state, "Dead")
	end
	HandMachine.update(hand, now, Config)
	if hand.state ~= "Free" then
		return reject(state, "HandBusy")
	end

	local falling = HandMachine.heldCount(state.hands) == 0 and not isStanding(player, root)
	if falling and state.lossKind and not ClimbRules.grabWindowOpen(state.lossKind, state.lostAt, now, Config) then
		return reject(state, "WindowClosed")
	end

	local speed = root.AssemblyLinearVelocity.Magnitude
	local glove = gloveOf(player)
	local cost = StaminaModel.grabCost(glove, speed > climb.catchSpeedMax, Config)
	if hand.stamina < cost then
		return reject(state, "NoStamina")
	end

	local point = a + (b - a) * position
	local distance = (toVector3(point) - shoulderPosition(root, id)).Magnitude
	if distance > ClimbRules.reachLimit(speed, player:GetNetworkPing(), Config) then
		return reject(state, "TooFar")
	end

	local surface = part:GetAttribute("SurfaceType")
	HandMachine.press(hand, true, surface, now)
	state.grips[id] = { part = part, t = position, a = a, b = b, cost = cost }
	if surface == "Fragile" then
		startFragile(part)
	end
	ClimbValidationService.Events.Grabbed:Fire(player, id, part)
	sendState(state)
end

local function onRelease(player: Player, seq: unknown, handId: unknown): ()
	local state = climbers[player]
	local now = workspace:GetServerTimeNow()
	if state == nil or not admit(state, "ClimbRelease", seq, now) then
		return
	end
	if not ClimbRules.validHandId(handId) then
		return reject(state, "BadHand")
	end
	local id = handId :: string
	if HandMachine.release(state.hands[id]) then
		state.grips[id] = nil
		noteLoss(state, "release", now)
		ClimbValidationService.Events.Released:Fire(player, id)
	end
	sendState(state)
end

local function validDirection(value: unknown): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	local direction = value :: Vector3
	return ClimbRules.isFiniteNumber(direction.X)
		and ClimbRules.isFiniteNumber(direction.Y)
		and ClimbRules.isFiniteNumber(direction.Z)
		and direction.Magnitude > 0
end

local function onDash(player: Player, seq: unknown, direction: unknown): ()
	local state = climbers[player]
	local now = workspace:GetServerTimeNow()
	if state == nil or not admit(state, "ClimbDash", seq, now) then
		return
	end
	if not validDirection(direction) then
		return reject(state, "BadDirection")
	end
	local humanoid = getHumanoid(player)
	if humanoid == nil or humanoid.Health <= 0 then
		return reject(state, "Dead")
	end
	local glove = gloveOf(player)
	if not StaminaModel.canDash(state.hands, glove, Config) then
		return reject(state, "NoStamina")
	end
	local cost = StaminaModel.dashCost(glove, Config)
	for _, id in HAND_IDS do
		local hand = state.hands[id]
		hand.stamina -= cost
		HandMachine.release(hand)
		state.grips[id] = nil
	end
	noteLoss(state, "dash", now)
	ClimbValidationService.Events.Dashed:Fire(player, (direction :: Vector3).Unit)
	sendState(state)
end

local function onMode(player: Player, seq: unknown, careful: unknown): ()
	local state = climbers[player]
	if state == nil or not admit(state, "ClimbMode", seq, workspace:GetServerTimeNow()) then
		return
	end
	if type(careful) ~= "boolean" then
		return reject(state, "BadMode")
	end
	state.careful = careful
end

local function logViolation(state: Climber, what: string): ()
	warn(`[ClimbViolation] {state.player.Name}: {what}`)
end

local function checkMovement(state: Climber, root: BasePart, standing: boolean, dt: number, now: number): ()
	local position = root.Position
	local previous = state.lastPosition
	state.lastPosition = position
	local held = HandMachine.heldCount(state.hands)

	if previous then
		local moved = (position - previous).Magnitude
		if not ClimbRules.displacementOk(moved, dt, Config) then
			logViolation(state, `смещение {math.round(moved)}`)
		end
		if held == 0 and not standing and previous.Y - position.Y < climb.noFallMinDrop then
			local since = state.stillSince
			if since == nil then
				state.stillSince = now
			elseif now - since > climb.noFallGrace and not state.stillLogged then
				state.stillLogged = true
				logViolation(state, "тело без рук не падает")
			end
		else
			state.stillSince = nil
			state.stillLogged = false
		end
	end

	if held == 0 then
		state.violations = 0
		return
	end
	local bad = root.AssemblyLinearVelocity.Magnitude > climb.speedLimitHolding
	for _, id in HAND_IDS do
		local grip = state.grips[id]
		local hand = state.hands[id]
		if grip and (hand.state == "Holding" or hand.state == "Slipping") then
			if (toVector3(gripPoint(grip)) - position).Magnitude > climb.reach + climb.holdDistanceSlack then
				bad = true
			end
		end
	end
	state.violations = if bad then state.violations + 1 else 0
	if state.violations >= climb.violationsToTear then
		logViolation(state, "тело на хвате вне допуска")
		state.violations = 0
		for _, id in HAND_IDS do
			tearHand(state, id, "Violation", now)
		end
	end
end

local function updateFall(state: Climber, root: BasePart, standing: boolean): ()
	local y = root.Position.Y
	if HandMachine.heldCount(state.hands) > 0 then
		state.falling = false
		return
	end
	if not standing then
		if state.falling then
			state.peakY = math.max(state.peakY, y)
		else
			state.falling = true
			state.peakY = y
		end
		return
	end
	if state.falling then
		state.falling = false
		local height = state.peakY - y
		local fraction = FallModel.damage(height, Config)
		local humanoid = getHumanoid(state.player)
		if humanoid and fraction > 0 then
			humanoid:TakeDamage(humanoid.MaxHealth * fraction)
		end
		ClimbValidationService.Events.Fell:Fire(state.player, height)
	end
end

local function stepClimber(state: Climber, dt: number, now: number): ()
	local player = state.player
	local root = getRoot(player)
	local humanoid = getHumanoid(player)
	if root == nil or humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local standing = isStanding(player, root)
	local glove = gloveOf(player)
	local hands = state.hands

	for _, id in HAND_IDS do
		local hand = hands[id]
		HandMachine.update(hand, now, Config)
		if hand.state == "Reaching" then
			local grip = state.grips[id]
			if grip and HandMachine.reachFinished(hand, grip.cost, now, Config) then
				sendState(state)
			end
		end
		local grip = state.grips[id]
		if grip and (grip.part.Parent == nil or grip.part:GetAttribute("Broken") == true) then
			tearHand(state, id, "GripLost", now)
		end
	end

	local heldCount = HandMachine.heldCount(hands)
	local slipContext = { heldCount = heldCount, standing = standing, glove = glove }
	for _, id in HAND_IDS do
		local hand = hands[id]
		local grip = state.grips[id]
		if grip and SurfaceModel.isHolding(hand) then
			local reason = SurfaceModel.stepHand(hand, slipContext, dt, Config)
			if reason == nil and hand.state == "Slipping" then
				local axis = grip.b - grip.a
				local length = vector.magnitude(axis)
				if length > 0 then
					local rate = SurfaceModel.slipRate(hand.surface, slipContext, Config)
					local moved, atEnd = SurfaceModel.slide(grip.t, rate, dt, -axis.y / length, length)
					grip.t = moved
					if atEnd then
						reason = "SlipEnd"
					end
				end
			end
			if reason then
				tearHand(state, id, reason, now)
			end
		end
	end

	local emptied = StaminaModel.step(hands, {
		standing = standing,
		onRest = standing and onRestPlatform(player, root),
		glove = glove,
	}, dt, Config)
	for _, id in emptied do
		tearHand(state, id, "StaminaEmpty", now)
	end

	checkMovement(state, root, standing, dt, now)
	updateFall(state, root, standing)
	if HandMachine.heldCount(hands) > 0 then
		ClimbValidationService.Events.MoveTick:Fire(player, state.careful)
	end
end

local function onHeartbeat(dt: number): ()
	tickAccumulator += dt
	syncAccumulator += dt
	local interval = 1 / climb.serverTickRate
	if tickAccumulator >= interval then
		local step = tickAccumulator
		tickAccumulator = 0
		local now = workspace:GetServerTimeNow()
		for _, state in climbers do
			stepClimber(state, step, now)
		end
	end
	if syncAccumulator >= climb.staminaSyncInterval then
		syncAccumulator = 0
		local serverTime = workspace:GetServerTimeNow()
		for player, state in climbers do
			staminaRemote:FireClient(player, state.hands.L.stamina, state.hands.R.stamina, serverTime)
		end
	end
end

local function addPlayer(player: Player): ()
	climbers[player] = newClimber(player)
	player.CharacterAdded:Connect(function()
		local previous = climbers[player]
		climbers[player] = newClimber(player)
		if previous then
			climbers[player].lastSeq = previous.lastSeq
		end
	end)
end

function ClimbValidationService.start(): ()
	GripRegistry.start()
	stateRemote = Remotes.get("ClimbState") :: RemoteEvent
	staminaRemote = Remotes.get("ClimbStaminaSync") :: UnreliableRemoteEvent
	(Remotes.get("ClimbGrab") :: RemoteEvent).OnServerEvent:Connect(onGrab);
	(Remotes.get("ClimbRelease") :: RemoteEvent).OnServerEvent:Connect(onRelease);
	(Remotes.get("ClimbDash") :: RemoteEvent).OnServerEvent:Connect(onDash);
	(Remotes.get("ClimbMode") :: RemoteEvent).OnServerEvent:Connect(onMode)

	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(function(player)
		climbers[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end
	RunService.Heartbeat:Connect(onHeartbeat)
end

if RunService:IsStudio() then
	-- Для сценариев проверки. Вне Studio функции нет и через Remote она не вызывается.
	(ClimbValidationService :: any).devSetStamina = function(player: Player, id: string, value: number): ()
		local state = climbers[player]
		if state then
			state.hands[id].stamina = value
		end
	end
end

return ClimbValidationService

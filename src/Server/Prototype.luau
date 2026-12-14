--!strict
-- Только Studio. Состояние ограничено жизнью персонажа.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Shared = game.ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EdgeGrip = require(Shared:WaitForChild("Climb"):WaitForChild("EdgeGrip"))
local P = Config.Prototype
local Inventory = require(script.Parent:WaitForChild("InventoryService"))
local Prototype = {}
local states: { [Player]: any } = {}

function Prototype.fall(distance: number): number
	if distance >= Config.Climb.fallLethalHeight then
		return math.huge
	end
	return if distance > Config.Climb.fallSafeHeight then P.fallDamage else 0
end

local function attach(player: Player, char: Model)
	local h = char:WaitForChild("Humanoid", 10) :: Humanoid
	local root = char:WaitForChild("HumanoidRootPart", 10) :: BasePart
	if not h or not root or player.Character ~= char or not player.Parent then
		return
	end
	local function disableDefault(o: Instance)
		if o.Name == "Health" and o:IsA("Script") then
			o.Enabled = false
		end
	end
	char.ChildAdded:Connect(disableDefault)
	for _, o in char:GetChildren() do
		disableDefault(o)
	end
	h.MaxHealth = P.maxHealth
	h.Health = P.maxHealth
	local filter = RaycastParams.new()
	filter.FilterDescendantsInstances = { char }
	local s: any = {
		player = player,
		char = char,
		h = h,
		root = root,
		filter = filter,
		peak = root.Position.Y,
		air = false,
		lastHit = -math.huge,
		grips = {},
		tokens = 20,
		last = os.clock(),
	}
	states[player] = s
	local hp = h.Health
	h.HealthChanged:Connect(function(value)
		if value < hp then
			s.lastHit = os.clock()
		end
		hp = value
	end)
end

local function input(player: Player, kind: any, arg: any, point: any)
	local s = states[player]
	if not s or player.Character ~= s.char or s.h.Health <= 0 or type(kind) ~= "string" then
		return
	end
	local now = os.clock()
	s.tokens = math.min(20, s.tokens + (now - s.last) * 20)
	s.last = now
	if kind == "Release" and (arg == "L" or arg == "R") then
		s.grips[arg] = nil
		Inventory.grip(player, arg, false)
		return
	end
	if s.tokens < 1 then
		return
	end
	s.tokens -= 1
	if kind == "Grip" then
		if (arg ~= "L" and arg ~= "R") or typeof(point) ~= "Vector3" then
			return
		end
		local delta = point - s.root.Position
		if not (delta.Magnitude <= Config.HandDefs.Default.GripReach + Config.Climb.reachTolerance) then
			return
		end
		local eye = s.root.Position + Vector3.yAxis * Config.Camera.eyeHeight
		local ray = point - eye
		if ray.Magnitude < 0.01 then
			return
		end
		local hit = workspace:Raycast(eye, ray + ray.Unit * 0.15 - Vector3.yAxis * 0.05, s.filter)
		if
			not hit
			or not hit.Instance:IsA("Part")
			or not hit.Instance:HasTag("Climbable")
			or (hit.Position - point).Magnitude > Config.Climb.edgeGrabTolerance
		then
			return
		end
		local part = hit.Instance
		local function vec(v: Vector3): vector
			return vector.create(v.X, v.Y, v.Z)
		end
		local size = vec(part.Size)
		if not part:GetAttribute("Portal") and not EdgeGrip.isNarrow(size, Config.Climb.gripHandWidth) then
			local edge = EdgeGrip.find(
				vec(part.CFrame:PointToObjectSpace(hit.Position)),
				size,
				part.CFrame.UpVector.Y,
				part.CFrame:VectorToObjectSpace(hit.Normal).Y,
				Config.Climb.edgeGrabTolerance,
				Config.Climb.edgeMinUpDot
			)
			if part.Shape ~= Enum.PartType.Block or not edge then
				return
			end
		end
		if Inventory.grip(player, arg, true, if part:GetAttribute("Portal") then part else nil) then s.grips[arg] = point end
		return
	end
end

local function tickState(s: any, now: number, dt: number)
	local h = s.h
	local y = s.root.Position.Y
	if Inventory.consumeArrival(s.player) then
		s.air = false
		s.grips={}
		s.peak = y
	end
	for id, point in s.grips do
		if (s.root.Position - point).Magnitude > Config.HandDefs.Default.GripReach + Config.Climb.reachTolerance then
			s.grips[id] = nil
			Inventory.grip(s.player, id, false)
		end
	end
	if next(s.grips) then
		s.air = false
		s.peak = y
	elseif h.FloorMaterial == Enum.Material.Air then
		s.peak = math.max(y, s.peak)
		s.air = true
	else
		if s.air then
			local loss = Prototype.fall(s.peak - y)
			if loss > 0 then
				if loss>=h.Health then s.char:SetAttribute("FallDeath",true) end
				h.Health = math.max(0, h.Health - loss)
				s.lastHit = now
			end
		end
		s.air = false
		s.peak = y
	end
	if h.Health <= 0 then
		return
	end
	if now - s.lastHit > P.regenDelay and h.Health < h.MaxHealth then
		h.Health = math.min(h.MaxHealth, h.Health + P.regenRate * math.min(dt, now - s.lastHit - P.regenDelay))
	end
end

function Prototype.start(remote: RemoteEvent)
	assert(Run:IsStudio())
	local function join(p: Player)
		p.CharacterAdded:Connect(function(c)
			attach(p, c)
		end)
		if p.Character then
			task.spawn(attach, p, p.Character)
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
	end)
	remote.OnServerEvent:Connect(input)
	Run.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for p, s in states do
			if p.Character == s.char and s.h.Health > 0 then
				tickState(s, now, dt)
			end
		end
	end)
end
return Prototype

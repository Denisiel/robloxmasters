--!strict
-- Только Studio. Состояние ограничено жизнью персонажа.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Shared = game.ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EdgeGrip = require(Shared:WaitForChild("Climb"):WaitForChild("EdgeGrip"))
local P = Config.Prototype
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
		char = char,
		h = h,
		root = root,
		filter = filter,
		peak = root.Position.Y,
		air = false,
		lastHit = -math.huge,
		healEnd = 0,
		reloadEnd = 0,
		nextUse = 0,
		index = 1,
		charges = {},
		grips = {},
		tokens = 20,
		last = os.clock(),
	}
	states[player] = s
	for i, profile in P.profiles do
		s.charges[i] = profile.capacity
	end
	char:SetAttribute("Supplies", P.supplies)
	char:SetAttribute("Profile", 1)
	char:SetAttribute("Charges", s.charges[1])
	local hp = h.Health
	h.HealthChanged:Connect(function(value)
		if value < hp then
			s.lastHit = os.clock()
		end
		hp = value
	end)
end

local function reload(s: any, now: number)
	local p = P.profiles[s.index]
	if s.reloadEnd > 0 or s.charges[s.index] >= p.capacity then
		return
	end
	s.reloadEnd = now + p.reload
	s.char:SetAttribute("ReloadEnd", workspace:GetServerTimeNow() + p.reload)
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
		if not EdgeGrip.isNarrow(size, Config.Climb.gripHandWidth) then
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
		s.grips[arg] = point
		return
	end
	if kind == "Reload" then
		reload(s, now)
		return
	end
	if (s.grips.L and s.grips.R) or s.healEnd > 0 then
		return
	end
	local c = s.char
	if kind == "Heal" then
		local count = c:GetAttribute("Supplies")
		if count <= 0 or s.h.Health >= s.h.MaxHealth then
			return
		end
		c:SetAttribute("Supplies", count - 1)
		s.healEnd = now + P.healTime
		c:SetAttribute("HealEnd", workspace:GetServerTimeNow() + P.healTime)
	elseif kind == "CycleItem" and s.reloadEnd == 0 then
		s.index = s.index % #P.profiles + 1
		c:SetAttribute("Profile", s.index)
		c:SetAttribute("Charges", s.charges[s.index])
	elseif kind == "UseItem" and now >= s.nextUse and s.reloadEnd == 0 then
		if typeof(arg) ~= "Vector3" or not (math.abs(arg.Magnitude - 1) < 0.001) then
			return
		end
		local p = P.profiles[s.index]
		if s.charges[s.index] <= 0 then
			return
		end
		s.nextUse = now + 1 / p.rate
		s.charges[s.index] -= 1
		c:SetAttribute("Charges", s.charges[s.index])
		local eye = s.root.Position + Vector3.yAxis * Config.Camera.eyeHeight
		local hit = workspace:Raycast(eye, arg * P.range, s.filter)
		if hit and hit.Instance:HasTag("PracticeCrystal") then
			local part = hit.Instance :: BasePart
			local energy = (part:GetAttribute("Energy") or 0) + p.power
			part:SetAttribute("Energy", energy % 100)
			part.Color = Color3.fromHSV((energy % 100) / 300 + 0.45, 0.8, 1)
			c:SetAttribute("Score", (c:GetAttribute("Score") or 0) + p.power)
		end
		if s.charges[s.index] == 0 then
			reload(s, now)
		end
	end
end

local function tickState(s: any, now: number, dt: number)
	local h = s.h
	local c = s.char
	local y = s.root.Position.Y
	for id, point in s.grips do
		if (s.root.Position - point).Magnitude > Config.HandDefs.Default.GripReach + Config.Climb.reachTolerance then
			s.grips[id] = nil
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
	if s.healEnd > 0 and now >= s.healEnd then
		s.healEnd = 0
		h.Health = math.min(h.MaxHealth, h.Health + P.heal)
	end
	if s.reloadEnd > 0 and now >= s.reloadEnd then
		s.reloadEnd = 0
		s.charges[s.index] = P.profiles[s.index].capacity
		c:SetAttribute("Charges", s.charges[s.index])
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

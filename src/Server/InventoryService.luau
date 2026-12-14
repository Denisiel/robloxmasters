--!strict
local Players = game:GetService("Players")
local M = require(game.ReplicatedStorage.Shared.Inventory)
local R = require(game.ReplicatedStorage.Shared.RunRules)
local Expedition = require(script.Parent.Expedition)
local Market = require(script.Parent.Market)
local Encounters = require(script.Parent.Encounters)
local Service = {}
local profiles: any = {}
local sessions: { [Player]: any } = {}
local event: RemoteEvent
local function live(p: Player): BasePart?
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return if c and h and h.Health > 0 then c:FindFirstChild("HumanoidRootPart") :: BasePart else nil
end
local function send(p: Player, a: any, msg: string?, effect: string?)
	local s = a.s
	R.refresh(s, os.time())
	local items = {}
	for _, it in s.items do
		if (it.p ~= "store" and it.p ~= "inbox") or a.storage or (a.shop and it.p == "store") then
			table.insert(items, it)
		end
	end
	event:FireClient(p, {
		items = items,
		shop = Market.view(p, a),
		partner = if a.partner then a.partner.UserId else nil,
		gain = a.gain,
		run = s.run,
		bind = s.bind,
		rev = s.rev,
		storage = a.storage,
		base = a.chest.Position,
		report = a.report,
		rare = Expedition.rare,
		destination = a.destination,
		zone = if s.run then a.stats.zone else 0,
		loot = a.queue and a.queue[1],
		coins = s.coins,
		xp = s.xp,
	}, msg, effect)
end
local function box(name: string, size: Vector3, pos: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = pos
	part.Anchored = true
	part.Color = color
	part.Material = Enum.Material.Wood
	part.Parent = workspace
	return part
end
local function pickup(it: any, pos: Vector3, folder: Instance?)
	local part = box(M.catalog[it.k].name, Vector3.new(1.25, 1, 1), pos, Color3.fromRGB(193, 140, 77))
	part.CanCollide = false
	part.CanQuery = false
	if it.rare then
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(178, 135, 255)
		part.CFrame *= CFrame.Angles(0.65, 0.55, 0.3)
		local glow = Instance.new("PointLight", part)
		glow.Color = part.Color
		glow.Range = 9
		glow.Brightness = 1.6
	end
	if folder then
		part.Parent = folder
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Взять"
	prompt.ObjectText = part.Name .. " ×" .. it.n
	prompt.MaxActivationDistance = 7
	local anchor = Instance.new("Attachment", part)
	anchor.WorldPosition = part.Position + Vector3.new(0, 2.4, 0)
	prompt.Parent = anchor
	part:SetAttribute("ItemKey", it.k)
	part:AddTag("ExpeditionPickup")
	local used = false
	prompt.Triggered:Connect(function(p)
		local a = sessions[p]
		local root = live(p)
		if
			used
			or not part.Parent
			or not a
			or not root
			or not a.s.run
			or (it.zone and it.zone ~= a.stats.zone)
			or (part.Position - root.Position).Magnitude > 7
		then
			return
		end
		if a.storage or a.report then
			return
		end
		local s = a.s
		if it.rare then
			it.origin = it.zone
		end
		it.n -= R.award(s, it, a.grip, M.catalog)
		s.rev += 1
		if it.n == 0 then
			used = true
			part:Destroy()
			if it.rare then
				Expedition.claimRare(it.zone)
			end
			send(p, a)
		else
			prompt.ObjectText = part.Name .. " ×" .. it.n
			send(p, a, "Освободи руку")
		end
	end)
	if not folder then
		game:GetService("Debris"):AddItem(part, 180)
	end
	return part
end
function Service.grip(p: Player, side: string, held: boolean, gate: Part?): boolean
	local a = sessions[p]
	if not a then
		return false
	end
	if held and (a.shop or a.report or M.at(a.s, side)) then
		return false
	end
	a.portal[side] = if held then gate else nil
	a.grip[side] = if held then true else nil
	return true
end
local function input(p: Player, rev: any, op: any, id: any, dest: any, x: any, y: any)
	local a = sessions[p]
	if not a or type(op) ~= "string" then
		return
	end
	local now = os.clock()
	a.tokens = math.min(24, a.tokens + 15 * (now - a.last))
	a.last = now
	if a.tokens < 1 then
		return
	end
	a.tokens -= 1
	local root = live(p)
	local s = a.s
	R.refresh(s, os.time())
	local near = root and not s.run and (root.Position - a.chest.Position).Magnitude <= M.distance
	if not near then
		a.storage = false
	end
	if not root or op == "sync" or rev ~= s.rev then
		send(p, a)
		return
	end
	local it = if type(id) == "number" then M.byId(s, id) else nil
	local msg: string? = nil
	local effect: string? = nil
	if a.report and op ~= "dismiss" then
		send(p, a)
		return
	end
	if Market.handle(p, a, op, id) then
		return
	end
	if op == "cast" then
		Encounters.cast(p, a, root, id)
		return
	end
	if op == "gate" then
		Expedition.activate(p, a, root)
		return
	elseif op == "dismiss" then
		a.report = nil
	elseif op == "choose" and s.run and a.queue[1] then
		local drop = if type(id) == "number" then a.queue[1][id] else nil
		if id == 0 or (drop and R.award(s, drop, a.grip, M.catalog) > 0) then
			table.remove(a.queue, 1)
		else
			msg = "Освободи руку"
		end
	elseif op == "chest" and near and not next(a.grip) then
		a.storage = true
		effect = "storage"
	elseif op == "storage" and not s.run and not next(a.grip) then
		if now >= a.baseTime then
			a.baseTime = now + 0.4
			root.CFrame = CFrame.new(a.chest.Position + Vector3.new(-4, 2, 2))
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			a.arrived = true
		end
		a.storage = (root.Position - a.chest.Position).Magnitude <= M.distance
		if a.storage then
			effect = "storage"
		end
	elseif op == "close" then
		a.storage = false
	elseif op == "start" and not s.run and not next(a.grip) and M.depart(s) then
		a.storage = false
		Expedition.begin(a, root)
		effect = "start"
	elseif op == "move" and it then
		msg = M.move(s, it, dest, x, y, a.storage, a.grip)
	elseif (op == "quick" or op == "bind") and type(id) == "number" and id >= 1 and id <= 4 and id % 1 == 0 then
		if op == "quick" then
			msg = M.quick(s, id, a.grip)
		else
			s.bind[id] = if s.bind[id] == "L" then "R" else "L"
		end
	elseif it and (it.p ~= "store" and it.p ~= "inbox" or a.storage) and op == "delete" then
		M.remove(s, it)
	elseif it and s.run and it.p ~= "store" and it.p ~= "inbox" and op == "drop" then
		M.remove(s, it)
		pickup(
			{ k = it.k, n = it.n, origin = it.origin, variant = it.variant },
			root.Position + root.CFrame.LookVector * 2
		)
	elseif it and (it.p == "L" or it.p == "R") and not a.grip[it.p] and op == "use" then
		if it.k == "food" or it.k == "sun" or it.k == "moon" then
			a.gain = if it.k == "sun" then 30 elseif it.k == "moon" then 15 else 20
			effect = it.p
			M.consume(s, it)
		elseif it.k == "lamp" or it.k == "compass" then
			it.on = not it.on
		else
			msg = M.catalog[it.k].desc
		end
	else
		msg = "Недоступно"
	end
	s.rev += 1
	send(p, a, msg, effect)
end
local function join(p: Player)
	if sessions[p] then
		return
	end
	local index = 0
	local taken = {}
	for _, o in sessions do
		taken[o.index] = true
	end
	while taken[index] do
		index += 1
	end
	local center = Vector3.new(5 + index * 10, 1, -5)
	local chest = box("Storage_" .. p.UserId, Vector3.new(3.6, 2, 2), center, Color3.fromRGB(84, 46, 29))
	for _, x in { -1.25, 0, 1.25 } do
		local band =
			box("Brass", Vector3.new(0.23, 2.1, 2.1), center + Vector3.new(x, 0, 0), Color3.fromRGB(202, 148, 74))
		band.Material = Enum.Material.Metal
		band.Parent = chest
	end
	local a: any = {
		s = profiles[p.UserId] or M.new(),
		portal = {},
		queue = {},
		chest = chest,
		index = index,
		storage = false,
		grip = {},
		tokens = 24,
		last = os.clock(),
		baseTime = 0,
	}
	sessions[p] = a
	profiles[p.UserId] = a.s
	local function spawnChar(c: Model)
		local h = c:WaitForChild("Humanoid") :: Humanoid
		local root = c:WaitForChild("HumanoidRootPart") :: BasePart
		if p.Character ~= c then
			return
		end
		if index > 0 then
			root.CFrame = CFrame.new(center + Vector3.new(-4, 2, 2))
		end
		h.Died:Connect(function()
			if p.Character ~= c then
				return
			end
			if a.s.run then
				if c:GetAttribute("FallDeath") then
					a.cause = "Падение с высоты"
				end
				Expedition.finish(p, a, false, false, a.direct)
				a.direct = nil
				return
			end
			M.returnHome(a.s)
			a.s.rev += 1
			a.storage = false
			a.grip = {}
			send(p, a, nil, "reset")
		end)
		send(p, a)
	end
	p.CharacterAdded:Connect(spawnChar)
	if p.Character then
		task.spawn(spawnChar, p.Character)
	end
end
function Service.consumeArrival(p: Player): boolean
	local a = sessions[p]
	if not a or not a.arrived then
		return false
	end
	a.arrived = false
	return true
end
function Service.start(remote: RemoteEvent)
	event = remote
	Market.start(sessions, send, live)
	remote.OnServerEvent:Connect(input)
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(function(p)
		if sessions[p] then
			if sessions[p].s.run then
				Expedition.finish(p, sessions[p], false, true)
			end
			Market.unpair(p)
			Market.close(p)
			sessions[p].chest:Destroy()
			sessions[p] = nil
		end
	end)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Expedition.start(sessions, send, live, pickup)
	Encounters.start(sessions, send, live)
end
return Service

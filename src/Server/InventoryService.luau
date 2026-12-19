--!strict
local Players = game:GetService("Players")
local M = require(game.ReplicatedStorage.Shared.Inventory)
local R = require(game.ReplicatedStorage.Shared.RunRules)

local Market = require(script.Parent.Market)

local Bag = require(script.Parent.Bag)
local Service = {}
local store = if game:GetService("RunService"):IsStudio()
	then nil
	else game:GetService("DataStoreService"):GetDataStore("BezdushnyeHaven_01")
local profiles = require(script.Parent.Profiles).new(store, game.JobId, M.new)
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
	if op == "chest" and near and not next(a.grip) then
		a.storage = true
		effect = "storage"
	elseif op == "storage" and not s.run and not next(a.grip) then
		if now >= a.baseTime then
			a.baseTime = now + 0.4
			root.CFrame = CFrame.new(a.chest.Position + Vector3.new(0, 2, 4))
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
	elseif op == "stow" and it then
		msg = Bag.stow(M, s, it, a.grip)
	elseif op == "arrange" then
		msg = Bag.arrange(M, s)
	elseif op == "transfer" and it then
		msg = Bag.transfer(M, s, it, a.storage, a.grip)
	elseif op == "move" and it then
		msg = Bag.move(M, s, it, dest, x, y, a.storage, a.grip)
	elseif (op == "quick" or op == "bind") and type(id) == "number" and id >= 1 and id <= 4 and id % 1 == 0 then
		if op == "quick" then
			msg = M.quick(s, id, a.grip)
		else
			s.bind[id] = if s.bind[id] == "L" then "R" else "L"
		end
	elseif it and (it.p ~= "store" and it.p ~= "inbox" or a.storage) and op == "delete" then
		M.remove(s, it)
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
		msg = "Unavailable"
	end
	s.rev += 1
	send(p, a, msg, effect)
end
local busy: any = {}
local closing: any = {}
local function save(p: Player, a: any, release: boolean)
	if release then
		closing[p.UserId] = true
		while busy[p] do
			task.wait(0.1)
		end
	elseif busy[p] or closing[p.UserId] then
		return
	end
	busy[p] = true
	local ok, saved
	for i = 1, 3 do
		ok, saved = pcall(profiles.write, p.UserId, a.s, release)
		if ok then
			break
		end
		task.wait(i)
	end
	busy[p] = nil
	if ok and saved then
		a.saved = os.clock()
	elseif release then
		warn("Inventory save failed", p.UserId)
	elseif ok or os.clock() - a.saved > 105 then
		p:Kick("Storage disconnected. Please rejoin.")
	end
	if release then
		closing[p.UserId] = nil
	end
end
local function join(p: Player)
	if sessions[p] then
		return
	end
	while closing[p.UserId] do
		task.wait(0.2)
	end
	local ok, state = pcall(profiles.open, p.UserId)
	if not ok or not state then
		p:Kick("Storage is unavailable. Please try again later.")
		return
	end
	if p.Parent ~= Players then
		pcall(profiles.write, p.UserId, state, true)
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
	local center = Vector3.new(
		2.5 + (if index % 10 % 2 == 0 then 1 else -1) * math.floor((index % 10 + 1) / 2) * 5,
		1.1,
		28 + math.floor(index / 10) * 10
	)
	local chest = box("Storage_" .. p.UserId, Vector3.new(3.6, 2, 2), center, Color3.fromRGB(84, 46, 29))
	chest.Transparency = 1
	require(script.Parent.ImportedArt).place(chest, "Locker", chest.CFrame, 1)
	local a: any = {
		s = state,
		saved = os.clock(),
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

	local function spawnChar(c: Model)
		local h = c:WaitForChild("Humanoid") :: Humanoid
		local root = c:WaitForChild("HumanoidRootPart") :: BasePart
		if p.Character ~= c then
			return
		end

		h.Died:Connect(function()
			if p.Character ~= c then
				return
			end

			a.s.rev += 1
			a.storage = false
			a.grip = {}
			a.portal = {}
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
	local function leave(p: Player)
		if sessions[p] then
			Market.unpair(p)
			Market.close(p)
			sessions[p].chest:Destroy()
			local a = sessions[p]
			sessions[p] = nil
			save(p, a, true)
		end
	end
	Players.PlayerRemoving:Connect(leave)
	game:BindToClose(function()
		for p in sessions do
			task.spawn(leave, p)
		end
		while next(sessions) or next(closing) do
			task.wait(0.1)
		end
	end)
	if store then
		task.spawn(function()
			while task.wait(40) do
				for p, a in sessions do
					task.spawn(save, p, a, false)
				end
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		join(p)
	end
end
return Service

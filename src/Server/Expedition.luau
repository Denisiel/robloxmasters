--!strict
local R = require(game.ReplicatedStorage.Shared.RunRules)
local M = require(game.ReplicatedStorage.Shared.Inventory)
local Tween = game:GetService("TweenService")
local Run = game:GetService("RunService")
local E: any = { zones = {} }
local V = Vector3.new
local C = Color3.fromRGB
local brass = C(191, 133, 66)
local dark = C(42, 36, 39)
local sessions: any
local notify: any
local live: any
local function part(parent: Instance, name: string, size: Vector3, pos: Vector3, color: Color3, solid: boolean): Part
	local o = Instance.new("Part")
	o.Name = name
	o.Size = size
	o.Position = pos
	o.Anchored = true
	o.Color = color
	o.Material = Enum.Material.Slate
	o.CanCollide = solid
	o.CanTouch = false
	o.CanQuery = solid
	if solid then
		o:AddTag("Climbable")
	end
	o.Parent = parent
	return o
end
E.part = part
local function portal(z: any, side: number)
	local spot = z.base + V(side * 17, 48, -75)
	assert(R.eligible(spot.Y - z.base.Y))
	local model = Instance.new("Model")
	model.Name = "Gate"
	model.Parent = z.folder
	local slab = part(model, "Portal", V(12, 15, 1), spot + V(0, 7.5, 0), C(35, 31, 45), true)
	slab:SetAttribute("Portal", z.index)
	for i = -1, 1, 2 do
		part(model, "Jamb", V(1, 15, 1.3), spot + V(i * 5.5, 7.5, 0), brass, false)
		part(model, "Inlay", V(0.16, 12, 0.1), spot + V(i * 4.5, 7, 0.54), brass, false)
	end
	for _, h in { 1, 14 } do
		part(model, "Lintel", V(12, 0.65, 1.3), spot + V(0, h, 0), brass, false)
	end
	for i = 0, 3 do
		local d = part(model, "Seal", V(3.6, 0.33, 0.2), spot + V(0, 7.5, 0.65), brass, false)
		d.CFrame *= CFrame.Angles(0, 0, math.pi / 4 + i * math.pi / 2) * CFrame.new(0, 1.8, 0)
	end
	z.gate = slab
	z.side = side
	z.closing = nil
end
local function build(index: number)
	local folder = Instance.new("Folder")
	folder.Name = "Ascent" .. index
	folder.Parent = workspace
	local base = V(R.origin(index), 0, 0)
	local z: any = { folder = folder, index = index, base = base, created = os.clock() }
	E.zones[index] = z
	local stone = if index == 1 then C(79, 66, 61) else C(63, 95, 119)
	local trim = if index == 1 then brass else C(167, 212, 218)
	part(folder, "Landing", V(30, 3, 18), base + V(0, -1.5, 5), stone, true)
	for j = 1, 10 do
		local pos = base + V(0, j * 6, -9 * j)
		local w = if j == 8 then 52 elseif j == 10 then 30 else 16
		local offset = if w == 16 then math.random(-3, 3) else 0
		local top = pos + V(offset, 0, 0)
		part(folder, "Ledge" .. j, V(w, 4, 9), top - V(0, 2, 0), stone, true)
		part(folder, "Edge", V(w, 0.28, 0.15), top + V(0, -0.2, 4.52), trim, false)
		for _, side in { -1, 1 } do
			local x = side * (w / 2 - 1)
			part(folder, "Beam", V(0.8, 5, 0.9), top + V(x, -2.55, 4.25), dark, false)
			part(folder, "Bolt", V(0.4, 0.4, 0.2), top + V(x, -1, 4.77), trim, false)
		end
		if j % 2 == 0 then
			local sign = if j % 4 == 0 then -1 else 1
			local pier = pos + V(sign * 34, -15, 0)
			part(folder, "Pillar", V(8, 56, 8), pier, dark, true)
			for _, h in { -8, 10, 26 } do
				part(folder, "Band", V(8.5, 0.6, 8.5), pier + V(0, h, 0), trim, false)
			end
		end
	end
	for j = 1, 22 do
		local x = (if j % 2 == 0 then 1 else -1) * math.random(46, 72)
		local rock = part(folder, "Spire", V(14, math.random(60, 160), 19), base + V(x, -10, -j * 6), stone, false)
		rock.CFrame *= CFrame.Angles(0, math.random(), 0.1)
	end
	part(folder, "Terrace", V(38, 3, 35), base + V(0, 58.5, -112), stone, true)
	local cloud = part(folder, "Veil", V(20, 12, 3), base + V(0, 66, -127), C(224, 217, 201), false)
	cloud.Transparency = if index < #R.names then 0.38 else 1
	portal(z, if math.random() < 0.5 then -1 else 1)
	return z
end
local function travel(a: any, root: BasePart, pos: Vector3)
	a.arrived = true
	a.grip = {}
	a.portal = {}
	root.CFrame = CFrame.new(pos)
	root.AssemblyLinearVelocity = V(0, 0, 0)
	root.AssemblyAngularVelocity = V(0, 0, 0)
	a.destination = pos
end
function E.begin(a: any, root: BasePart)
	a.lastPos = nil
	a.direct = nil
	a.alert = nil
	a.stats = { height = 0, zone = 1, mobs = 0, players = 0, xp = 0, coins = 0 }
	a.queue = {}
	a.report = nil
	a.cause = nil
	a.runId = (a.runId or 0) + 1
	travel(a, root, E.zones[1].base + V(0, 3, 6))
end
local function pack(a: any, loot: any, pos: Vector3)
	local z = E.zones[a.stats.zone]
	local pt = a.lastFloor or z.base
	local shortest = math.huge
	for _, o in z.folder:GetChildren() do
		if o:IsA("BasePart") and (o.Name:match("^Ledge") or o.Name == "Landing" or o.Name == "Terrace") then
			local d = (o.Position - pos).Magnitude
			if d < shortest then
				shortest = d
				pt = o.Position + V(0, o.Size.Y / 2, 0)
			end
		end
	end
	local bag = part(z.folder, "LostPack", V(2, 1.6, 1), pt + V(0, 0.85, 0), brass, false)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Открыть"
	prompt.ObjectText = "Потерянный рюкзак"
	prompt.MaxActivationDistance = 7
	local anchor = Instance.new("Attachment", bag)
	anchor.Position = V(0, 2.6, 0)
	prompt.Parent = anchor
	local taken = false
	prompt.Triggered:Connect(function(p)
		local b = sessions[p]
		local r = live(p)
		if
			taken
			or not bag.Parent
			or not b
			or b.stats == nil
			or b.stats.zone ~= z.index
			or not b.s.run
			or not r
			or (r.Position - bag.Position).Magnitude > 7
		then
			return
		end
		taken = true
		bag:Destroy()
		table.insert(b.queue, loot)
		b.s.rev += 1
		notify(p, b)
	end)
	game:GetService("Debris"):AddItem(bag, 600)
end
function E.finish(p: Player, a: any, success: boolean, disconnect: boolean?, killer: any?)
	local s = a.s
	local loot = R.finish(s, success, os.time())
	if not loot then
		return false
	end
	local r = live(p)
	a.storage = false
	a.queue = {}
	a.grip = {}
	a.portal = {}
	if success and r then
		local stat = table.clone(a.stats)
		stat.loot = loot
		a.report = stat
		travel(a, r, a.chest.Position + V(-4, 2, 2))
	elseif #loot > 0 then
		if killer and sessions[killer] and sessions[killer].s.run then
			local k = sessions[killer]
			table.insert(k.queue, loot)
			k.s.rev += 1
			notify(killer, k)
		else
			pack(a, loot, a.lastPos or E.zones[a.stats.zone].base)
		end
	end
	s.rev += 1
	if not disconnect then
		notify(
			p,
			a,
			if success then nil else a.cause or "Срыв в бездну",
			if success then "success" else "death"
		)
	end
	return true
end
function E.activate(p: Player, a: any, r: BasePart)
	if not a.s.run then
		return
	end
	local z = E.zones[a.stats.zone]
	if z.closing and os.clock() >= z.closing then
		return
	end
	local ok = false
	for hand, o in a.portal do
		if a.grip[hand] and o == z.gate and (o:GetClosestPointOnSurface(r.Position) - r.Position).Magnitude <= 17 then
			ok = true
		end
	end
	if not ok then
		return
	end
	if not z.closing then
		z.closing = os.clock() + R.portalSeconds
		local old = z.gate.Parent
		for _, o in old:GetChildren() do
			if o:IsA("BasePart") then
				Tween:Create(o, TweenInfo.new(R.portalSeconds), { Transparency = 0.92 }):Play()
			end
		end
		task.delay(R.portalSeconds, function()
			if E.zones[z.index] ~= z then
				return
			end
			old:Destroy()
			portal(z, -z.side)
		end)
	end
	E.finish(p, a, true)
end
local function broadcastRare()
	for p, a in sessions do
		if a.s.run then
			notify(p, a, nil, "rare")
		end
	end
end
function E.claimRare(index: number)
	if E.rare == index then
		E.rare = nil
		broadcastRare()
	end
end
function E.start(all: any, send: any, getRoot: any, spawnLoot: any)
	sessions = all
	notify = send
	live = getRoot
	local function setup(i: number)
		local z = build(i)
		for _, j in { 0, 3, 6, 9 } do
			local pt = z.base + V(2, j * 6, if j == 0 then 3 else -9 * j)
			spawnLoot(
				{ zone = i, k = if j % 2 == 0 then "ore" else "rope", n = if j == 0 then 8 else 2 },
				pt + V(0, 1, 0),
				z.folder
			)
		end
	end
	for i = 1, #R.names do
		setup(i)
	end
	local last = 0
	local nextRare = os.clock() + math.random(20, 40)
	Run.Heartbeat:Connect(function()
		local now = os.clock()
		local empty = { true, true }
		for p, a in sessions do
			local r = live(p)
			if not r or not a.s.run then
				continue
			end
			local st = a.stats
			local z = E.zones[st.zone]
			empty[st.zone] = false
			local pos = r.Position - z.base
			a.lastPos = r.Position
			st.height = math.max(st.height, (st.zone - 1) * R.height + math.clamp(pos.Y - 2.2, 0, R.height))
			if pos.Y < -24 then
				a.cause = "Срыв в бездну"
				(r.Parent :: any).Humanoid.Health = 0
			elseif st.zone < #R.names and pos.Z < -125 and math.abs(pos.X) < 11 and pos.Y >= 59 then
				st.zone += 1
				travel(a, r, E.zones[st.zone].base + V(0, 3, 6))
				a.s.rev += 1
				send(p, a, nil, "transition")
			end
		end
		if now - last >= 5 then
			last = now
			if not E.rare and now >= nextRare then
				local i = math.random(1, #R.names)
				local z = E.zones[i]
				local j = math.random(4, 7)
				E.rare = i
				spawnLoot({ k = "relic", zone = i, rare = true, n = 1 }, z.base + V(-2, j * 6 + 1, -9 * j), z.folder)
				broadcastRare()
				nextRare = now + math.random(90, 160)
			end
			for i, z in E.zones do
				if empty[i] and not z.closing and now - z.created >= 180 then
					E.claimRare(i)
					z.folder:Destroy()
					setup(i)
				end
			end
		end
	end)
end
return E

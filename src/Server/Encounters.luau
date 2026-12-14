--!strict
local E = require(script.Parent.Expedition)
local R = require(game.ReplicatedStorage.Shared.RunRules)
local M = require(game.ReplicatedStorage.Shared.Inventory)
local Debris = game:GetService("Debris")
local tween = game:GetService("TweenService")
local V = Vector3.new
local C = Color3.fromRGB
local A: any = {}
local all: any
local live: any
local send: any
local specs = {
	{
		hp = 50,
		damage = 10,
		xp = 10,
		coins = 10,
		chance = 0.2,
		items = { "ore", "rope" },
		names = {
			"Искра",
			"Иней",
		},
	},
	{
		hp = 120,
		damage = 20,
		xp = 25,
		coins = 25,
		chance = 0.4,
		items = { "gear", "food" },
		names = { "Страж шахт", "Страж льда" },
	},
	{
		hp = 800,
		damage = 30,
		xp = 200,
		coins = 150,
		chance = 1,
		items = { "relic", "relic" },
		names = { "Сердце шахты", "Белая тень" },
	},
}
local function clear(p: Player, origin: Vector3, target: Vector3)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { p.Character :: Model }
	params.RespectCanCollide = true
	return workspace:Raycast(origin, target - origin, params) == nil
end
local function spawnSpirit(z: any, b: any)
	local model = Instance.new("Model")
	model.Name = b.spec.names[z.index]
	model.Parent = z.folder
	local color = if z.index == 1 then C(255, 176, 68) else C(95, 222, 247)
	local k = b.kind * 0.3 + 0.6
	local function shape(name: string, dim: Vector3, pos: Vector3, tint: Color3)
		return E.part(model, name, dim * k, b.home + pos * k, tint, false)
	end
	local core = shape("Spirit", V(2, 2, 2), V(0, 0, 0), C(44, 34, 52))
	core.Shape = Enum.PartType.Ball
	model.PrimaryPart = core
	for i = 0, 3 do
		local rib = shape("Orbit", V(2, 0.14, 0.12), V(0, 0, 0), color)
		rib.CFrame *= CFrame.Angles(0, 0, math.pi / 4 + i * math.pi / 2) * CFrame.new(0, k, 0)
	end
	shape("Eye", V(0.55, 0.72, 0.35), V(0, 0, 0.91), color).Material = Enum.Material.Neon
	for i = -1, 1, 2 do
		shape("Wing", V(0.4, 1.3, 0.52), V(i * 1.6, 0.25, 0), color).CFrame *= CFrame.Angles(0, 0, -i * 0.45)
	end
	local bar = Instance.new("BillboardGui")
	bar.Size = UDim2.fromOffset(154, 22)
	bar.StudsOffset = V(0, 1.85 * k, 0)
	bar.MaxDistance = 46
	bar.Parent = core
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 1)
	title.BackgroundColor3 = C(34, 24, 24)
	title.BackgroundTransparency = 0.22
	title.TextColor3 = color
	title.Font = Enum.Font.GothamMedium
	title.TextSize = 13
	title.Parent = bar
	Instance.new("UICorner", title)
	b.model = model
	b.core = core
	b.hp = b.spec.hp
	b.label = title
	b.hits = {}
	b.nextHit = os.clock() + 2
	b.target = nil
	b.pos = b.home
	title.Text = model.Name .. "   " .. b.hp
end
local function reward(z: any, b: any)
	b.model:Destroy()
	b.model = nil
	b.after = os.clock() + 60
	for p, runId in b.hits do
		local a = all[p]
		if not a or not a.s.run or a.runId ~= runId or a.stats.zone ~= z.index or not live(p) then
			continue
		end
		local d = b.spec
		a.stats.mobs += 1
		a.stats.coins += d.coins
		a.stats.xp += d.xp
		a.s.coins += d.coins
		a.s.xp += d.xp
		if math.random() < d.chance then
			local item = { k = d.items[z.index], n = 1, origin = z.index }
			if R.award(a.s, item, a.grip, M.catalog) == 0 then
				table.insert(a.queue, { item })
			end
		end
		a.s.rev += 1
		send(p, a, "+" .. d.coins .. " мон.    +" .. d.xp .. " опыта")
	end
	b.hits = {}
end
function A.cast(p: Player, a: any, r: BasePart, aim: any)
	if
		not a.s.run
		or typeof(aim) ~= "Vector3"
		or not (math.abs(aim.Magnitude - 1) < 0.01)
		or os.clock() < (a.cast or 0)
	then
		return
	end
	if (a.grip.L or M.at(a.s, "L")) and (a.grip.R or M.at(a.s, "R")) then
		send(p, a, "Освободи руку")
		return
	end
	a.cast = os.clock() + 1 / 1.5
	local z = E.zones[a.stats.zone]
	local origin = r.Position + V(0, 1.4, 0)
	local score = -2
	local choice = nil
	for _, b in z.spirits or {} do
		if not b.model then
			continue
		end
		local delta = b.pos - origin
		local dot = delta.Unit:Dot(aim)
		if
			delta.Magnitude <= 150
			and dot > score
			and dot > math.cos(math.atan(1.7 * b.kind / math.max(1, delta.Magnitude)) + 0.065)
			and clear(p, origin, b.pos)
		then
			score = dot
			choice = b
		end
	end
	local rival = nil
	for q, t in all do
		if p == q or q == a.partner or not t.s.run or t.stats.zone ~= a.stats.zone then
			continue
		end
		local other = live(q)
		if not other then
			continue
		end
		local d = other.Position + V(0, 1, 0) - origin
		local dot = d.Unit:Dot(aim)
		if
			d.Magnitude <= 150
			and dot > score
			and dot > math.cos(math.atan(1.25 / math.max(1, d.Magnitude)) + 0.025)
		then
			local filter = RaycastParams.new()
			filter.FilterDescendantsInstances = { p.Character :: Model }
			local hit = workspace:Raycast(origin, d, filter)
			if not hit or hit.Instance:IsDescendantOf(q.Character) then
				rival = q
				score = dot
			end
		end
	end
	if rival then
		local victim = all[rival]
		local h = rival.Character:FindFirstChildOfClass("Humanoid")
		if h and h.Health > 0 then
			if h.Health <= 25 then
				victim.cause = p.Name
				victim.direct = p
				a.stats.players += 1
				a.s.rivals = a.s.rivals or {}
				if os.clock() >= (a.s.rivals[rival.UserId] or 0) then
					a.s.rivals[rival.UserId] = os.clock() + 1800
					a.s.xp += 50
					a.stats.xp += 50
					send(p, a, "+50 опыта")
				end
			end
			h.Health = math.max(0, h.Health - 25)
		end
		return
	end
	if not choice then
		return
	end
	local b = choice
	b.hp -= 25
	b.hits[p] = a.runId
	b.label.Text = b.model.Name .. "   " .. math.max(0, b.hp)
	local fx = E.part(z.folder, "Pulse", V(1, 1, 1), b.pos, C(255, 228, 167), false)
	fx.Shape = Enum.PartType.Ball
	fx.Material = Enum.Material.Neon
	tween:Create(fx, TweenInfo.new(0.3), { Size = V(5, 5, 5), Transparency = 1 }):Play()
	Debris:AddItem(fx, 0.32)
	if b.hp <= 0 then
		reward(z, b)
	end
end
local function step(z: any, b: any, now: number, dt: number)
	local nearest = math.huge
	local chosen = nil
	for p, a in all do
		local root = live(p)
		if not root then
			continue
		end
		if not b.model and (root.Position - b.home).Magnitude < 50 then
			return
		end
		if not a.s.run or a.stats.zone ~= z.index then
			continue
		end
		local dist = (root.Position - (b.pos or b.home)).Magnitude
		if dist < nearest and dist <= (if p == b.target then 70 else 35) then
			nearest = dist
			chosen = p
		end
	end
	if not b.model then
		if now >= b.after then
			spawnSpirit(z, b)
		end
		return
	end
	b.target = chosen
	local r = if chosen then live(chosen) else nil
	local goal = if r then r.Position + V(0, 1.4, 0) else b.home
	local delta = goal - b.pos
	local distance = delta.Magnitude
	local gap = if r then 4.65 else 0
	if r and distance < gap - 0.1 and distance > 0.05 then
		local away = b.pos - delta.Unit * math.min(12 * dt, gap - distance)
		if clear(chosen, b.pos, away) then
			b.pos = away
		end
	end
	if distance > gap + 0.05 then
		local nextPos = b.pos + delta.Unit * math.min(20 * dt, distance - gap)
		if r and not clear(chosen, b.pos, nextPos) then
			nextPos = b.pos + V(0, 14 * dt, 0)
		end
		b.pos = nextPos
	end
	local pos = b.pos + V(0, math.sin(now * 3) * 0.28, 0)
	b.model:PivotTo(CFrame.lookAt(pos, if r and distance > 0.2 then goal else pos + V(0, 0, 1)))
	if r and distance <= 5 and now >= b.nextHit and clear(chosen, b.pos, goal) then
		b.nextHit = now + 2
		local h = r.Parent:FindFirstChildOfClass("Humanoid")
		if h then
			if h.Health <= b.spec.damage then
				all[chosen].cause = b.model.Name
			end
			h.Health = math.max(0, h.Health - b.spec.damage)
		end
	end
end
function A.start(sessions: any, notify: any, getRoot: any)
	all = sessions
	send = notify
	live = getRoot
	local last = os.clock()
	game:GetService("RunService").Heartbeat:Connect(function()
		local now = os.clock()
		local dt = now - last
		if dt < 0.05 then
			return
		end
		last = now
		for _, z in E.zones do
			if not z.spirits then
				z.spirits = {}
				for i, offset in { V(-6, 24, -28), V(6, 42, -55), V(0, 66, -110) } do
					table.insert(z.spirits, {
						kind = i,
						spec = specs[i],
						home = z.base + offset,
						after = if i == 3 then now + math.random(14, 22) else now,
					})
				end
			end
			local boss = z.spirits[3]
			if not boss.model and now < boss.after then
				for p, a in all do
					if a.s.run and a.stats.zone == z.index and a.alert ~= boss.after then
						a.alert = boss.after
						send(
							p,
							a,
							R.names[z.index]
								.. "  ·  "
								.. math.floor(boss.home.X)
								.. ", 66, −110  ·  "
								.. math.ceil(boss.after - now)
								.. " с",
							"boss"
						)
					end
				end
			end
			for _, b in z.spirits do
				step(z, b, now, math.min(dt, 0.1))
			end
		end
	end)
end
return A

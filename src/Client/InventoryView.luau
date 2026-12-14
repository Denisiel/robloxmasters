--!strict
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local player = Players.LocalPlayer
local M = require(game.ReplicatedStorage.Shared.Inventory)
local keys = require(script.Parent:WaitForChild("InputBindings"))
local remote = game.ReplicatedStorage:WaitForChild("ClimbRemotes"):WaitForChild("InventoryAction") :: RemoteEvent
local V: any = { open = false }
local s: any = nil
local hands: any = {}
local gui: ScreenGui
local stage: Frame
local layer: Frame
local blur: BlurEffect
local hint: TextLabel
local ghost: Frame? = nil
local dragging: any = nil
local zones: { any } = {}
local scale = 1
local cx = 520
local cy = 334
local note = ""
local untilTime = 0
local chatEnabled = false
local starterGui = game:GetService("StarterGui")
local handLabels: { [string]: TextLabel } = {}
local previewSide = "L"
local lamp: PointLight? = nil
local compass: Frame? = nil
local rgb = Color3.fromRGB
local cream = rgb(255, 235, 199)
local gold = rgb(212, 162, 94)
local bronze = rgb(121, 87, 56)
local earth = rgb(43, 31, 26)
local ink = rgb(23, 17, 17)
local green = rgb(108, 210, 150)
local red = rgb(238, 115, 91)
local xy = UDim2.fromOffset
local function rect(
	p: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	r: number?,
	border: Color3?,
	angle: number?
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = xy(x, y)
	f.Size = xy(w, h)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Rotation = angle or 0
	if r then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, r)
		c.Parent = f
	end
	if border then
		local b = Instance.new("UIStroke")
		b.Color = border
		b.Thickness = 1.5
		b.Parent = f
	end
	f.Parent = p
	return f
end
local function txt(p: Instance, x: number, y: number, w: number, str: string, n: number, col: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = xy(x, y)
	l.Size = xy(w, n + 8)
	l.BackgroundTransparency = 1
	l.Text = str
	l.Font = Enum.Font.GothamBold
	l.TextSize = n
	l.TextColor3 = col
	l.Parent = p
	return l
end
local function ring(p: Instance, x: number, y: number, d: number, col: Color3, th: number)
	local c = rect(p, x, y, d, d, ink, d, col)
	c.BackgroundTransparency = 1
	(c:FindFirstChildOfClass("UIStroke") :: UIStroke).Thickness = th
	return c
end
local function icon(p: Instance, it: any, x: number, y: number, z: number): Frame
	local f = rect(p, x, y, 60, 60, ink)
	f.BackgroundTransparency = 1
	local u = Instance.new("UIScale")
	u.Scale = z
	u.Parent = f
	local function a(xx: number, yy: number, w: number, h: number, c: Color3, r: number?, rot: number?)
		return rect(f, xx, yy, w, h, c, r, nil, rot)
	end
	if it.k == "lamp" then
		ring(f, 30, 10, 14, gold, 3)
		a(30, 33, 32, 34, bronze, 6)
		a(30, 32, 24, 28, rgb(250, 166, 63), 4)
		a(30, 34, 11, 18, cream, 8)
		a(30, 16, 38, 7, gold, 3)
		a(30, 51, 40, 7, gold, 3)
		a(30, 33, 3, 29, bronze)
	elseif it.k == "rope" then
		for i = 0, 3 do
			ring(f, 22 + i * 5, 29, 34, if i % 2 == 0 then bronze else gold, 4)
		end
		a(30, 29, 9, 38, cream, 4)
		a(48, 46, 5, 21, gold, 2, -32)
	elseif it.k == "compass" then
		a(30, 30, 49, 49, gold, 30)
		a(30, 30, 42, 42, ink, 25)
		ring(f, 30, 30, 36, bronze, 1)
		a(25, 38, 6, 20, cream, 1, 32)
		a(35, 22, 6, 20, red, 1, 32)
		a(30, 30, 8, 8, gold, 6)
	elseif it.k == "ore" then
		a(16, 35, 16, 25, bronze, 3, -32)
		a(41, 35, 17, 30, gold, 3, 40)
		a(29, 28, 25, 37, rgb(238, 141, 42), 4, 22)
		a(26, 23, 7, 23, cream, 2, 22)
	elseif it.k == "gear" then
		for i = 0, 3 do
			a(30, 30, 11, 50, bronze, 2, i * 45)
		end
		a(30, 30, 37, 37, gold, 22)
		a(30, 30, 19, 19, ink, 12)
	elseif it.k == "food" then
		a(30, 30, 39, 45, rgb(169, 91, 49), 6)
		a(30, 30, 37, 21, cream, 2)
		a(30, 30, 10, 10, bronze, 1, 45)
		a(30, 10, 43, 6, gold, 2)
		a(30, 50, 43, 6, gold, 2)
	elseif it.k == "key" then
		ring(f, 14, 30, 20, gold, 5)
		a(39, 30, 34, 6, gold, 2)
		a(53, 35, 6, 14, gold, 1)
		a(43, 34, 5, 9, gold, 1)
	else
		a(30, 30, 36, 36, rgb(12, 9, 10), 4, 45)
		txt(f, 30, 30, 30, "?", 24, gold)
	end
	return f
end
local function send(op: string, id: number?, dest: string?, x: number?, y: number?)
	if s then
		remote:FireServer(s.rev, op, id, dest, x, y)
	end
end
local function zone(k: string, x: number, y: number, w: number, h: number, it: any?, i: number?)
	table.insert(zones, { k = k, x = x, y = y, w = w, h = h, it = it, i = i })
end
local function hit(): (any, number, number)
	local mouse = UIS:GetMouseLocation()
	local v = (mouse - workspace.CurrentCamera.ViewportSize / 2) / scale + Vector2.new(520, 350)
	local x, y = math.round(v.X), math.round(v.Y)
	for i = #zones, 1, -1 do
		local t = zones[i]
		if math.abs(x - t.x) <= t.w / 2 and math.abs(y - t.y) <= t.h / 2 then
			return t, x, y
		end
	end
	if (x - cx) ^ 2 + (y - cy) ^ 2 <= M.radius ^ 2 then
		return { k = "bag", it = M.at(s, "bag", x - cx, y - cy) }, x, y
	end
	return nil, x, y
end
local function chip(it: any, x: number, y: number, w: number, h: number)
	local d = M.catalog[it.k]
	local safe = s.run and it.safe > 0 and it.p ~= "L" and it.p ~= "R"
	local c = rect(stage, x, y, w, h, rgb(59, 42, 32), 8, if safe then green else bronze)
	icon(c, it, w / 2, h / 2, math.min(w, h) / 72)
	if it.n > 1 then
		local tag = rect(c, w - 9, h - 7, 25, 18, ink, 5)
		txt(tag, 12, 9, 24, tostring(it.n), 13, cream)
	end
	if it.on then
		rect(c, 8, 8, 6, 6, gold, 4)
	end
end
local function button(k: string, x: number, y: number, w: number, str: string)
	local b = rect(stage, x, y, w, 38, earth, 7, bronze)
	txt(b, w / 2, 19, w, str, 14, cream)
	zone(k, x, y, w, 38)
end
local function rebuild()
	stage:ClearAllChildren()
	table.clear(handLabels)
	table.clear(zones)
	ghost = nil
	local u = Instance.new("UIScale")
	u.Scale = scale
	u.Parent = stage
	layer:ClearAllChildren()
	if lamp then
		lamp:Destroy()
		lamp = nil
	end
	compass = nil
	if not s then
		return
	end
	for _, side in { "L", "R" } do
		local it = M.at(s, side)
		if it then
			if not V.open then
				local held = icon(layer, it, 0, 0, 1.35)
				held.Position = UDim2.fromScale(if side == "L" then 0.25 else 0.75, 0.86)
				if it.k == "compass" and it.on then
					compass = held
				end
			end
			if it.k == "lamp" and it.on and player.Character then
				local light = Instance.new("PointLight")
				light.Color = cream
				light.Range = 25
				light.Brightness = 2
				light.Parent = player.Character:FindFirstChild("HumanoidRootPart")
				lamp = light
			end
		end
	end
	if not V.open then
		return
	end
	cx = if s.storage then 706 else 520
	local outer = rect(stage, cx, cy, 400, 400, ink, 200, gold)
	outer.BackgroundTransparency = 0.05
	ring(stage, cx, cy, 380, bronze, 1)
	for i = 0, 59 do
		local a = i * math.pi / 30
		rect(
			stage,
			cx + 194 * math.cos(a),
			cy + 194 * math.sin(a),
			if i % 5 == 0 then 8 else 3,
			1,
			gold,
			nil,
			nil,
			i * 6
		)
	end
	ring(stage, cx, cy, 326, rgb(65, 46, 32), 1)
	ring(stage, cx, cy, 86, rgb(70, 50, 35), 1)
	rect(stage, cx, cy, 24, 24, earth, 2, bronze, 45)
	for _, sign in { -1, 1 } do
		rect(stage, cx + sign * 135, 64, 100, 1, bronze)
		rect(stage, cx + sign * 83, 64, 6, 6, gold, 1, nil, 45)
	end
	txt(stage, cx, 64, 180, "РЮКЗАК", 26, cream)
	txt(
		stage,
		cx,
		96,
		460,
		if s.run then "ВЫЛАЗКА    /    Зелёный контур — защита" else "ПОДГОТОВКА",
		13,
		gold
	)
	for i = 1, 4 do
		local x = cx + (if i % 2 == 1 then -207 else 207)
		local y = cy + (if i < 3 then -142 else 142)
		local k = tostring(i)
		local it = M.at(s, k)
		rect(stage, x, y, 82, 82, ink, 13, bronze)
		if it then
			chip(it, x, y, 72, 72)
		else
			txt(stage, x, y, 56, "+", 25, bronze)
		end
		zone(k, x, y, 82, 82, it)
		local badge = rect(stage, x - 32, y - 34, 26, 26, earth, 7, gold)
		txt(badge, 13, 13, 24, k, 15, cream)
		local bind = rect(stage, x, y + 51, 65, 21, ink, 5, bronze)
		txt(bind, 32, 10, 62, if s.bind[i] == "L" then "ЛКМ" else "ПКМ", 12, gold)
		zone("bind", x, y + 51, 65, 22, nil, i)
	end
	local index = 0
	if s.storage then
		rect(stage, 202, 337, 344, 456, ink, 18, bronze)
		txt(stage, 202, 151, 320, "ХРАНИЛИЩЕ", 21, cream)
		txt(stage, 202, 181, 320, "Перетащи вещи в рюкзак и обратно", 13, gold)
		zone("store", 202, 337, 344, 456)
	end
	for _, it in s.items do
		local d = M.catalog[it.k]
		if it.p == "bag" then
			chip(it, cx + it.x, cy + it.y, d.w - 2, d.h - 2)
		elseif it.p == "store" and s.storage then
			local x = 100 + index % 3 * 102
			local y = 252 + math.floor(index / 3) * 103
			chip(it, x, y, 88, 88)
			zone("store", x, y, 88, 88, it)
			index += 1
		end
	end
	for i, side in { "L", "R" } do
		local x = cx + (if i == 1 then -91 else 91)
		local it = M.at(s, side)
		local card = rect(stage, x, 574, 173, 46, ink, 7, bronze)
		txt(card, 28, 23, 50, if i == 1 then "ЛКМ" else "ПКМ", 13, gold)
		handLabels[side] = txt(
			card,
			110,
			23,
			119,
			if it
				then M.catalog[it.k].name
				elseif hands[side] and hands[side].state == "Gripping" then "Хват"
				else "Свободна",
			14,
			cream
		)
		zone(side, x, 574, 173, 46, it)
	end
	if not s.run then
		button("base", 121, 54, 158, "К сундуку")
		button("storage", cx - 103, 627, 194, if s.storage then "Скрыть сундук" else "Хранилище")
		button("start", cx + 103, 627, 194, "Начать вылазку  →")
	end
	button("exit", 985, 54, 38, "×")
	hint = txt(stage, 520, 681, 1010, "", 16, cream)
end
local function resize()
	local v = workspace.CurrentCamera.ViewportSize
	scale = math.min(v.X / 1050, v.Y / 710, 1.35)
	local u = stage:FindFirstChildOfClass("UIScale")
	if u then
		u.Scale = scale
	end
end
local function toggle(value: boolean)
	if value ~= V.open then
		if value then
			chatEnabled = starterGui:GetCoreGuiEnabled(Enum.CoreGuiType.Chat)
			starterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
		elseif chatEnabled then
			starterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
		end
	end
	V.open = value
	dragging = nil
	untilTime = 0
	player:SetAttribute("BagOpen", value)
	stage.Visible = value
	blur.Size = if value then 15 else 0
	local cross = player.PlayerGui:FindFirstChild("Crosshair")
	if cross then
		(cross :: ScreenGui).Enabled = not value
	end
	if not value and s and s.storage then
		send("close")
	end
	resize()
	rebuild()
end
function V.held(side: string): any
	return s and M.at(s, side)
end
local function move(it: any, t: any, x: number, y: number)
	if not t then
		return
	end
	send("move", it.id, t.k, x - cx, y - cy)
end
function V.input(side: string, state: Enum.UserInputState): boolean
	if not s then
		return V.open
	end
	if state ~= Enum.UserInputState.Begin then
		if dragging and dragging.side == side then
			local t, x, y = hit()
			local drag = dragging
			dragging = nil
			if state == Enum.UserInputState.End and t then
				if t.it == drag.it and (Vector2.new(x, y) - drag.start).Magnitude < 6 then
					send("move", drag.it.id, side, 0, 0)
				else
					move(drag.it, t, x, y)
				end
			end
		end
		return false
	end
	local held = V.held(side)
	if not V.open then
		if held then
			send("use", held.id)
			return true
		end
		return false
	end
	local t, x, y = hit()
	if not t then
		return true
	end
	if t.k == "exit" then
		toggle(false)
	elseif t.k == "bind" then
		send("bind", t.i)
	elseif t.k == "storage" or t.k == "start" or t.k == "base" then
		send(t.k)
	elseif t.k == "L" or t.k == "R" then
		previewSide = t.k
	elseif hands[side].state == "Gripping" or dragging then
		return true
	elseif held then
		move(held, t, x, y)
	elseif t.it then
		if s.storage then
			dragging = { side = side, it = t.it, start = Vector2.new(x, y) }
		else
			send("move", t.it.id, side, 0, 0)
		end
	end
	return true
end
local function preview()
	if not s or not V.open then
		return
	end
	local t, x, y = hit()
	for side, l in handLabels do
		local held = V.held(side)
		l.Text = if held
			then M.catalog[held.k].name
			elseif hands[side].state == "Gripping" then "Хват"
			else "Свободна"
	end
	local it = if dragging then dragging.it else V.held(previewSide) or V.held("L") or V.held("R")
	local hovered = t and t.it
	local msg = if s.storage
		then "Перетащи предмет или нажми ЛКМ / ПКМ"
		else "ЛКМ / ПКМ   ·   взять или положить      1–4   ·   быстрый слот      Tab   ·   закрыть"
	if hovered then
		local d = M.catalog[hovered.k]
		msg = d.name .. "   ·   " .. d.desc
		if hovered.safe > 0 then
			msg ..= "   ·   Защищено " .. hovered.safe
		end
		if hovered.p ~= "store" then
			msg ..= if s.run
				then "    G — выбросить   Del — удалить"
				else "    Del — удалить"
		end
	elseif t and t.k == "bind" then
		msg = "Нажми, чтобы сменить руку быстрого слота"
	end
	hint.Text = if os.clock() < untilTime then note else msg
	if ghost then
		ghost.Visible = false
	end
	if not it or not t or (t.k ~= "bag" and not dragging) then
		return
	end
	local d = M.catalog[it.k]
	if not ghost or ghost.Name ~= tostring(it.id) then
		if ghost then
			ghost:Destroy()
		end
		local g = rect(stage, x, y, d.w, d.h, green, 8)
		g.Name = tostring(it.id)
		g.BackgroundTransparency = 0.45
		icon(g, it, d.w / 2, d.h / 2, 0.72)
		ghost = g
	end
	local g = ghost :: Frame
	g.Visible = true
	g.Position = xy(x, y)
	local canMerge = hovered and hovered ~= it and hovered.k == it.k and hovered.n < d.max
	local valid = if t.k == "bag"
		then M.fits(s, it, x - cx, y - cy) or canMerge
		else t.k == "store" or (tonumber(t.k) and (not hovered or canMerge))
	if it.p == "store" and t.k ~= "store" and M.count(s) >= M.limit and not canMerge then
		valid = false
	end
	g.BackgroundColor3 = if valid then green else red
end
function V.start(h: any)
	-- Tab и цифровые клавиши принадлежат рюкзаку.
	starterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	starterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	for _, hand in h do
		hands[hand.id] = hand
	end
	gui = Instance.new("ScreenGui")
	gui.Name = "Inventory"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	layer = rect(gui, 0, 0, 1, 1, ink)
	layer.AnchorPoint = Vector2.zero
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundTransparency = 1
	local shade = rect(gui, 0, 0, 1, 1, ink)
	shade.AnchorPoint = Vector2.zero
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundTransparency = 0.32
	shade.Visible = false
	stage = rect(shade, 0, 0, 1040, 700, ink)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.BackgroundTransparency = 1
	stage.Name = "Pack"
	stage.Visible = false
	stage:GetPropertyChangedSignal("Visible"):Connect(function()
		shade.Visible = stage.Visible
	end)
	blur = Instance.new("BlurEffect")
	blur.Size = 0
	blur.Parent = game.Lighting
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
	remote.OnClientEvent:Connect(function(data, msg, effect)
		s = data
		untilTime = 0
		dragging = nil
		if effect == "reset" or effect == "start" then
			toggle(false)
			return
		end
		if effect == "L" or effect == "R" then
			local v = hands[effect].view
			v:SetStamina(math.min(v:StaminaParams().MaxStamina, v:GetStamina() + 20))
		end
		if msg then
			note = msg
			untilTime = os.clock() + 1.6
		end
		rebuild()
	end)
	keys.bind("Inventory", function(_, state)
		if UIS:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			toggle(not V.open)
		end
		return Enum.ContextActionResult.Sink
	end)
	for i = 1, 4 do
		keys.bind("Quick" .. i, function(_, state)
			if UIS:GetFocusedTextBox() then
				return Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Begin and s and not dragging then
				local hand = hands[s.bind[i]]
				if hand.state ~= "Gripping" and not hand.pressed then
					send("quick", i)
				end
			end
			return Enum.ContextActionResult.Sink
		end)
	end
	UIS.InputBegan:Connect(function(input, processed)
		if processed or not V.open or not s or dragging then
			return
		end
		local t = hit()
		if not t or not t.it then
			return
		end
		if input.KeyCode == Enum.KeyCode.Delete then
			send("delete", t.it.id)
		elseif input.KeyCode == Enum.KeyCode.G and s.run then
			send("drop", t.it.id)
		end
	end)
	UIS.WindowFocusReleased:Connect(function()
		dragging = nil
	end)
	Run.RenderStepped:Connect(function()
		if V.open and s and s.storage and player.Character then
			local root = player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and (root.Position - s.base).Magnitude > M.distance then
				s.storage = false
				send("close")
				rebuild()
			end
		end
		if compass then
			local d = workspace.CurrentCamera.CFrame.LookVector
			compass.Rotation = math.deg(math.atan2(-d.X, -d.Z)) - 32
		end
		preview()
	end)
	remote:FireServer(0, "sync")
end
return V

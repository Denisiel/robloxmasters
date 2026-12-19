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
local hub: Frame
local hubScale: UIScale
local journey = require(script.Parent.RunView)
local page = 0
local inboxTab = false
local waitForTeleport = 0
local function cursorFree(): boolean
	return UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)
end
local previewSide = "L"
local lamp: PointLight? = nil
local compass: ViewportFrame? = nil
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
local English = require(script.Parent.English)
local Models = require(script.Parent:WaitForChild("ItemModels"))
local function icon(p: Instance, it: any, x: number, y: number, z: number): ViewportFrame
	local view = Models.draw(p, it.k, x, y, z)
	if it.k == "relic" then
		txt(view, view.Size.X.Offset / 2, view.Size.Y.Offset / 2, 32, "?", 22, gold)
	end
	return view
end
local function send(op: string, id: any, dest: string?, x: number?, y: number?)
	if s then
		remote:FireServer(s.rev, op, id, dest, x, y)
	end
end
local function requestHub(op: string)
	if not hub.Visible or not s or s.run or V.open or UIS:GetFocusedTextBox() then
		return
	end
	if op == "storage" then
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and root.Anchored then
			return
		end
	end
	if op == "pack" then
		V.toggle(true)
	else
		send(op)
	end
end
local function hubButton(op: string, key: string, title: string, x: number, w: number, primary: boolean)
	local btn = Instance.new("TextButton")
	btn.Name = op
	btn.Position = xy(x, 0)
	btn.Size = xy(w, 42)
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.BackgroundColor3 = if primary then gold else ink
	btn.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn
	local line = Instance.new("UIStroke")
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	line.Color = if primary then cream else bronze
	line.Thickness = 1.5
	line.Parent = btn
	local badge = rect(btn, 23, 21, 25, 25, earth, 5, bronze)
	txt(badge, 12, 12, 24, key, 14, cream)
	txt(btn, (w + 35) / 2, 21, w - 41, title, 14, if primary then ink else cream)
	btn.Activated:Connect(function()
		requestHub(op)
	end)
	btn.Parent = hub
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
	hub.Visible = s ~= nil and not s.run and not V.open and not player:GetAttribute("RunModal")
	player:SetAttribute("HubActive", hub.Visible)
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
	txt(stage, cx, 64, 180, "BACKPACK", 26, cream)
	txt(
		stage,
		cx,
		96,
		460,
		if s.run
			then "RUN    /    Green means protected"
			else ("SLOTS  " .. M.count(s) .. " / " .. M.limit .. "     ◆     " .. s.coins .. " COINS"),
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
		txt(bind, 32, 10, 62, if s.bind[i] == "L" then "LMB" else "RMB", 12, gold)
		zone("bind", x, y + 51, 65, 22, nil, i)
	end
	local index = 0
	if s.storage then
		rect(stage, 202, 337, 344, 456, ink, 18, bronze)
		local count, inbox = 0, 0
		for _, it in s.items do
			if it.p == "store" then
				count += 1
			elseif it.p == "inbox" then
				inbox += 1
			end
		end
		if inbox == 0 then
			inboxTab = false
		end
		local pages = math.max(1, math.ceil((if inboxTab then inbox else count) / 9))
		page = math.clamp(page, 0, pages - 1)
		txt(
			stage,
			202,
			148,
			220,
			(if inboxTab then "INBOX  " else "STORAGE  ") .. (page + 1) .. "/" .. pages,
			18,
			cream
		)
		txt(
			stage,
			202,
			181,
			320,
			if inbox > 0
				then (if inboxTab then "Moves when space opens up" else "Used " .. count .. " / 40")
				else "Drag items between storage and bag",
			13,
			gold
		)
		zone(if inboxTab then "inbox" else "store", 202, 337, 344, 456)
		if inbox > 0 then
			button("queue", 202, 536, 205, if inboxTab then "Back to storage" else "Inbox  ·  " .. inbox)
		end
		if page > 0 then
			button("prev", 63, 148, 38, "‹")
		end
		if page + 1 < pages then
			button("next", 341, 148, 38, "›")
		end
		index = -page * 9
	end
	for _, it in s.items do
		local d = M.catalog[it.k]
		if it.p == "bag" then
			chip(it, cx + it.x, cy + it.y, d.w - 2, d.h - 2)
		elseif s.storage and it.p == (if inboxTab then "inbox" else "store") then
			if index < 0 or index >= 9 then
				index += 1
				continue
			end
			local x = 100 + index % 3 * 102
			local y = 252 + math.floor(index / 3) * 103
			chip(it, x, y, 88, 88)
			zone(it.p, x, y, 88, 88, it)
			index += 1
		end
	end
	for _, side in { "L", "R" } do
		local equipped = M.at(s, side)
		if equipped then
			local x = cx + (if side == "L" then -132 else 132)
			chip(equipped, x, 565, 52, 52)
			zone("equipped", x, 565, 52, 52, equipped)
		end
	end
	button("arrange", cx, 565, 174, "Auto-pack")
	button("exit", 985, 54, 38, "×")
	hint = txt(stage, 520, 612, 1010, "", 16, cream)
end
local function resize()
	local v = workspace.CurrentCamera.ViewportSize
	hubScale.Scale = math.min(1, v.X / 660)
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
	game:GetService("ProximityPromptService").Enabled = not value and not player:GetAttribute("RunModal")
	dragging = nil
	untilTime = 0
	player:SetAttribute("BagOpen", value)
	journey.bag(value)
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
V.toggle = toggle
function V.held(side: string): any
	return s and M.at(s, side)
end
local function move(it: any, t: any, x: number, y: number)
	if not t then
		return
	end
	if t.k ~= "bag" and t.k ~= "store" and not tonumber(t.k) then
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
	if player:GetAttribute("RunModal") then
		return true
	end
	local held = V.held(side)
	previewSide = side
	if not V.open then
		if (hub.Visible or s.loot) and cursorFree() then
			return true
		end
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
	elseif t.k == "arrange" then
		send("arrange")
	elseif t.k == "queue" then
		inboxTab = not inboxTab
		page = 0
		rebuild()
	elseif t.k == "inbox" then
		return true
	elseif t.k == "prev" or t.k == "next" then
		page += if t.k == "next" then 1 else -1
		rebuild()
	elseif t.k == "bind" then
		send("bind", t.i)
	elseif hands[side].state == "Gripping" or dragging then
		return true
	elseif s.storage and t.it and (UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift)) then
		send("transfer", t.it.id)
	elseif t.k == "equipped" then
		send("stow", t.it.id)
	elseif held then
		move(held, t, x, y)
	elseif t.it then
		dragging = { side = side, it = t.it, start = Vector2.new(x, y) }
	end
	return true
end
local function preview()
	if not s or not V.open then
		return
	end
	local t, x, y = hit()
	local it = if dragging then dragging.it else V.held(previewSide) or V.held("L") or V.held("R")
	local hovered = t and t.it
	local msg = if s.storage
		then "Shift + click   ·   quick transfer      LMB / RMB   ·   equip"
		else "LMB / RMB   ·   pick up or place      1–4   ·   quick slot      Tab   ·   close"
	if hovered then
		local d = M.catalog[hovered.k]
		msg = d.name .. "   ·   " .. d.desc
		if hovered.p == "L" or hovered.p == "R" then
			msg ..= "   ·   Click to stow"
		end
		if s.storage and hovered.p ~= "inbox" then
			msg ..= "    Shift + click — transfer"
		end
		if hovered.k == "relic" then
			msg ..= " · " .. require(game.ReplicatedStorage.Shared.RunRules).names[hovered.origin or 1]
		end
		if hovered.safe > 0 then
			msg ..= "   ·   Protected " .. hovered.safe
		end
		if hovered.p == "inbox" then
			msg ..= "   ·   " .. math.max(0, math.ceil((hovered.expires - workspace:GetServerTimeNow()) / 60)) .. " min    Del — delete"
		elseif hovered.p ~= "store" then
			msg ..= if s.run then "    G — drop   Del — delete" else "    Del — delete"
		end
	elseif t and t.k == "bind" then
		msg = "Click to change the assigned hand"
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
		icon(g, it, d.w / 2, d.h / 2, 0.72).ImageTransparency = 0.33
		ghost = g
	end
	local g = ghost :: Frame
	g.Visible = true
	g.Position = xy(x, y)
	local canMerge = hovered and hovered ~= it and hovered.k == it.k and hovered.n < d.max
	local swap = tonumber(t.k) and hovered and hovered ~= it and hovered.k ~= it.k
	if swap and it.p == "bag" then
		local reduced = { items = {} }
		for _, entry in s.items do
			if entry ~= it then
				table.insert(reduced.items, entry)
			end
		end
		swap = M.fits(reduced, hovered, it.x, it.y)
	end
	local valid = if t.k == "bag"
		then M.fits(s, it, x - cx, y - cy) or canMerge
		else t.k == "store" or (tonumber(t.k) and (not hovered or canMerge or swap))
	if it.p == "store" and t.k ~= "store" and M.count(s) >= M.limit and not canMerge and not swap then
		valid = false
	end
	g.BackgroundColor3 = if valid then green else red
end
function V.start(h: any, travel: (Vector3) -> ())
	journey.init(send)
	Models.start()
	task.spawn(function()
		local chest = workspace:WaitForChild("Storage_" .. player.UserId, 15)
		if not chest or not chest:IsA("BasePart") then
			return
		end
		local anchor = Instance.new("Attachment", chest)
		anchor.Position = Vector3.new(0, 2.3, 0)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Open"
		prompt.ObjectText = "Storage"
		prompt.MaxActivationDistance = 6.5
		prompt.Parent = anchor
		prompt.Triggered:Connect(function()
			if s and not s.run and not V.open and not player:GetAttribute("RunModal") then
				send("chest")
			end
		end)
	end)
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
	hub = rect(gui, 0, 0, 381, 42, ink)
	hub.Name = "HubActions"
	hub.AnchorPoint = Vector2.new(0.5, 0)
	hub.Position = UDim2.new(0.5, 0, 0, 16)
	hub.BackgroundTransparency = 1
	hub.Visible = false
	hubScale = Instance.new("UIScale")
	hubScale.Parent = hub
	hubButton("pack", "Tab", "BACKPACK", 0, 200, true)
	hubButton("storage", "H", "STORAGE", 210, 171, false)
	local shortcuts = txt(hub, 190, 58, 385, "Ctrl  ·  cursor      T  ·  trade      P  ·  party", 13, cream)
	shortcuts.TextStrokeTransparency = 0.25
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
	resize()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
	remote.OnClientEvent:Connect(function(data, msg, effect)
		msg = English(msg)
		if (effect == "boss" or effect == "rare") and s and s.rev == data.rev then
			journey.update(data, effect, msg)
			return
		end
		s = data
		player:SetAttribute("RunZone", s.zone)
		journey.update(s, effect, msg)
		game:GetService("ProximityPromptService").Enabled = not V.open and not player:GetAttribute("RunModal")
		if data.destination and (effect == "start" or effect == "transition" or effect == "success") then
			travel(data.destination)
		end
		untilTime = 0
		dragging = nil
		if effect == "storage" and s.storage then
			page = 0
			inboxTab = false
			waitForTeleport = os.clock() + 1
			toggle(true)
			return
		end
		if
			effect == "reset"
			or effect == "start"
			or effect == "death"
			or effect == "transition"
			or effect == "success"
			or s.shop
		then
			toggle(false)
			return
		end
		if effect == "L" or effect == "R" then
			local v = hands[effect].view
			v:SetStamina(math.min(v:StaminaParams().MaxStamina, v:GetStamina() + (s.gain or 20)))
		end
		if msg then
			note = msg
			untilTime = os.clock() + 1.6
		end
		rebuild()
	end)
	keys.bind("Inventory", function(_, state)
		if UIS:GetFocusedTextBox() or player:GetAttribute("RunModal") then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			toggle(not V.open)
		end
		return Enum.ContextActionResult.Sink
	end)
	for i = 1, 4 do
		keys.bind("Quick" .. i, function(_, state)
			if UIS:GetFocusedTextBox() or player:GetAttribute("RunModal") then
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
		if player:GetAttribute("RunModal") then
			return
		end
		if not processed and hub.Visible then
			if input.KeyCode == Enum.KeyCode.P then
				send("party")
			elseif input.KeyCode == Enum.KeyCode.T then
				send("social")
			elseif input.KeyCode == Enum.KeyCode.H then
				requestHub("storage")
			end
		end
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
			if root and os.clock() >= waitForTeleport and (root.Position - s.base).Magnitude > M.distance then
				s.storage = false
				send("close")
				rebuild()
			end
		end
		if compass then
			local d = workspace.CurrentCamera.CFrame.LookVector
			compass.Rotation = math.deg(math.atan2(-d.X, -d.Z))
		end
		preview()
	end)
	remote:FireServer(0, "sync")
end
return V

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
local cy = 330
local packing = false
local function spatial(): boolean
	return s ~= nil and (s.run == true or (packing and not s.storage))
end

local note = ""
local untilTime = 0
local pendingDelete: number? = nil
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

local lamp: PointLight? = nil
local compass: ViewportFrame? = nil
local rgb = Color3.fromRGB
local cream = rgb(248, 251, 255)
local gold = rgb(255, 208, 99)
local bronze = rgb(95, 124, 153)
local earth = rgb(54, 75, 102)
local ink = rgb(34, 49, 72)
local green = rgb(107, 237, 196)
local red = rgb(220, 70, 78)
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
	l.Font = Enum.Font.FredokaOne
	l.TextSize = n
	l.TextColor3 = col
	l.Parent = p
	return l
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
	btn.Size = xy(w, 52)
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.BackgroundColor3 = ink
	btn.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = btn
	local line = Instance.new("UIStroke")
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	line.Color = if primary then gold else green
	line.Thickness = 1.5
	line.Parent = btn
	local badge = rect(btn, w - 27, 26, 38, 30, ink, 10)
	txt(badge, 19, 15, 37, key, 15, cream)
	local tint = if primary then gold else green
	local pict = rect(btn, 29, 26, 36, 36, tint, 11)
	if primary then
		rect(pict, 18, 10, 12, 9, tint, 4, ink)
		rect(pict, 18, 20, 23, 22, ink, 7)
		rect(pict, 18, 24, 16, 7, tint, 3)
	else
		rect(pict, 18, 19, 26, 20, ink, 5)
		rect(pict, 18, 18, 26, 2, tint)
		rect(pict, 18, 20, 6, 6, tint, 2)
	end
	txt(btn, 95, 26, 92, title, 19, cream)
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
	if spatial() and (x - 520) ^ 2 + (y - cy) ^ 2 <= M.radius ^ 2 then
		return { k = "bag", it = M.at(s, "bag", x - 520, y - cy) }, x, y
	end
	return nil, x, y
end
local function chip(it: any, x: number, y: number, w: number, h: number)
	local holding = it.p == "L" or it.p == "R"
	local safe = s.run and not holding and (it.safe or 0) > 0
	local partial = safe and it.safe < it.n
	local border = if partial then gold elseif safe or (holding and not s.run) then green else bronze
	local tile = rect(stage, x, y, w, h, if holding then rgb(35, 106, 110) else earth, 16, border)
	tile.Name = "Item_" .. it.k
	if safe then
		local edge = tile:FindFirstChildOfClass("UIStroke")
		if edge then
			edge.Thickness = 2
		end
	end
	local line = tile:FindFirstChildOfClass("UIStroke")
	if line then
		tile.MouseEnter:Connect(function()
			line.Color = gold
			line.Thickness = 3
		end)
		tile.MouseLeave:Connect(function()
			line.Color = border
			line.Thickness = if safe then 2 else 1.5
		end)
	end
	icon(tile, it, w / 2, h / 2 - 10, math.min(1, (h - 20) / 72))
	local name = txt(tile, w / 2, h - 15, w - 6, M.catalog[it.k].name, 16, cream)
	name.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint", name)
	cap.MaxTextSize = 16
	if partial then
		local tag = rect(tile, w / 2, 4, math.min(w, 76), 20, gold, 9)
		txt(tag, tag.Size.X.Offset / 2, 10, tag.Size.X.Offset, tostring(it.safe) .. "/" .. it.n .. " safe", 12, ink)
	elseif it.n > 1 then
		local tag = rect(tile, w - 17, 13, 35, 23, gold, 9)
		txt(tag, 17, 11, 35, "×" .. it.n, 14, ink)
	end
	if holding then
		local badge = rect(tile, 24, 12, 48, 22, green, 8)
		txt(badge, 24, 11, 48, if it.p == "L" then "Left" else "Right", 13, ink)
	end
	zone(if holding then "equipped" else it.p, x, y, w, h, it)
end
local function button(k: string, x: number, y: number, w: number, str: string)
	local b = rect(stage, x, y, w, 42, if k == "exit" then red else earth, 14)
	txt(b, w / 2, 21, w, str, if k == "exit" then 30 else 18, cream)
	zone(k, x, y, w, 42)
end
local function panel(x: number, w: number, title: string, detail: string)
	rect(stage, x, 355, w, 550, rgb(12, 21, 36), 26)
	rect(stage, x, 349, w, 550, ink, 26, bronze)
	local titleText = txt(stage, x - w / 2 + 26, 115, 200, title, 30, cream)
	titleText.TextXAlignment = Enum.TextXAlignment.Left
	titleText.AnchorPoint = Vector2.new(0, 0.5)
	local sub = txt(stage, x - w / 2 + 26, 149, w - 48, detail, 17, gold)
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.AnchorPoint = Vector2.new(0, 0.5)
end
local function quickSlot(i: number, x: number, y: number)
	local k = tostring(i)
	local it = M.at(s, k)
	if it then
		chip(it, x, y, 100, 98)
	else
		rect(stage, x, y, 100, 98, rgb(26, 38, 57), 16, bronze)
		txt(stage, x, y, 70, "+", 32, bronze)
		zone(k, x, y, 100, 98)
	end
	local badge = rect(stage, x - 36, y - 39, 29, 29, gold, 10)
	txt(badge, 14, 14, 29, k, 18, ink)
	local hand = rect(stage, x, y + 79, 100, 36, earth, 12)
	txt(hand, 50, 18, 100, if s.bind[i] == "L" then "Left" else "Right", 16, cream)
	zone("bind", x, y + 79, 100, 36, nil, i)
end

local function fieldPack()
	local mid = 520
	local radius = M.radius
	rect(stage, mid, 345, 720, 566, rgb(13, 23, 39), 32)
	rect(stage, mid, 339, 720, 566, ink, 32, bronze)
	txt(stage, mid, 96, 350, if s.run then "Expedition pack" else "Pack layout", 30, cream)
	if not s.run then
		button("layout", 244, 100, 116, "‹  Grid")
	end
	button("exit", 837, 100, 44, "×")
	local rim = rect(stage, mid, cy, radius * 2 + 20, radius * 2 + 20, earth, radius + 10, bronze)
	rim.Name = "FieldPack"
	rect(stage, mid, cy, radius * 2, radius * 2, rgb(21, 33, 52), radius, gold)
	for i = 0, 31 do
		local a = i * math.pi / 16
		rect(
			stage,
			mid + math.cos(a) * (radius + 5),
			cy + math.sin(a) * (radius + 5),
			if i % 4 == 0 then 8 else 4,
			2,
			if i % 4 == 0 then gold else bronze,
			1,
			nil,
			i * 11.25
		)
	end
	for i = 1, 4 do
		local x = if i % 2 == 1 then 245 else 795
		local y = if i <= 2 then 214 else 408
		quickSlot(i, x, y)
	end
	for _, it in s.items do
		if it.p == "bag" then
			local d = M.catalog[it.k]
			chip(it, mid + it.x, cy + it.y, d.w - 2, d.h - 2)
		elseif it.p == "L" or it.p == "R" then
			chip(it, if it.p == "L" then 366 else 674, 559, 106, 88)
		end
	end
	button("arrange", mid, 570, 152, "Auto-pack")
end
local function canPlace(it: any, t: any, x: number, y: number): boolean
	if not t then
		return false
	end
	local other = t.it
	if other and other ~= it and other.k == it.k then
		return other.n < M.catalog[it.k].max
	end
	if t.k == "bag" then
		return M.fits(s, it, x - 520, y - cy)
	end
	if not tonumber(t.k) then
		return false
	end
	if not other or other == it or it.p ~= "bag" then
		return true
	end
	local reduced: any = { items = {} }
	for _, entry in s.items do
		if entry ~= it then
			table.insert(reduced.items, entry)
		end
	end
	return M.fits(reduced, other, it.x, it.y)
end

local function rebuild()
	pendingDelete = nil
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
	if spatial() then
		fieldPack()
	else
		cx = if s.storage then 746 else 520
		panel(cx, 484, "Backpack", "Carrying " .. M.count(s) .. " / " .. M.limit)
		if not s.storage then
			local layout = rect(stage, cx + 130, 155, 174, 32, green, 12)
			txt(layout, 87, 16, 170, "Pack layout  ›", 17, ink)
			zone("layout", cx + 130, 155, 174, 32)
		end
		button("exit", cx + 199, 115, 44, "×")
		local coins = rect(stage, cx + 95, 115, 126, 37, earth, 16)
		rect(coins, 20, 18, 19, 19, gold, 10, rgb(255, 230, 149))
		txt(coins, 75, 18, 90, tostring(s.coins), 18, gold)
		zone("bag", cx, 286, 448, 224)
		local bagIndex = 0
		for i = 0, 5 do
			rect(stage, cx - 148 + (i % 3) * 148, 229 + math.floor(i / 3) * 112, 136, 102, rgb(26, 38, 57), 16)
		end
		for _, it in s.items do
			if it.p == "bag" or it.p == "L" or it.p == "R" then
				chip(it, cx - 148 + (bagIndex % 3) * 148, 229 + math.floor(bagIndex / 3) * 112, 136, 102)
				bagIndex += 1
			end
		end
		txt(stage, cx - 147, 425, 148, "Quick keys", 20, cream)
		txt(stage, cx + 88, 425, 255, "Drag an item here", 16, gold)
		for i = 1, 4 do
			quickSlot(i, cx + (i - 2.5) * 111, 503)
		end
		if s.storage then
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
			panel(
				264,
				424,
				if inboxTab then "Inbox" else "Storage",
				if inboxTab then "Make room in storage" else count .. " / " .. (s.capacity or 40) .. " items"
			)
			zone(if inboxTab then "inbox" else "store", 264, 349, 424, 550)
			if pages > 1 then
				txt(stage, 373, 115, 64, (page + 1) .. " / " .. pages, 16, cream)
				if page > 0 then
					button("prev", 311, 115, 42, "<")
				end
				if page + 1 < pages then
					button("next", 435, 115, 42, ">")
				end
			end
			local index = -page * 9
			for i = 0, 8 do
				rect(stage, 134 + (i % 3) * 130, 229 + math.floor(i / 3) * 119, 119, 102, rgb(26, 38, 57), 16)
			end
			for _, it in s.items do
				if it.p == (if inboxTab then "inbox" else "store") then
					if index >= 0 and index < 9 then
						chip(it, 134 + (index % 3) * 130, 229 + math.floor(index / 3) * 119, 119, 102)
					end
					index += 1
				end
			end
			if inbox > 0 then
				button("queue", 264, 576, 260, if inboxTab then "Back to storage" else "Inbox (" .. inbox .. ")")
			else
				txt(stage, 264, 575, 395, "Items here stay safe", 18, green)
			end
		end
	end
	local tip = rect(stage, 520, 662, if s.storage then 700 else 504, 44, ink, 20)
	hint = txt(tip, tip.Size.X.Offset / 2, 22, tip.Size.X.Offset - 22, "", 18, cream)
	hint.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint", hint)
	cap.MaxTextSize = 18
end
local function resize()
	local v = workspace.CurrentCamera.ViewportSize
	hubScale.Scale = math.min(1, v.X / 700)
	scale = math.min(v.X / (if spatial() then 760 elseif s and s.storage then 1050 else 560), v.Y / 710, 1.35)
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
	packing = false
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
local function move(it: any, t: any, px: number, py: number)
	if spatial() then
		if canPlace(it, t, px, py) then
			send("move", it.id, t.k, px - 520, py - cy)
		else
			note = "No room here"
			untilTime = os.clock() + 1
		end
		return
	end
	if t.k == "bag" then
		if it.p == "store" then
			send("transfer", it.id)
			return
		end
		if t.it and t.it ~= it and it.k == t.it.k then
			send("move", it.id, "bag", t.it.x, t.it.y)
			return
		end
		if it.p == "bag" then
			return
		end
		for y = -140, 140, 5 do
			for x = -140, 140, 5 do
				if M.fits(s, it, x, y) then
					send("move", it.id, "bag", x, y)
					return
				end
			end
		end
		note = "Make room in your backpack"
		untilTime = os.clock() + 2
	elseif t.k == "store" or tonumber(t.k) then
		send("move", it.id, t.k, 0, 0)
	end
end
function V.input(side: string, state: Enum.UserInputState): boolean
	if not s then
		return V.open
	end
	local held = V.held(side)
	if state ~= Enum.UserInputState.Begin then
		if dragging and dragging.side == side then
			local t, x, y = hit()
			local drag = dragging
			dragging = nil
			if state == Enum.UserInputState.End and t then
				if t.it == drag.it and (Vector2.new(x, y) - drag.start).Magnitude < 6 then
					if s.storage then
						send("transfer", drag.it.id)
					elseif t.k == "equipped" then
						send("stow", drag.it.id)
					elseif held and tonumber(t.k) and s.bind[tonumber(t.k)] == side then
						send("quick", tonumber(t.k))
					elseif held then
						note = "Put away " .. M.catalog[held.k].name .. " first"
						untilTime = os.clock() + 1.6
					else
						send("move", drag.it.id, side, 0, 0)
					end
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
	pendingDelete = nil
	untilTime = 0
	if t.k == "exit" then
		toggle(false)
	elseif t.k == "layout" and not s.run and not s.storage then
		dragging = nil
		packing = not packing
		resize()
		rebuild()
	elseif t.k == "arrange" then
		dragging = nil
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
	elseif held and (not t.it or (spatial() and t.k == "bag" and held.k == t.it.k)) then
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
	local msg = if spatial()
		then (if s.run then "Green = safe  •  Gold = partly safe" else "Drag items inside the circle")
		elseif s.storage then "Click to move between backpack and storage"
		else "Click to hold  •  Right-click for your right hand"
	if t then
		if t.k == "bind" then
			msg = "Click to switch hands"
		elseif t.k == "layout" then
			msg = if spatial() then "Back to backpack" else "Arrange items for an expedition"
		elseif t.k == "arrange" then
			msg = "Fit items together automatically"
		elseif t.k == "exit" then
			msg = "Close backpack"
		elseif t.k == "inbox" then
			msg = "Make room in storage to collect items"
		elseif t.it then
			local item = M.catalog[t.it.k]
			msg = if s.storage
				then (if t.k == "store" then "Click to take " else "Click to store ") .. item.name
				elseif t.k == "equipped" then "Click to put away " .. item.name
				elseif spatial() then item.name .. (if s.run and t.it.safe > 0
					then "  •  " .. t.it.safe .. " protected"
					else "  •  Drag to move")
				else item.desc .. "  •  Click to hold"
		elseif tonumber(t.k) then
			msg = "Drag an item here, then press " .. t.k .. " to hold it"
		end
	end
	if ghost then
		ghost.Visible = false
	end
	local active = dragging and (dragging.start - Vector2.new(x, y)).Magnitude >= 6
	local heldPreview: any = nil
	if spatial() and not dragging and t and t.k == "bag" and not t.it then
		local l, r = V.held("L"), V.held("R")
		if not (l and r) then
			heldPreview = l or r
		end
	end
	if active or heldPreview then
		local it = heldPreview or dragging.it
		if not ghost or ghost.Name ~= tostring(it.id) then
			if ghost then
				ghost:Destroy()
			end
			local d = M.catalog[it.k]
			local w, h = if spatial() then d.w else 76, if spatial() then d.h else 76
			local g = rect(stage, x, y, w, h, green, 12)
			g.BackgroundTransparency = 0.25
			g.Name = tostring(it.id)
			icon(g, it, w / 2, h / 2, math.min(w, h) / 82)
			ghost = g
		end
		local g = ghost :: Frame
		g.Visible = true
		g.Position = xy(x, y)
		local target = if spatial()
			then canPlace(it, t, x, y)
			else t and (t.k == "bag" or t.k == "store" or tonumber(t.k))
		g.BackgroundColor3 = if target then green else red
		msg = if heldPreview
			then (if target then (if it.p == "L" then "Click to place" else "Right-click to place") else "No room here")
			elseif target then "Release to move"
			else "Release to cancel"
	end
	hint.Text = if os.clock() < untilTime then note else msg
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
	hub = rect(gui, 0, 0, 400, 52, ink)
	hub.Name = "HubActions"
	hub.AnchorPoint = Vector2.new(0.5, 0)
	hub.Position = UDim2.new(0.5, 0, 0, 16)
	hub.BackgroundTransparency = 1
	hub.Visible = false
	hubScale = Instance.new("UIScale")
	hubScale.Parent = hub
	hubButton("pack", "Tab", "Bag", 0, 194, true)
	hubButton("storage", "H", "Storage", 206, 194, false)
	local shortcuts = txt(hub, 200, 74, 410, "Hold Ctrl for mouse", 16, cream)
	shortcuts.TextStrokeTransparency = 0.15
	local shade = rect(gui, 0, 0, 1, 1, ink)
	shade.AnchorPoint = Vector2.zero
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundTransparency = 0.46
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
		resize()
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
			if pendingDelete == t.it.id and os.clock() < untilTime then
				pendingDelete = nil
				send("delete", t.it.id)
			else
				pendingDelete = t.it.id
				note = "Press Delete again to remove " .. M.catalog[t.it.k].name
				untilTime = os.clock() + 2.5
			end
		elseif input.KeyCode == Enum.KeyCode.G and s.run then
			send("drop", t.it.id)
		end
	end)
	UIS.WindowFocusReleased:Connect(function()
		dragging = nil
	end)
	Run.RenderStepped:Connect(function()
		if hub.Visible then
			shortcuts.Text = if cursorFree() then "T  Trade     •     P  Party" else "Hold Ctrl for mouse"
		end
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

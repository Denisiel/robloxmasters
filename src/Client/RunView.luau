--!strict
local player = game.Players.LocalPlayer
local R = require(game.ReplicatedStorage.Shared.RunRules)
local M = require(game.ReplicatedStorage.Shared.Inventory)
local V: any = {}
local gold = Color3.fromRGB(224, 175, 103)
local cream = Color3.fromRGB(255, 235, 202)
local modal: Frame
local banner: TextLabel
local notice: TextLabel
local rare: TextLabel
local send: any
local Models = require(script.Parent.ItemModels)
local serial = 0
local buddy: number? = nil
local marker: BillboardGui
local title: TextLabel
local function row(parent: Instance, y: number, str: string, n: number, action: any?, item: any?): any
	local b: any = if action then Instance.new("TextButton") else Instance.new("TextLabel")
	b.Position = UDim2.fromOffset(20, y)
	b.Size = UDim2.new(1, -40, 0, 34)
	b.Font = Enum.Font.GothamMedium
	b.TextColor3 = if action or n >= 20 then gold else cream
	b.TextSize = n
	b.Text = str
	b.TextWrapped = true
	b.BackgroundTransparency = if action then 0.12 else 1
	b.BackgroundColor3 = Color3.fromRGB(67, 45, 32)
	if action then
		b.Activated:Connect(action)
		Instance.new("UICorner", b)
	end
	if item then
		local preview = Models.draw(b, item.k, 23, 17, 0.44)
		preview.Active = false
		if item.k == "relic" then
			local q = Instance.new("TextLabel")
			q.Size = UDim2.fromScale(1, 1)
			q.BackgroundTransparency = 1
			q.TextColor3 = cream
			q.Text = "?"
			q.TextSize = 15
			q.Font = Enum.Font.GothamBold
			q.Parent = preview
		end
	end
	b.Parent = parent
	return b
end
function V.init(callback: any)
	send = callback
	local gui = Instance.new("ScreenGui")
	gui.Name = "Journey"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100
	gui.Parent = player.PlayerGui
	marker = Instance.new("BillboardGui")
	marker.Size = UDim2.fromOffset(180, 28)
	marker.StudsOffset = Vector3.new(0, 3.8, 0)
	marker.AlwaysOnTop = true
	marker.Enabled = false
	marker.Parent = player.PlayerGui
	title = Instance.new("TextLabel")
	title.TextColor3 = cream
	title.Size = UDim2.fromScale(1, 1)
	title.Font = Enum.Font.GothamMedium
	title.TextSize = 14
	title.BackgroundColor3 = Color3.fromRGB(28, 21, 19)
	title.BackgroundTransparency = 0.24
	title.Parent = marker
	Instance.new("UICorner", title)
	task.spawn(function()
		while task.wait(0.25) do
			local q = if buddy then game.Players:GetPlayerByUserId(buddy) else nil
			local c = q and q.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			marker.Enabled = h ~= nil and h.Health > 0
			if h and q then
				marker.Adornee = c
				title.Text = q.Name .. "   " .. math.ceil(h.Health) .. " HP"
			end
		end
	end)
	modal = Instance.new("Frame")
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.BackgroundColor3 = Color3.fromRGB(28, 21, 19)
	modal.Visible = false
	modal.Parent = gui
	rare = row(gui, 146, "", 14)
	rare.Size = UDim2.fromOffset(302, 34)
	rare.BackgroundTransparency = 0.22
	rare.Visible = false
	Instance.new("UICorner", rare)
	notice = row(gui, 106, "", 14)
	notice.Size = UDim2.fromOffset(302, 34)
	notice.BackgroundTransparency = 0.22
	notice.Visible = false
	Instance.new("UICorner", notice)
	banner = row(gui, 68, "", 18)
	banner.Visible = false
	banner.BackgroundTransparency = 0.18
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(0.5, 0, 0, 62)
	banner.Size = UDim2.new(0.8, 0, 0, 40)
	Instance.new("UICorner", banner)
	Instance.new("UISizeConstraint", banner).MaxSize = Vector2.new(440, 40)
end
function V.toast(str: string, duration: number)
	serial += 1
	local token = serial
	banner.Text = str
	banner.Visible = true
	task.delay(duration, function()
		if serial == token then
			banner.Visible = false
		end
	end)
end
local function shop(s: any, msg: string?)
	local data = s.shop
	local k = data.kind
	local titles = {
		sell = "СКУПЩИК",
		identify = "ЗНАТОК",
		list = "ОБМЕН",
		party = "ГРУППА",
		join = "ПРИГЛАШЕНИЕ В ГРУППУ",
		invite = "ЗАЯВКА НА ОБМЕН",
		sent = "ОЖИДАНИЕ",
		trade = "ОБМЕН",
	}
	row(modal, 12, (titles :: any)[k], 21)
	row(
		modal,
		49,
		msg
			or (
				(data.name or (if k == "party" or k == "list" then "Игроки хаба" else "Хранилище"))
				.. "   ◆   "
				.. s.coins
				.. " мон."
			),
		14
	)
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.Position = UDim2.fromOffset(0, 88)
	list.Size = UDim2.new(1, 0, 0, 225)
	list.Parent = modal
	local y = 0
	local function line(t: string, action: any?, item: any?)
		row(list, y, t, 14, action, item)
		y += 40
	end
	local function name(it: any): string
		return M.catalog[it.k].name .. (if it.k == "relic" then " · " .. R.names[it.origin or 1] else "")
	end
	local ids = {}
	local total = 0
	local confirm: any
	local coinsInput: TextBox? = nil
	if k == "party" and data.partner then
		line(data.partner .. "  ·  Выйти из группы", function()
			send("unpair")
		end)
	elseif k == "list" or k == "party" then
		for _, p in data.people do
			line(p.name, function()
				send("invite", p.id)
			end)
		end
		if y == 0 then
			line("В хабе нет свободных игроков")
		end
	elseif k == "trade" then
		line(data.name .. "   ·   " .. data.payment .. " мон.   " .. (if data.confirmed then "✓" else "…"))
		for _, it in data.theirs do
			line(name(it) .. "  ×" .. it.n, nil, it)
		end
		line("Твоё предложение  ·  нажми для добавления")
		local edit = row(list, y, "Монеты", 14)
		edit.Position = UDim2.fromOffset(22, y)
		edit.Size = UDim2.fromOffset(90, 34)
		local field = Instance.new("TextBox")
		field.Position = UDim2.fromOffset(118, y)
		field.Size = UDim2.fromOffset(140, 34)
		field.Text = tostring(data.coins)
		field.TextSize = 16
		field.Font = Enum.Font.GothamMedium
		field.BackgroundColor3 = Color3.fromRGB(54, 40, 31)
		field.TextColor3 = cream
		field.Parent = list
		coinsInput = field
		Instance.new("UICorner", field)
		local function apply()
			local n = tonumber(field.Text)
			if n and n >= 0 and n % 1 == 0 and n <= s.coins then
				if n ~= data.coins then
					send("coin", n)
				end
			else
				field.Text = tostring(data.coins)
			end
		end
		field.FocusLost:Connect(function(enter)
			if enter then
				apply()
			end
		end)
		local set = row(list, y, "Указать", 14, apply)
		set.Position = UDim2.fromOffset(266, y)
		set.Size = UDim2.fromOffset(134, 34)
		y += 40
	end
	if k == "sell" or k == "identify" or k == "trade" then
		for _, it in s.items do
			if it.p ~= "store" then
				continue
			end
			if k == "identify" then
				if it.k == "relic" then
					line(name(it) .. "   ◆ " .. R.cost(it), function()
						send("identify", it.id)
					end, it)
				end
			elseif k == "trade" and not it.bound then
				line(name(it) .. "   " .. (data.mine[tostring(it.id)] or 0) .. "/" .. it.n, function()
					send("offer", it.id)
				end, it)
			elseif k == "sell" then
				local price = R.price[it.k] * it.n
				local label = name(it) .. " ×" .. it.n .. "   ◆ " .. price
				local btn: any
				btn = row(list, y, label, 14, function()
					local i = table.find(ids, it.id)
					if i then
						table.remove(ids, i)
						total -= price
						btn.Text = label
					else
						table.insert(ids, it.id)
						total += price
						btn.Text = "✓   " .. label
					end
					confirm.Text = "SELL   +" .. total
				end, it)
				y += 40
			end
		end
		if y == 0 then
			line(
				if k == "identify"
					then "Нет неопознанных находок"
					else "Хранилище пусто"
			)
		end
	end
	list.CanvasSize = UDim2.fromOffset(0, y)
	if k == "sell" then
		confirm = row(modal, 324, "SELL   +0", 16, function()
			if #ids > 0 then
				send("sell", ids)
			end
		end)
	elseif k == "trade" or k == "invite" or k == "join" then
		row(modal, 324, if data.accepted then "ПОДТВЕРЖДЕНО" else "ПРИНЯТЬ", 16, function()
			if coinsInput and tonumber(coinsInput.Text) ~= data.coins then
				V.toast("Сначала укажи сумму", 2)
				return
			end
			send("accept")
		end)
	end
	row(modal, 371, "ЗАКРЫТЬ", 15, function()
		send("leave")
	end)
end
function V.bag(open: boolean)
	if player:GetAttribute("LootOpen") then
		modal.Visible = not open
	end
end
function V.update(s: any, effect: string?, msg: string?)
	buddy = s.partner
	rare.Visible = s.run and s.rare ~= nil
	if rare.Visible then
		rare.Text = "Реликвия  ·  " .. R.names[s.rare]
	end
	if effect == "rare" then
		return
	end
	if effect == "boss" and msg then
		local label, seconds = string.match(msg, "^(.*)  ·  (%d+) с$")
		local token = {}
		V.alert = token
		task.spawn(function()
			for i = tonumber(seconds) or 0, 1, -1 do
				if token ~= V.alert then
					return
				end
				notice.Visible = true
				notice.Text = (label or "") .. "   ·   " .. i .. " с"
				task.wait(1)
			end
			if V.alert == token then
				notice.Visible = false
			end
		end)
		return
	elseif not s.run or effect == "transition" then
		V.alert = nil
		notice.Visible = false
	end
	if effect == "start" or effect == "transition" then
		V.toast(R.names[s.zone], 2.5)
	elseif effect == "death" then
		V.toast(msg or "Вылазка окончена", 5)
	elseif msg and not player:GetAttribute("BagOpen") then
		V.toast(msg, 2)
	end
	local stat = s.report
	local loot = s.loot
	modal.Visible = stat ~= nil or loot ~= nil or s.shop ~= nil
	player:SetAttribute("RunModal", stat ~= nil or s.shop ~= nil)
	player:SetAttribute("LootOpen", loot ~= nil)
	modal:ClearAllChildren()
	if not modal.Visible then
		return
	end
	if not loot then
		banner.Visible = false
	end
	modal.AnchorPoint = if loot then Vector2.new(1, 0.5) else Vector2.new(0.5, 0.5)
	modal.Position = if loot then UDim2.new(1, -52, 0.5, 0) else UDim2.fromScale(0.5, 0.5)
	if loot and player:GetAttribute("BagOpen") then
		modal.Visible = false
	end
	Instance.new("UICorner", modal)
	Instance.new("UIStroke", modal).Color = gold
	local size = workspace.CurrentCamera.ViewportSize
	modal.Size = UDim2.fromOffset(420, 424)
	Instance.new("UIScale", modal).Scale =
		math.min(if loot then 0.77 else 1, size.X / (if loot then 1160 else 450), size.Y / 510)
	if s.shop then
		shop(s, msg)
		return
	end
	row(modal, 18, if stat then "ВЫЛАЗКА ЗАВЕРШЕНА" else "CTRL  ·  ВЫБЕРИ ПРЕДМЕТ", 21)
	if stat then
		row(modal, 60, R.names[stat.zone] .. "   ◆   " .. math.floor(stat.height * R.meters) .. " м", 17)
		row(modal, 96, "Опыт  +" .. stat.xp .. "      Монеты  +" .. stat.coins, 16)
		row(modal, 132, "Монстры  " .. stat.mobs .. "      Игроки  " .. stat.players, 16)
		row(modal, 183, "ДОБЫЧА", 20)
	end
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	local y = if stat then 220 else 62
	list.Position = UDim2.fromOffset(0, y)
	list.Size = UDim2.new(1, 0, 0, 354 - y)
	list.Parent = modal
	local items = if stat then stat.loot else loot
	list.CanvasSize = UDim2.fromOffset(0, #items * 40)
	if #items == 0 then
		row(list, 0, "Без новых находок", 15)
	end
	for i, it in items do
		row(
			list,
			(i - 1) * 40,
			M.catalog[it.k].name .. "  ×" .. it.n,
			16,
			if stat
				then nil
				else function()
					send("choose", i)
				end,
			it
		)
	end
	row(modal, 369, if stat then "В ХАБ" else "×   ПРОПУСТИТЬ", 16, function()
		send(if stat then "dismiss" else "choose", 0)
	end)
end
return V

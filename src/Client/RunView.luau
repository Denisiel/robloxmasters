--!strict
local player = game.Players.LocalPlayer
local R = require(game.ReplicatedStorage.Shared.RunRules)
local M = require(game.ReplicatedStorage.Shared.Inventory)
local V: any = {}
local gold = Color3.fromRGB(224, 175, 103)
local cream = Color3.fromRGB(255, 235, 202)
local modal: Frame
local banner: TextLabel
local send: any
local serial = 0
local function row(parent: Instance, y: number, str: string, n: number, action: any?): any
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
	modal = Instance.new("Frame")
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.BackgroundColor3 = Color3.fromRGB(28, 21, 19)
	modal.Visible = false
	modal.Parent = gui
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
function V.update(s: any, effect: string?, msg: string?)
	if effect == "start" or effect == "transition" then
		V.toast(R.names[s.zone], 2.5)
	elseif effect == "death" then
		V.toast(msg or "Вылазка окончена", 5)
	elseif msg and not player:GetAttribute("BagOpen") then
		V.toast(msg, 2)
	end
	local stat = s.report
	local loot = s.loot
	modal.Visible = stat ~= nil or loot ~= nil
	player:SetAttribute("RunModal", modal.Visible)
	modal:ClearAllChildren()
	if not modal.Visible then
		return
	end
	banner.Visible = false
	Instance.new("UICorner", modal)
	Instance.new("UIStroke", modal).Color = gold
	local size = workspace.CurrentCamera.ViewportSize
	modal.Size = UDim2.fromOffset(420, 424)
	Instance.new("UIScale", modal).Scale = math.min(1, size.X / 450, size.Y / 510)
	row(modal, 18, if stat then "ВЫЛАЗКА ЗАВЕРШЕНА" else "ВЫБЕРИ ОДИН ПРЕДМЕТ", 21)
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
				end
		)
	end
	row(modal, 369, if stat then "В ХАБ" else "ПРОПУСТИТЬ", 16, function()
		send(if stat then "dismiss" else "choose", 0)
	end)
end
return V

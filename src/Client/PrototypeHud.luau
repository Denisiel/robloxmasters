--!strict
local Config = require(game.ReplicatedStorage.Shared.Config)
local Hud = {}
local ink = Color3.fromRGB(15, 24, 36)
local mint = Color3.fromRGB(89, 234, 201)
local amber = Color3.fromRGB(255, 189, 93)
local gui: ScreenGui
local pin: Frame
local status: TextLabel
local info: TextLabel
local hp: Frame
local bars: { Frame } = {}
local timers: { any } = {}
local current: Model? = nil
local seen: { [string]: number } = {}

local function panel(parent: Instance, pos: UDim2, size: UDim2, color: Color3): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	f.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 5)
	corner.Parent = f
	return f
end

local function label(parent: Instance, pos: UDim2, size: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = ""
	l.Font = Enum.Font.GothamMedium
	l.TextColor3 = Color3.fromRGB(239, 246, 250)
	l.TextSize = 13
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

function Hud.start(player: Player)
	gui = Instance.new("ScreenGui")
	gui.Name = "Ascent"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.Parent = player:WaitForChild("PlayerGui")
	local card = panel(gui, UDim2.fromOffset(14, 12), UDim2.fromOffset(266, 76), ink)
	card.BackgroundTransparency = 0.1
	status = label(card, UDim2.fromOffset(10, 4), UDim2.new(1, -20, 0, 20))
	hp = panel(card, UDim2.fromOffset(10, 27), UDim2.fromOffset(246, 5), mint)
	info = label(card, UDim2.fromOffset(10, 35), UDim2.new(1, -20, 0, 20))
	for i = 1, 2 do
		local bg =
			panel(card, UDim2.fromOffset(10 + (i - 1) * 126, 61), UDim2.fromOffset(120, 5), Color3.fromRGB(58, 70, 83))
		bars[i] = panel(bg, UDim2.new(), UDim2.fromScale(1, 1), amber)
	end
	local rail = panel(gui, UDim2.new(1, -34, 0.22, 0), UDim2.fromScale(0, 0.56) + UDim2.fromOffset(12, 0), ink)
	local levels = Config.DevStand.platformHeights
	for _, v in levels do
		panel(rail, UDim2.new(0, 2, 1 - v / levels[#levels], -1), UDim2.fromOffset(8, 2), Color3.fromRGB(147, 171, 193))
	end
	pin = panel(rail, UDim2.new(), UDim2.fromOffset(20, 8), mint)
end

function Hud.cooldown(name: string, duration: number)
	local row = panel(gui, UDim2.new(), UDim2.fromOffset(158, 32), ink)
	local l = label(row, UDim2.fromOffset(9, 0), UDim2.new(1, -18, 1, -3))
	local bar = panel(row, UDim2.new(0, 0, 1, -3), UDim2.new(1, 0, 0, 3), mint)
	table.insert(
		timers,
		{ row = row, bar = bar, label = l, name = name, finish = os.clock() + duration, duration = duration }
	)
end

function Hud.update(c: Model, y: number, hands: { any })
	if current ~= c then
		current = c
		for _, t in timers do
			t.row:Destroy()
		end
		table.clear(timers)
		table.clear(seen)
	end
	local h = c:FindFirstChildOfClass("Humanoid")
	if not h then
		return
	end
	local levels = Config.DevStand.platformHeights
	pin.Position = UDim2.new(0, -4, 1 - math.clamp(y / levels[#levels], 0, 1), -4)
	local p = Config.Prototype.profiles[c:GetAttribute("Profile") or 1]
	status.Text = string.format(
		"HP  %d     H  Лечение ×%d     ◇  %d",
		math.ceil(h.Health),
		c:GetAttribute("Supplies") or 0,
		c:GetAttribute("Score") or 0
	)
	hp.Size = UDim2.fromOffset(246 * h.Health / h.MaxHealth, 5)
	info.Text = string.format("Q  %s    F  %d/%d    R  Заряд", p.name, c:GetAttribute("Charges") or 0, p.capacity)
	for i, hand in hands do
		bars[i].Size = UDim2.fromScale(hand.view:GetStamina() / hand.view:StaminaParams().MaxStamina, 1)
		bars[i].BackgroundColor3 = if hand.state == "Gripping" then amber else mint
	end
	for key, title in { ReloadEnd = "Заряд", HealEnd = "Лечение" } do
		local finish = c:GetAttribute(key) or 0
		if finish > (seen[key] or 0) then
			seen[key] = finish
			local left = finish - workspace:GetServerTimeNow()
			if left > 0 then
				Hud.cooldown(title, left)
			end
		end
	end
	for i = #timers, 1, -1 do
		local t = timers[i]
		local left = t.finish - os.clock()
		if left <= 0 then
			t.row:Destroy()
			table.remove(timers, i)
		else
			t.row.Position = UDim2.new(0, 14, 0.42, (i - 1) * 37)
			t.label.Text = string.format("%s    %.1f с", t.name, left)
			t.bar.Size = UDim2.new(left / t.duration, 0, 0, 3)
		end
	end
end
return Hud

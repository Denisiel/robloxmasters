--!strict
local Config = require(game.ReplicatedStorage.Shared.Config)
local Hud = {}
local ink = Color3.fromRGB(15, 24, 36)
local mint = Color3.fromRGB(89, 234, 201)
local gui: ScreenGui
local pin: Frame
local timers: { any } = {}
local current: Model? = nil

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
	local rail = panel(gui, UDim2.new(1, -34, 0.22, 0), UDim2.fromScale(0, 0.56) + UDim2.fromOffset(12, 0), ink)
	local levels = Config.DevStand.platformHeights
	for _, v in levels do
		panel(rail, UDim2.new(0, 2, 1 - v / levels[#levels], -1), UDim2.fromOffset(8, 2), Color3.fromRGB(147, 171, 193))
	end
	pin = panel(rail, UDim2.new(), UDim2.fromOffset(20, 8), mint)
end

function Hud.cooldown(name: string, duration: number)
	if duration <= 0 then
		return
	end
	local row = panel(gui, UDim2.new(0, 18, 1, -18), UDim2.fromOffset(178, 39), ink)
	row.Name = "Cooldown"
	row.AnchorPoint = Vector2.new(0, 1)
	row.BackgroundTransparency = 0.1
	local l = label(row, UDim2.fromOffset(11, 2), UDim2.new(1, -22, 0, 24))
	l.Text = name
	local track = panel(row, UDim2.fromOffset(11, 27), UDim2.new(1, -22, 0, 4), Color3.fromRGB(54, 72, 86))
	local bar = panel(track, UDim2.new(), UDim2.fromScale(1, 1), mint)
	bar.Name = "Remaining"
	table.insert(
		timers,
		{ row = row, bar = bar, label = l, name = name, finish = os.clock() + duration, duration = duration }
	)
end

function Hud.update(c: Model, y: number)
	if current ~= c then
		current = c
		for _, t in timers do
			t.row:Destroy()
		end
		table.clear(timers)
	end
	local levels = Config.DevStand.platformHeights
	pin.Position = UDim2.new(0, -4, 1 - math.clamp(y / levels[#levels], 0, 1), -4)
	for i = #timers, 1, -1 do
		local t = timers[i]
		local left = t.finish - os.clock()
		if left <= 0 then
			t.row:Destroy()
			table.remove(timers, i)
		else
			t.row.Position = UDim2.new(0, 18, 1, -18 - (i - 1) * 46)
			t.label.Text = string.format("%s    %.1f с", t.name, left)
			t.bar.Size = UDim2.fromScale(math.clamp(left / t.duration, 0, 1), 1)
		end
	end
end
return Hud

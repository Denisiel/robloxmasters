--!strict
local Config = require(game.ReplicatedStorage.Shared.Config)
local Hud = {}
local ink = Color3.fromRGB(29, 21, 19)
local brass = Color3.fromRGB(193, 149, 92)
local ivory = Color3.fromRGB(255, 235, 194)
local glow = Color3.fromRGB(255, 190, 97)
local gui: ScreenGui
local pin: Frame
local timers: { any } = {}
local current: Model? = nil
local levels = Config.DevStand.platformHeights
local summit = levels[#levels]

local function panel(parent: Instance, pos: UDim2, size: UDim2, color: Color3, radius: number): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = color
	if radius > 0 then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, radius)
		corner.Parent = f
	end
	f.Parent = parent
	return f
end

local function outline(parent: Frame, color: Color3, width: number)
	local line = Instance.new("UIStroke")
	line.Color = color
	line.Thickness = width
	line.Parent = parent
end

local function diamond(parent: Frame, pos: UDim2, size: number, color: Color3): Frame
	local d = panel(parent, pos, UDim2.fromOffset(size, size), color, 1)
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Rotation = 45
	return d
end

local function caption(parent: Frame, x: number, width: number, right: boolean): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(x, 6)
	l.Size = UDim2.fromOffset(width, 22)
	l.Text = ""
	l.Font = if right then Enum.Font.GothamMedium else Enum.Font.GothamBold
	l.TextColor3 = if right then glow else ivory
	l.TextSize = if right then 13 else 15
	l.TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end

function Hud.start(player: Player)
	gui = Instance.new("ScreenGui")
	gui.Name = "Ascent"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local rail = panel(gui, UDim2.new(1, -32, 0.24, 0), UDim2.new(0, 8, 0.52, 0), ink, 4)
	rail.Name = "Altitude"
 rail.Visible=false
	rail.BackgroundTransparency = 0.13
	outline(rail, brass, 1)
	panel(rail, UDim2.new(0.5, -1, 0, 0), UDim2.new(0, 2, 1, 0), Color3.fromRGB(118, 87, 56), 0)
	for i, v in levels do
		local y = 1 - v / summit
		if i == 1 or i == #levels then
			outline(diamond(rail, UDim2.fromScale(0.5, y), 9, ink), brass, 1)
		else
			local tick = panel(rail, UDim2.new(0.5, -8, y, -1), UDim2.fromOffset(16, 2), brass, 1)
			outline(tick, ink, 1)
		end
	end
	pin = diamond(rail, UDim2.fromScale(0.5, 1), 13, glow)
	pin.Name = "Player"
	outline(pin, ink, 2)
	panel(pin, UDim2.fromOffset(4, 4), UDim2.fromOffset(5, 5), ink, 1)
end

function Hud.cooldown(name: string, duration: number)
	if duration <= 0 then
		return
	end
	local row = panel(gui, UDim2.new(0, -210, 1, -18), UDim2.fromOffset(202, 48), ink, 7)
	row.Name = "Cooldown"
	row.AnchorPoint = Vector2.new(0, 1)
	row.BackgroundTransparency = 0.06
	outline(row, brass, 1.5)
	local wash = Instance.new("UIGradient")
	wash.Color = ColorSequence.new(Color3.fromRGB(255, 248, 235), Color3.fromRGB(166, 154, 151))
	wash.Parent = row
	local seal = diamond(row, UDim2.fromOffset(25, 24), 23, Color3.fromRGB(63, 43, 29))
	outline(seal, brass, 1)
	if name == "Dash" then
		for i = 0, 1 do
			for _, side in { -1, 1 } do
				local slash = panel(row, UDim2.fromOffset(17 + i * 7, 23 + side * 3), UDim2.fromOffset(9, 3), ivory, 1)
				slash.Rotation = -side * 45
			end
		end
	end
	local title = caption(row, 50, 87, false)
	title.Text = name
	local clock = caption(row, 137, 52, true)
	local track = panel(row, UDim2.fromOffset(50, 32), UDim2.fromOffset(139, 5), Color3.fromRGB(86, 65, 48), 2)
	local bar = panel(track, UDim2.new(), UDim2.fromScale(1, 1), glow, 2)
	bar.Name = "Remaining"
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(211, 162, 112), Color3.new(1, 1, 1))
	gradient.Parent = bar
	table.insert(timers, { row = row, bar = bar, label = clock, start = os.clock(), duration = duration })
end

function Hud.update(c: Model, y: number)
	if current ~= c then
		current = c
		for _, t in timers do
			t.row:Destroy()
		end
		table.clear(timers)
	end
	pin.Position = UDim2.fromScale(
		0.5,
		1
			- math.clamp(
				y
					/ (
						if (game.Players.LocalPlayer:GetAttribute("RunZone") or 0) > 0
							then require(game.ReplicatedStorage.Shared.RunRules).height
							else summit
					),
				0,
				1
			)
	)
	local now = os.clock()
	local i = 1
	while i <= #timers do
		local t = timers[i]
		local age = now - t.start
		local left = t.duration - age
		if left <= 0 then
			t.row:Destroy()
			table.remove(timers, i)
		else
			local slide = math.clamp(1 - age / 0.18, 0, 1) ^ 3
			t.row.Position = UDim2.new(0, 20 - 230 * slide, 1, -20 - (i - 1) * 57)
			t.label.Text = string.format("%.1f s", math.ceil(left * 10) / 10)
			t.bar.Size = UDim2.fromScale(left / t.duration, 1)
			i += 1
		end
	end
end
return Hud

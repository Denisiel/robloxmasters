--!strict
-- Экран до запуска контроллеров. Не привязан к респавну персонажа.
local first = game:GetService("ReplicatedFirst")
local player = game:GetService("Players").LocalPlayer
local starter = game:GetService("StarterGui")
local inputs = game:GetService("UserInputService")
local actions = game:GetService("ContextActionService")
local tweens = game:GetService("TweenService")

local rgb = Color3.fromRGB
local v = Vector2.new
local px = UDim2.fromOffset
local full = UDim2.fromScale(1, 1)
local ink = rgb(9, 14, 18)
local brass = rgb(222, 164, 91)
local light = rgb(255, 233, 192)
local gui = Instance.new("ScreenGui")
gui.Name = "Arrival"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")
local function box(p: Instance, x: number, y: number, w: number, h: number, c: Color3, alpha: number?): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = c
	f.BackgroundTransparency = alpha or 0
	f.Position = px(x, y)
	f.Size = px(w, h)
	f.Parent = p
	return f
end
local function gradient(f: GuiObject, a: Color3, b: Color3, angle: number)
	local g = Instance.new("UIGradient")
	g.Rotation = angle
	g.Color = ColorSequence.new(a, b)
	g.Parent = f
	return g
end
local function round(f: GuiObject, r: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, r)
	corner.Parent = f
end
local function stroke(f: GuiObject, c: Color3, w: number)
	local s = Instance.new("UIStroke")
	s.Color = c
	s.Thickness = w
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = f
	return s
end
local function animate(o: Instance, time: number, props: any)
	local t = tweens:Create(o, TweenInfo.new(time, Enum.EasingStyle.Sine), props)
	t:Play()
	return t
end
local root = box(gui, 0, 0, 0, 0, ink)
root.Size = full
first:RemoveDefaultLoadingScreen()
local core: { [Enum.CoreGuiType]: boolean } = {}
for _, id in
	{
		Enum.CoreGuiType.Chat,
		Enum.CoreGuiType.Backpack,
		Enum.CoreGuiType.PlayerList,
		Enum.CoreGuiType.Health,
		Enum.CoreGuiType.EmotesMenu,
	}
do
	pcall(function()
		core[id] = starter:GetCoreGuiEnabled(id)
		starter:SetCoreGuiEnabled(id, false)
	end)
end
actions:BindActionAtPriority("IntroBlock", function()
	return Enum.ContextActionResult.Sink
end, false, 5000, unpack(Enum.PlayerActions:GetEnumItems()))
local prompts = game:GetService("ProximityPromptService")
local prior = prompts.Enabled
prompts.Enabled = false
local white = rgb(255, 255, 255)
local sky = box(root, 0, 0, 1600, 900, white)
sky.AnchorPoint = v(0.5, 0.5)
sky.Position = UDim2.fromScale(0.5, 0.5)
local scale = Instance.new("UIScale", sky)
local grad = gradient(sky, ink, ink, 90)
grad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(9, 16, 22)),
	ColorSequenceKeypoint.new(0.43, rgb(46, 68, 75)),
	ColorSequenceKeypoint.new(0.68, rgb(153, 118, 86)),
	ColorSequenceKeypoint.new(1, ink),
})
local rand = Random.new(47)
local function line(p: Instance, x: number, y: number, a: number, b: number, w: number, c: Color3, alpha: number?)
	local d = v(a - x, b - y)
	local f = box(p, (x + a) * 0.5, (y + b) * 0.5, d.Magnitude + 0.5, w, c, alpha)
	f.AnchorPoint = v(0.5, 0.5)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
	return f
end
for _ = 1, 105 do
	local d = rand:NextInteger(1, 2)
	box(sky, rand:NextInteger(0, 1600), rand:NextInteger(0, 440), d, d, light, rand:NextNumber(0.42, 0.91))
end
local function disc(x: number, y: number, d: number, c: Color3, alpha: number)
	local f = box(sky, x - d / 2, y - d / 2, d, d, c, alpha)
	round(f, d)
	return f
end
for i = 16, 1, -1 do
	disc(1150, 344, 290 + i * 21, brass, 0.985)
end
stroke(disc(1150, 344, 346, white, 1), brass, 1).Transparency = 0.43
local sun = disc(1150, 344, 295, white, 0)
gradient(sun, rgb(255, 232, 177), rgb(200, 126, 69), 90)
for i = 1, 3 do
	local c = ({ rgb(67, 80, 81), rgb(43, 57, 62), rgb(22, 32, 39) })[i]
	for x = 0, 1700, 65 do
		local y = rand:NextInteger(390, 560) + i * 74 + 82 * math.max(0, 1 - math.abs(x - 1150) / 260)
		local peak = box(sky, x, y, 330, 330, c)
		peak.Rotation = 45
		peak.AnchorPoint = v(0.5, 0.5)
		box(sky, x - 55, y, 130, 600, c)
	end
end
-- Силуэт башни и подвесной мост.
local function tower(x: number, y: number, w: number, c: Color3)
	box(sky, x - w / 2, y, w, 1000 - y, c)
	for j = 0, 3 do
		box(sky, x - w / 2 + j * w * 0.28, y - w * 0.12, w * 0.16, w * 0.13, c)
	end
	for _, dy in { 0, 17, 106, 185 } do
		box(sky, x - w * 0.56, y + dy, w * 1.12, 7, c)
	end
	for _, dx in { -0.26, 0, 0.26 } do
		box(sky, x + w * dx - 3, y + 45, 6, 26, brass, 0.23)
	end
end
local stone = rgb(18, 25, 30)
tower(1144, 320, 86, stone)
tower(1102, 413, 61, stone)
tower(1203, 390, 68, stone)
box(sky, 1139, 240, 3, 82, stone)
for i = 0, 51 do
	box(sky, 1141 + i, 243 + math.sin(i / 10) * 4, 1.1, 21 - i * 0.18, rgb(107, 50, 35))
end
for j = 0, 10 do
	box(sky, 1054 + j * 10, 532 - j * 5, 200 - j * 14, 368 + j * 5, stone)
end
tower(1520, 369, 112, ink)
for i = 0, 24 do
	local x = 1224 + i * 10
	local function sag(k: number)
		return 463 - k * 1.5 + 56 * math.sin(k * math.pi / 25)
	end
	local y = sag(i)
	line(sky, x, y, x + 10, sag(i + 1), 7, stone)
	line(sky, x, y - 32, x + 10, sag(i + 1) - 32, 2, stone)
	if i % 2 == 0 then
		box(sky, x, y - 32, 2, 34, stone)
	end
end
local shade = box(root, 0, 0, 0, 0, ink)
shade.Size = full
gradient(shade, white, white, 0).Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.02),
	NumberSequenceKeypoint.new(0.32, 0.14),
	NumberSequenceKeypoint.new(0.69, 1),
	NumberSequenceKeypoint.new(1, 0.87),
})
local bottom = box(root, 0, 0, 0, 0, ink)
bottom.Size = full
gradient(bottom, white, white, 90).Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.48),
	NumberSequenceKeypoint.new(0.23, 1),
	NumberSequenceKeypoint.new(0.56, 1),
	NumberSequenceKeypoint.new(1, 0.01),
})
for i = 1, 22 do
	local dot = box(root, 0, 0, if i % 3 == 0 then 3 else 2, if i % 3 == 0 then 3 else 2, brass, 0.87)
	dot.Rotation = 45
	local x = rand:NextNumber(0.03, 0.99)
	local y = rand:NextNumber(0.68, 1)
	dot.Position = UDim2.fromScale(x, y)
	tweens
		:Create(
			dot,
			TweenInfo.new(rand:NextNumber(4, 10), Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Position = UDim2.fromScale(x + 0.032, y - 0.18), BackgroundTransparency = rand:NextNumber(0.3, 0.7) }
		)
		:Play()
end
local panel = box(root, 0, 0, 680, 380, ink, 1)
panel.AnchorPoint = v(0.5, 0.5)
local uiScale = Instance.new("UIScale", panel)
local function layout()
	local s = root.AbsoluteSize
	scale.Scale = math.max(s.X / 1600, s.Y / 900)
	local portrait = s.X < s.Y * 1.15
	uiScale.Scale = math.min(s.X / (if portrait then 780 else 1430), s.Y / 670, 1.65)
	panel.Position = UDim2.fromScale(if portrait then 0.5 else 0.31, if portrait then 0.64 else 0.52)
	sky.Position = UDim2.fromScale(
		if portrait
			then 0.5 - math.min(350 * scale.Scale / math.max(1, s.X), 800 * scale.Scale / math.max(1, s.X) - 0.5)
			else 0.5,
		0.5
	)
	shade.BackgroundTransparency = if portrait then 0.55 else 0
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
layout()
local function label(
	p: Instance,
	y: number,
	h: number,
	str: string,
	size: number,
	c: Color3,
	font: Enum.Font
): TextLabel
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, 0, 0, h)
	t.Position = px(0, y)
	t.BackgroundTransparency = 1
	t.Font = font
	t.TextColor3 = c
	t.TextSize = size
	t.Text = str
	t.Parent = p
	return t
end
local emblem = box(panel, 340, 44, 48, 48, ink, 0.28)
emblem.AnchorPoint = v(0.5, 0.5)
emblem.Rotation = 45
stroke(emblem, brass, 2)
local inner = box(emblem, 10, 10, 28, 28, brass, 1)
stroke(inner, brass, 1)
box(inner, 8, 8, 12, 12, light)
for _, sign in { -1, 1 } do
	line(panel, 340 + sign * 54, 44, 340 + sign * 178, 44, 1, brass, 0.2)
	box(panel, 336 + sign * 184, 40, 8, 8, brass).Rotation = 45
end
local title = label(panel, 92, 94, "SOULLESS", 80, white, Enum.Font.GothamBold)
title.TextStrokeTransparency = 0.66
title.TextStrokeColor3 = ink
gradient(title, light, rgb(225, 177, 116), 90)
label(panel, 187, 28, "H I G H L A N D   H A V E N", 15, brass, Enum.Font.GothamMedium)
local loading = label(panel, 249, 38, "L O A D I N G", 17, light, Enum.Font.GothamMedium)
local track = box(panel, 189, 300, 302, 2, brass, 0.74)
local bar = box(track, 0, 0, 84, 2, light)
local loop = tweens:Create(
	bar,
	TweenInfo.new(0.95, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	{ Position = px(218, 0) }
)
loop:Play()
local button = Instance.new("TextButton")
button.Name = "Play"
button.AnchorPoint = v(0.5, 0.5)
button.Position = px(340, 276)
button.Size = px(318, 70)
button.Text = ""
button.BackgroundColor3 = rgb(43, 34, 28)
button.AutoButtonColor = false
button.Visible = false
button.Parent = panel
round(button, 7)
stroke(button, brass, 2)
local border = box(button, 5, 5, 308, 60, brass, 1)
round(border, 4)
stroke(border, brass, 1).Transparency = 0.6
local caption = label(button, 0, 70, "P L A Y", 22, light, Enum.Font.GothamBold)
for _, x in { 31, 278 } do
	box(button, x, 30, 9, 9, brass).Rotation = 45
end
local function hover(active: boolean)
	animate(button, 0.18, { BackgroundColor3 = if active then rgb(109, 68, 37) else rgb(43, 34, 28) })
	animate(caption, 0.18, { TextColor3 = if active then white else light })
end
button.MouseEnter:Connect(function()
	hover(true)
end)
button.MouseLeave:Connect(function()
	hover(false)
end)
local curtain = box(gui, 0, 0, 0, 0, ink)
curtain.Size = full
animate(curtain, 0.48, { BackgroundTransparency = 1 })
local controls: any = nil
local ready = false
local started = false
local function enter()
	if not ready or started then
		return
	end
	started = true
	button.Active = false
	animate(curtain, 0.32, { BackgroundTransparency = 0 }).Completed:Wait()
	root.Visible = false
	for id, visible in core do
		pcall(function()
			starter:SetCoreGuiEnabled(id, visible)
		end)
	end
	player:SetAttribute("EnterHub", true)
	local deadline = os.clock() + 5
	repeat
		task.wait()
	until player:GetAttribute("HubActive") or os.clock() > deadline
	if controls then
		controls:Enable()
	end
	actions:UnbindAction("IntroBlock")
	prompts.Enabled = prior
	animate(curtain, 0.55, { BackgroundTransparency = 1 }).Completed:Wait()
	gui:Destroy()
end
button.Activated:Connect(enter)
local key = inputs.InputBegan:Connect(function(input, processed)
	if not processed and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA) then
		enter()
	end
end)
gui.Destroying:Connect(function()
	key:Disconnect()
end)
local now = os.clock()
local scripts = player:WaitForChild("PlayerScripts")
local char = player.Character or player.CharacterAdded:Wait()
char:WaitForChild("Humanoid")
char:WaitForChild("HumanoidRootPart")
local module = scripts:WaitForChild("PlayerModule", 8)
if module then
	pcall(function()
		controls = (require :: any)(module):GetControls()
		controls:Disable()
	end)
end
if not game:IsLoaded() then
	game.Loaded:Wait()
end
while
	not player:GetAttribute("ClientPrepared")
	or not player.Character
	or not player.Character:FindFirstChild("HumanoidRootPart")
	or os.clock() - now < 1.1
do
	task.wait(0.05)
end
loop:Cancel()
loading.Visible = false
track.Visible = false
inputs.MouseBehavior = Enum.MouseBehavior.Default
inputs.MouseIconEnabled = true
button.Visible = true
ready = true
button.Position = px(340, 286)
animate(button, 0.28, { Position = px(340, 276) })

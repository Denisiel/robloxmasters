--!strict
local Art = require(script.Parent.ImportedArt)
local H: any = {}
local V = Vector3.new
local C = Color3.fromRGB
local CF = CFrame.new
local rot = CFrame.Angles
local wood = C(105, 60, 46)
local trim = C(194, 126, 69)
local dark = C(42, 40, 52)
local stone = C(81, 81, 96)
local gold = C(255, 182, 82)
local snow = C(232, 222, 210)
local M = Enum.Material
local root: Folder
H.sites = { sell = V(-16, 0, -12), identify = V(16, 0, -12) }
function H.part(
	parent: Instance,
	name: string,
	size: Vector3,
	pos: Vector3,
	col: Color3,
	solid: boolean,
	mat: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = pos
	p.Color = col
	p.Material = mat or M.SmoothPlastic
	p.CanCollide = solid
	p.CanTouch = false
	p.CanQuery = solid
	p.CastShadow = true
	if solid then
		p:AddTag("Climbable")
	end
	p.Parent = parent
	return p
end
local function block(name: string, size: Vector3, pos: Vector3, col: Color3, solid: boolean?, mat: Enum.Material?): Part
	return H.part(root, name, size, pos, col, solid == true, mat)
end
local function disc(pos: Vector3, d: number, h: number, col: Color3, solid: boolean?): Part
	local p = block("Ring", V(h, d, d), pos, col, solid)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame *= rot(0, 0, math.pi / 2)
	return p
end
local function beam(a: Vector3, b: Vector3, w: number, col: Color3)
	local p = block("Beam", V(w, w, (b - a).Magnitude), (a + b) / 2, col)
	p.CFrame = CFrame.lookAt(p.Position, b)
end
local function light(pos: Vector3, range: number)
	local p = block("Glow", V(0.55, 0.75, 0.55), pos, gold, false, M.Neon)
	local l = Instance.new("PointLight")
	l.Color = gold
	l.Brightness = 1.6
	l.Range = range
	l.Parent = p
	return p
end
local function sign(pos: Vector3, str: string)
	local plate = block("Sign", V(11, 2, 0.4), pos, dark)
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back
	surface.CanvasSize = Vector2.new(660, 120)
	surface.LightInfluence = 0
	surface.Parent = plate
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 65
	label.TextColor3 = C(255, 223, 164)
	label.Text = str
	label.Parent = surface
	for _, i in { -1, 1 } do
		block("Rim", V(11, 0.09, 0.5), pos + V(0, i * 0.95, 0), trim)
	end
end
local function lodge(pos: Vector3, col: Color3, title: string)
	local base = pos + V(0, 0, -4)
	for i = -1, 1, 2 do
		for j = -1, 1, 2 do
			local p = base + V(6 * i, 0, j * 4)
			block("Post", V(0.65, 9, 0.65), p + V(0, 4.5, 0), wood, true, M.Wood)
			for _, h in { 0.7, 6.6 } do
				block("Brace", V(0.86, 0.43, 0.86), p + V(0, h, 0), trim)
			end
		end
		local roof = block("Roof", V(8.7, 0.65, 12), base + V(3.65 * i, 10, 0), col)
		roof.CFrame *= rot(0, 0, -i * 0.52)
		beam(base + V(0, 12.25, 5.9), base + V(7.5 * i, 7.95, 5.9), 0.43, trim)
		light(pos + V(5 * i, 5.9, 0), 11)
	end
	for j = 1, 10 do
		block("Boards", V(12, 0.86, 0.55), base + V(0, j * 0.9, -4), wood, true, M.WoodPlanks)
	end
	block("Counter", V(11, 2, 0.9), pos + V(0, 1, 1.8), wood, true, M.Wood)
	block("Oak", V(11.6, 0.24, 1.7), pos + V(0, 2.1, 1.8), trim, true)
	sign(pos + V(0, 8, 2.2), title)
	for i = -5, 5 do
		block("Awning", V(1, 0.9, 0.22), pos + V(i, 6.6, 1), if i % 2 == 0 then col else snow)
	end
end
function H.build()
	Art.items()
	root = Instance.new("Folder")
	root.Name = "Haven"
	root.Parent = workspace
	local sky = game:GetService("Lighting")
	sky.ClockTime = 17.75
	sky.Brightness = 2.3
	sky.Ambient = C(109, 91, 116)
	sky.OutdoorAmbient = C(133, 138, 164)
	sky.GlobalShadows = true
	local haze = sky:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere", sky)
	haze.Density = 0.43
	haze.Color = C(243, 199, 170)
	haze.Decay = C(123, 115, 157)
	haze.Haze = 2.4
	block("Island", V(108, 20, 98), V(0, -10, 0), C(66, 72, 81), true, M.Slate)
	block("Square", V(80, 0.4, 74), V(0, -0.19, 0), C(113, 102, 105), true, M.Cobblestone)
	for j = -6, 6 do
		block("Walk", V(10, 0.12, 3.8), V(0, 0.01, 4 * j + 5), C(146, 103, 79), true, M.WoodPlanks)
	end
	for _, i in { -1, 1 } do
		block("Inlay", V(0.16, 0.05, 52), V(4.85 * i, 0.09, 5), trim)
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Arrival"
	spawn.Transparency = 1
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Size = V(3, 0.2, 3)
	spawn.Position = V(0, 0.16, 23)
	spawn.Parent = root
	lodge(H.sites.sell, C(170, 62, 47), "MERCHANT")
	lodge(H.sites.identify, C(45, 105, 107), "APPRAISER")
	disc(V(0, 0.08, -6), 12, 0.2, dark, true)
	disc(V(0, 0.21, -6), 10, 0.15, stone, true)
	for i = 1, 12 do
		local a = i * math.pi / 6
		block("Hearth", V(1.38, 0.8, 1), V(2.4 * math.sin(a), 0.58, -6 + 2.4 * math.cos(a)), dark, true).CFrame *= rot(
			0,
			a,
			0
		)
	end
	for i = 1, 5 do
		block("Log", V(0.6, 0.65, 3.8), V(0, 0.8 + i * 0.1, -6), wood, true, M.Wood).CFrame *= rot(0, i * 1.3, 0)
	end
	local flame = light(V(0, 1.55, -6), 18)
	local fire = Instance.new("Fire")
	fire.Size = 5
	fire.Heat = 6
	fire.Parent = flame
	for i = -1, 1, 2 do
		for j = 0, 3 do
			local a = V(i * 8, 0, 19 - j * 9)
			block("Bollard", V(0.55, 4, 0.55), a + V(0, 2, 0), wood, true)
			light(a + V(0, 4.55, 0), 9).Transparency = 1
			Art.place(root, "Lantern", CF(a + V(0, 4.55, 0)), 0.72)
		end
	end
	for i = 0, 15 do
		local function pt(n: number)
			return V(-16 + n * 2, 11 - 3.1 * math.sin(math.pi * n / 16), -11)
		end
		beam(pt(i), pt(i + 1), 0.065, dark)
		if i % 2 == 1 then
			local p = block("Bulb", V(0.38, 0.48, 0.38), pt(i) - V(0, 0.24, 0), gold, false, M.Neon)
			p.Shape = Enum.PartType.Ball
		end
	end
	for i = -1, 1, 2 do
		Art.place(root, "Supply", CF(20 * i, 1.08, -7) * rot(0, i * 0.22, 0), 1)
		Art.place(root, "Supply", CF(22 * i, 0.79, -6) * rot(0, -i * 0.35, 0), 0.73)
		Art.place(root, "Wayfinder", CF(6 * i, 0.1, 17), 1)
	end
	local rng = Random.new(76)
	for j = 0, 35 do
		local a = j * math.pi / 18
		local dir = V(math.sin(a), 0, math.cos(a))
		local dist = rng:NextInteger(135, 220)
		local h = rng:NextInteger(36, 96)
		local p = dir * dist
		local slope = rot(0, a, math.pi / 4)
		local size = h * 1.414
		local peak = block("Peak", V(size, size, 48), p, C(80, 87, 108), false, M.Slate)
		peak.CFrame *= slope
		local cap = block("Snow", V(size * 0.24, size * 0.24, 49), p + V(0, h * 0.76, 0), snow, false, M.Snow)
		cap.CFrame *= slope
		local foot = V(dir.X * 51, 0, dir.Z * 46)
		local k = rng:NextNumber(0.65, 1.35)
		block("Trunk", V(1.3, 12, 1.3), foot + V(0, 6, 0), wood, true)
		for i = 1, 4 do
			local d = (12 - i * 2) * k
			block("Pine", V(d, 4 * k, d), foot + V(0, (4 + i * 3) * k, 0), C(26 + i * 6, 57 + i * 7, 60 + i * 6)).CFrame *= rot(
				0,
				a + i * 0.31,
				0
			)
		end
	end
	for i = -4, 4 do
		local h = 5 + math.abs(i) * 3
		local base = V(i * 8, h / 2, -34)
		block("Bluff", V(8, h, 13), base, stone, true, M.Slate)
		block("Lip", V(8, 0.42, 13), base + V(0, h / 2, 0), snow, false, M.Snow)
	end
	for i = -1, 1, 2 do
		for j = 0, 4 do
			local h = 5 + j * 3
			block("Buttress", V(10, h, 7), V(i * 34, h / 2, 13 - j * 7), stone, true, M.Rock)
		end
	end
	for _, side in { -1, 1 } do
		for j = 0, 3 do
			local p = V(side * (22 + j * 1.6), 0, 8 - j * 5)
			block("Timber", V(1.3, 9, 1.3), p + V(0, 4.5, 0), wood, true)
			for k = 1, 4 do
				local d = (12 - 2 * k)
				block("Fir", V(d, 3, d), p + V(0, 4 + k * 2.35 + j, 0), C(24 + k * 5, 64 + k * 9, 66 + k * 6)).CFrame *= rot(
					0,
					0.35 * k,
					0
				)
			end
		end
		for j = 0, 2 do
			local p = V(side * (11 + j * 5), 0, 8)
			block("Bench", V(4.7, 0.45, 1.6), p + V(0, 1.5, 0), trim, true, M.WoodPlanks)
			for _, x in { -1.6, 1.6 } do
				block("Leg", V(0.44, 1.4, 1.3), p + V(x, 0.7, 0), wood, true)
			end
		end
		local top = V(side * 17, 20, -28)
		block("Mast", V(0.55, 11, 0.55), top - V(0, 5, 0), wood, true)
		block(
			"Banner",
			V(3.6, 2.1, 0.16),
			top + V(side * 1.85, -1, 0),
			if side < 0 then C(182, 62, 38) else C(33, 145, 137)
		)
	end
	for i = -8, 8 do
		local x = i * 2
		local y = 11 + 0.013 * x * x
		block("Bridge", V(1.96, 0.45, 3.8), V(x, y, -31), wood, true, M.WoodPlanks)
		for _, z in { -33, -29 } do
			block("Tie", V(0.13, 2.6, 0.13), V(x, y + 1.3, z), trim)
			if i < 8 then
				beam(V(x, y + 2.6, z), V(x + 2, 13.6 + 0.013 * (x + 2) ^ 2, z), 0.14, wood)
			end
		end
	end
	for i = 0, 19 do
		local a = i * math.pi / 10
		local p = V(math.sin(a) * 41, 0, math.cos(a) * 41)
		if p.Z > 29 or math.abs(p.X) > 39 then
			block("Fence", V(13, 2, 0.65), p + V(0, 1, 0), wood, true).CFrame *= rot(0, a, 0)
		end
	end
end
return H

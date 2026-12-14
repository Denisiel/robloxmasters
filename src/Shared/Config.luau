--!strict
-- Все числа игры. Источники значений указаны в docs/climbing.md и docs/surfaces.md.

local Config = {}

Config.Movement = { walkSpeed = 22, sprintSpeed = 32 }
Config.Controls = {
 Sprint = { "LeftShift", "RightShift" },
 Dash = { "LeftAlt", "RightAlt" },
 Mantle = { "Space" },
 Heal = { "H" },
 UseItem = { "F" },
 CycleItem = { "Q" },
 Reload = { "R" },
 GrabLeft = { "MouseButton1" },
 GrabRight = { "MouseButton2" },
}

-- GDD-15 TEST, только для изолированной сборки.
Config.Prototype = {
	mantleTime = 0.3,
	maxHealth = 100, regenDelay = 8, regenRate = 2,
	fallDamage = 10, heal = 30, healTime = 1.5, supplies = 5,
	range = 150,
	profiles = {
		{ name = "Искра", power = 15, capacity = 8, rate = 3, reload = 2 },
		{ name = "Пульс", power = 10, capacity = 12, rate = 5, reload = 2.5 },
		{ name = "Руна", power = 25, capacity = 4, rate = 1.5, reload = 3 },
	},
}

Config.Climb = {
	staminaMax = 100,
	hangOneHand = 4,
	hangTwoHands = 1.5,
	grabCost = 8,
	regenFree = 6,
	regenRest = 20,
	reach = 15,
	reachTime = 0.15,
	inputLatencyMax = 0.1,
	fallRegrabWindow = 0.7,
	flightRegrabWindow = 1.5,
	fallLethalHeight = 150,
	fallSafeHeight = 30,
	pullSpeedNormal = 3,
	pullSpeedCareful = 1.5,
	restLength = 3,
	tornLockout = 0.2,
	aimAssistRadius = 2,
	grabRadius = 1,
	edgeGrabTolerance = 0.65,
	gripHandWidth = 1.3, -- мировой размер ладони; не зависит от разрешения
	edgeMinUpDot = 0.9961947, -- наклон верхней грани не более 5 градусов
	swingForce = 60,
	swingDampOne = 0.2,
	swingDampTwo = 1.5,
	dashCost = 15,
	dashSpeed = 45,
	catchSpeedMax = 60,
	catchExtraCost = 15,
	staminaSyncInterval = 0.5,
	serverTickRate = 10,
	reachTolerance = 2,
	lagReachMax = 6,
	holdDistanceSlack = 4,
	speedLimitHolding = 120,
	speedLimitAny = 450,
	violationsToTear = 3,
	remoteRateLimit = 20,
	aimRayExtra = 40,
	gridCell = 16,
	gridRadiusExtra = 4,
	shoulderOffsetX = 1.2,
	shoulderOffsetY = 1.5,
	staminaSnapDiff = 5,
	staminaSmoothTime = 0.3,
	noFallGrace = 1,
	noFallMinDrop = 0.1,
	groundProbeExtra = 1,
	sameGripMinDist = 1,
	platformSpacingMin = 40,
	platformSpacingMax = 60,
	alignMaxTorque = 4000,
	alignResponsiveness = 25,
}

-- Лазание без физической раскачки: позицию тела на хвате задаёт скрипт, см. docs/climbing.md.
Config.Hang = {
	handId = "Default",
	hangOffset = 3,
	wallStandoff = 1.5,
	anchorBlendTime = 0.4,
	freeHandOffset = { x = 1.2, y = -1, z = -2.5 },
}

-- Руки-спрайты, перезарядка, общая стамина, движение и деш на хвате. Код читает раздел через SpriteConfig.
Config.SpriteHands = {
	-- false возвращает 3D-модель руки (на ней позже будут перчатки).
	USE_SPRITE_HANDS = true,
	GRIP_COOLDOWN = 0,
	-- Ближе этого две закреплённые руки рисуются одним спрайтом в середине: примерно ширина руки.
	MERGE_MAX_DISTANCE = 1.2,
	TWO_HAND_DRAIN_MULT = 1.0,
	TWO_HAND_PULL_SPEED_MULT = 1.0,
	MAX_RED_OPACITY = 0.7,
	redColor = { r = 220, g = 30, b = 30 },
	-- Смещение тела от якоря клавишами WASD: половина роста персонажа, тело остаётся в досягаемости руки.
	MOVE_MAX_OFFSET = 3.75,
	MOVE_SPEED_FACTOR = 0.5,
	-- Между телом и стеной при смещении остаётся этот зазор.
	moveClearance = 1,
	bodyCollisionSize = { x = 2.2, y = 5.6, z = 2.2 },
	collisionSkin = 0.06,
	wallSlideFactor = 0.5,
	-- Дэш по направлению взгляда, студов в секунду.
	DASH_IMPULSE = 65,
	DASH_DURATION = 0.2,
	DASH_EXIT_SPEED = 22,
	DASH_COOLDOWN = 10,
	-- Asset ID загруженных PNG из assets/sprites/hands. Пустая строка: спрайт ещё не загружен.
	images = {
		Hand9_Left = "rbxassetid://86119747347872",
		Hand9_Right = "rbxassetid://120654345208738",
		Hand10_Left = "rbxassetid://122158589229037",
		Hand10_Right = "rbxassetid://138911861784286",
		Hand11_Left = "rbxassetid://105808043671114",
		Hand11_Right = "rbxassetid://124645973228792",
	},
	-- Размеры PNG в пикселях: по ним считается целочисленный масштаб на экране.
	pixelSizes = {
		Hand9 = { x = 206, y = 242 },
		Hand10 = { x = 259, y = 273 },
		Hand11 = { x = 187, y = 205 },
	},
	-- Свободные руки внизу экрана: доля высоты экрана, на которую тянется спрайт 9 до округления масштаба вниз.
	screenHeightFraction = 0.32,
	-- Центры рук по ширине экрана, левая и правая.
	screenCenterX = { left = 0.27, right = 0.73 },
	-- Какая доля высоты руки уходит за нижний край экрана.
	screenSinkFraction = 0.35,
	-- Закреплённая рука в мире: высота спрайта в студах, ширина по пропорциям PNG.
	worldHeight = 1.4,
	-- Отступ спрайта от поверхности вдоль нормали, в студах.
	worldSurfaceOffset = 0.15,
	-- Рука на хвате в одной точке: на какую долю ширины спрайты разведены в стороны.
	mergeSpreadFraction = 0.2,
	anchorPartSize = 0.2,
}

-- Записи рук: смена значений или ModelName меняет вид и характеристики без правок логики.
Config.HandDefs = {
	Default = {
		ModelName = "Default",
		MaxStamina = 96,
		DrainPerSecond = 4,
		RegenPerSecond = 6,
		RegenDelay = 0.5,
		GripReach = 15,
	},
}

Config.Debug = {
	BuildTestArena = true,
	ShowFreeHand = false,
	TestHeldItem = false,
	testItemSize = 0.8,
}

-- Модель руки: собирается кодом только в Studio из сетки tools/export_hand_white.py.
Config.HandStub = {
	palmSize = { x = 0.8, y = 0.8, z = 0.3 },
	heldItemOffsetZ = 0.6,
	color = { r = 240, g = 240, b = 240 },
	-- Сколько студов в игре приходится на единицу FBX: длина руки около 1,3 студа.
	displayScale = 0.3,
	-- Точка касания поверхности, в единицах FBX: сторона ладони, у основания пальцев.
	gripPoint = { x = 0, y = 3, z = -0.789 },
	mesh = {
		id = "rbxassetid://127482882997466",
		-- Импорт: Size детали совпал с размером FBX, один студ на единицу.
		importedScale = 1,
		-- Импорт разворачивает сетку вокруг Y: так ладонь снова смотрит на поверхность.
		importedRotationY = 180,
		-- Roblox центрирует сетку по габаритам: это центр габаритов в единицах FBX.
		center = { x = -0.529, y = 2.193, z = 0.095 },
	},
}

Config.Camera = {
	walkBobFrequency = 0.9,
	runBobFrequency = 1.7,
	handWalkSway = 6,
	handRunSway = 10,
	handWalkVertical = 4,
	handRunVertical = 7,
	handRandomFraction = 0.3,
	handMotionSmoothing = 12,
	runCameraBob = 0.025,
	runCameraRoll = 0.35,
	dashFovBoost = 12,
	dashEffectDuration = 0.35,
	eyeHeight = 2.5,
	cameraCollisionRadius = 0.35,
	sensitivity = 0.003,
	pitchLimit = 1.4,
	crosshairSize = 4,
	crosshairColor = { r = 255, g = 255, b = 255 },
	crosshairCooldownColor = { r = 230, g = 70, b = 50 },
	renderPriorityOffset = 1,
	debugPanelWidth = 280,
	debugPanelHeight = 70,
	debugPanelMargin = 10,
	losRetries = 8,
}

Config.Surfaces = {
	gripMaxLength = 64,
	slipLoadOne = 1,
	slipLoadTwo = 0.5,
	fragileBreakMin = 1,
	fragileBreakMax = 2,
	fragileWarnTime = 0.5,
	fragileRespawn = 15,
	staminaShakeBelow = 20,
	types = {
		Dry = { slipRate = 0, slipBreak = math.huge, drainMult = 1, regenMult = 1, blocksCurrent = false },
		Rust = { slipRate = 0.6, slipBreak = 6, drainMult = 1, regenMult = 1, blocksCurrent = false },
		Wet = { slipRate = 1.5, slipBreak = 6, drainMult = 1, regenMult = 1, blocksCurrent = false },
		Ice = { slipRate = 4, slipBreak = 4, drainMult = 1, regenMult = 1, blocksCurrent = false },
		Insulation = { slipRate = 0, slipBreak = math.huge, drainMult = 0.5, regenMult = 1.5, blocksCurrent = true },
		Fragile = { slipRate = 0, slipBreak = math.huge, drainMult = 1, regenMult = 1, blocksCurrent = false },
	},
}

Config.Gloves = {
	Base = {
		staminaMult = 1,
		slipMult = { Rust = 1, Wet = 1, Ice = 1 },
		currentResist = 0,
		gripNoise = 1,
	},
	Rubber = {
		staminaMult = 1,
		slipMult = { Rust = 0.7, Wet = 0.5, Ice = 1.5 },
		currentResist = 0.5,
		gripNoise = 1,
	},
	Claw = {
		staminaMult = 1.2,
		slipMult = { Rust = 0.2, Wet = 0.7, Ice = 0.15 },
		currentResist = 0,
		gripNoise = 1.5,
	},
	Soft = {
		staminaMult = 0.9,
		slipMult = { Rust = 1, Wet = 1, Ice = 1 },
		currentResist = 0,
		gripNoise = 0.5,
	},
}

-- Тестовый стенд: только для Studio, см. docs/stage-1.md.
Config.DevStand = {
	folderName = "DevTestStand",
	wireOffsetX = 3,
	wireThickness = 0.5,
	barSpacing = 4,
	wirePieceMax = 40,
	platformSize = { x = 14, y = 1, z = 10 },
	platformOffsetZ = -7,
	groundSize = { x = 300, y = 1, z = 300 },
	groundY = -0.5,
	spawnZ = -7,
	spawnSize = { x = 6, y = 1, z = 6 },
	platformHeights = { 0, 40, 90, 150, 230, 260, 360 },
	sections = {
		{ from = 0, to = 40, surface = "Dry" },
		{ from = 40, to = 90, surface = "Dry" },
		{ from = 90, to = 150, surface = "Dry" },
		{ from = 150, to = 230, surface = "Dry" },
		{ from = 230, to = 260, surface = "Dry" },
		{ from = 260, to = 280, surface = "Rust" },
		{ from = 280, to = 300, surface = "Wet" },
		{ from = 300, to = 320, surface = "Ice" },
		{ from = 320, to = 340, surface = "Insulation" },
		{ from = 340, to = 360, surface = "Fragile" },
	},
	groundWireHeight = 10,
	groundWireLength = 30,
	swingWireX = 30,
	dashWireX = -30,
	dashWireGap = 12,
	iceWireZ = 30,
	wall = { width = 30, height = 60, thickness = 2, z = -20 },
	wallLook = { material = "Concrete", r = 110, g = 110, b = 115 },
	looks = {
		Dry = { material = "Metal", r = 70, g = 70, b = 75 },
		Rust = { material = "CorrodedMetal", r = 170, g = 90, b = 40 },
		Wet = { material = "Metal", r = 70, g = 110, b = 170 },
		Ice = { material = "Ice", r = 170, g = 220, b = 245 },
		Insulation = { material = "Rubber", r = 225, g = 190, b = 30 },
		Fragile = { material = "Glass", r = 200, g = 200, b = 200 },
	},
	platformLook = { material = "DiamondPlate", r = 40, g = 40, b = 45 },
	groundLook = { material = "Slate", r = 30, g = 25, b = 25 },
}

return Config

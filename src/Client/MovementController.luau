--!strict
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Config = require(game.ReplicatedStorage.Shared.Config)
local Bindings = require(script.Parent.InputBindings)
local Movement = {}
local started = false
local humanoid: Humanoid? = nil
local held: { [Enum.KeyCode]: boolean } = {}
local pace = Config.Movement.walkSpeed
local function update(dt: number?)
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local modal = Players.LocalPlayer:GetAttribute("BagOpen") or Players.LocalPlayer:GetAttribute("RunModal")
	local sprint = next(held) and humanoid.MoveDirection.Magnitude > 0.01
	local goal = if sprint then Config.Movement.sprintSpeed else Config.Movement.walkSpeed
	pace += (goal - pace) * (1 - math.exp(-(if sprint then 9 else 13) * (dt or 0)))
	if math.abs(pace - goal) < 0.03 then
		pace = goal
	end
	humanoid.WalkSpeed = if modal and not (humanoid.RootPart and humanoid.RootPart.Anchored) then 0 else pace
end
local function clear(): ()
	table.clear(held)
	update()
end
local function characterAdded(character: Model): ()
	clear()
	local h = character:WaitForChild("Humanoid") :: Humanoid
	if character ~= Players.LocalPlayer.Character then
		return
	end
	humanoid = h
	update()
	h.Died:Connect(clear)
end
function Movement.start(): ()
	if started then
		return
	end
	started = true
	local run = game:GetService("RunService")
	run.PreSimulation:Connect(update)
	local motion = Vector3.zero
	run:BindToRenderStep("HavenStride", Enum.RenderPriority.Input.Value + 1, function(dt)
		local h = humanoid
		if not h or h.Health <= 0 or h.WalkSpeed == 0 or not h.RootPart or h.RootPart.Anchored then
			motion = Vector3.zero
			return
		end
		local goal = h.MoveDirection
		local rate = if goal.Magnitude < 0.01 then 28 elseif goal:Dot(motion) < 0 then 26 else 19
		motion = motion:Lerp(goal, 1 - math.exp(-rate * dt))
		if motion.Magnitude < 0.004 then
			motion = Vector3.zero
		end
		h:Move(motion, false)
	end)
	Bindings.bind("Sprint", function(_, state, input)
		if state == Enum.UserInputState.Cancel then
			clear()
		elseif state == Enum.UserInputState.Begin and UIS:GetFocusedTextBox() == nil then
			held[input.KeyCode] = true
			update()
		elseif state == Enum.UserInputState.End then
			held[input.KeyCode] = nil
			update()
		end
		return Enum.ContextActionResult.Sink
	end)
	UIS.WindowFocusReleased:Connect(clear)
	UIS.TextBoxFocused:Connect(clear)
	Players.LocalPlayer.CharacterAdded:Connect(characterAdded)
	if Players.LocalPlayer.Character then
		characterAdded(Players.LocalPlayer.Character)
	end
end
return Movement

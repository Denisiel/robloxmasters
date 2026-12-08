--!strict
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Config = require(game.ReplicatedStorage.Shared.Config)
local Bindings = require(script.Parent.InputBindings)
local Movement = {}
local started = false
local humanoid: Humanoid? = nil
local held: {[Enum.KeyCode]: boolean} = {}
local function update(): ()
 if humanoid and humanoid.Health > 0 then
  humanoid.WalkSpeed = if next(held) then Config.Movement.sprintSpeed else Config.Movement.walkSpeed
 end
end
local function clear(): () table.clear(held); update() end
local function characterAdded(character: Model): ()
 clear()
 local h = character:WaitForChild("Humanoid") :: Humanoid
 if character ~= Players.LocalPlayer.Character then return end
 humanoid = h; update()
 h.Died:Connect(clear)
end
function Movement.start(): ()
 if started then return end
 started = true
 Bindings.bind("Sprint", function(_, state, input)
  if state == Enum.UserInputState.Cancel then clear()
  elseif state == Enum.UserInputState.Begin and UIS:GetFocusedTextBox() == nil then held[input.KeyCode] = true; update()
  elseif state == Enum.UserInputState.End then held[input.KeyCode] = nil; update() end
  return Enum.ContextActionResult.Sink
 end)
 UIS.WindowFocusReleased:Connect(clear)
 UIS.TextBoxFocused:Connect(clear)
 Players.LocalPlayer.CharacterAdded:Connect(characterAdded)
 if Players.LocalPlayer.Character then characterAdded(Players.LocalPlayer.Character) end
end
return Movement

--!strict

local StarterPlayer = game:GetService("StarterPlayer")

-- Script с RunContext.Client запускается и в StarterPlayerScripts, и в копии в PlayerScripts.
-- Работает только копия, иначе контроллер создаётся дважды.
if script:IsDescendantOf(StarterPlayer) then
	return
end

local clientFolder = script.Parent :: Instance
local CameraController: any = (require :: any)(clientFolder:WaitForChild("CameraController"))
local ClimbController: any = (require :: any)(clientFolder:WaitForChild("Climb"):WaitForChild("ClimbController"))

local MovementController = require(clientFolder:WaitForChild("MovementController"))
MovementController.start()
CameraController.start()
ClimbController.start()

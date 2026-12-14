--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local shared_ = ReplicatedStorage:WaitForChild("Shared")
local Config: any = (require :: any)(shared_:WaitForChild("Config"))
local Remotes: any = (require :: any)(shared_:WaitForChild("Remotes"))

Remotes.setup()

if RunService:IsStudio() then
	local dev = (script.Parent :: Instance):WaitForChild("Dev")
	local HandStub: any = (require :: any)(dev:WaitForChild("HandStub"))
	HandStub.build()
	if Config.Debug.BuildTestArena then
		local TestStand: any = (require :: any)(dev:WaitForChild("TestStand"))
		TestStand.build()
		local inventory = require(script.Parent:WaitForChild("InventoryService"))
		inventory.start(Remotes.get("InventoryAction"))
		local prototype = require(script.Parent:WaitForChild("Prototype"))
		prototype.start(Remotes.get("PrototypeAction"))
	end
end

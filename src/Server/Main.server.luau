--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local shared_ = ReplicatedStorage:WaitForChild("Shared")
local Config: any = (require :: any)(shared_:WaitForChild("Config"))
local Remotes: any = (require :: any)(shared_:WaitForChild("Remotes"))

Remotes.setup()

require(script.Parent.Haven).build()
if RunService:IsStudio() then
	require(script.Parent.Dev.HandStub).build()
end
require(script.Parent.InventoryService).start(Remotes.get("InventoryAction"))
require(script.Parent.Prototype).start(Remotes.get("PrototypeAction"))

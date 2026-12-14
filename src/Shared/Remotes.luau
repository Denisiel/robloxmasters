--!strict
-- Имена и создание Remote. Клиент отправляет только намерения, см. docs/climbing.md, раздел 8.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "ClimbRemotes"

-- PrototypeAction: клиент передаёт действие и направление либо точку хвата.
-- Результат и таймеры возвращаются атрибутами персонажа только на тестовом стенде.
local RELIABLE = { "ClimbGrab", "ClimbRelease", "ClimbDash", "ClimbMode", "ClimbState", "PrototypeAction", "InventoryAction" }
local UNRELIABLE = { "ClimbStaminaSync" }

local Remotes = {}

function Remotes.setup(): ()
	assert(RunService:IsServer(), "Remotes.setup вызывается только на сервере")
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in RELIABLE do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	for _, name in UNRELIABLE do
		local remote = Instance.new("UnreliableRemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

function Remotes.get(name: string): Instance
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	return folder:WaitForChild(name)
end

return Remotes

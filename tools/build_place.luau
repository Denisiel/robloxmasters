--!strict
-- Сборка файла места из src: lune run tools/build_place.luau [--force]
-- Перезаписывает только при --force: файл может содержать работу из Studio.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local PLACE_DIR = "place"
local PLACE_PATH = `{PLACE_DIR}/bezdushnye.rbxl`
local BASEPLATE_SIZE = 512
local BASEPLATE_THICKNESS = 16

local Instance_ = roblox.Instance
local Enum_ = (roblox :: any).Enum
local Vector3_ = (roblox :: any).Vector3

local force = table.find(process.args, "--force") ~= nil
if fs.isFile(PLACE_PATH) and not force then
	print(`{PLACE_PATH} уже есть. Для перезаписи: --force`)
	process.exit(1)
end

local function addScript(fileName: string, source: string, parent: any): any
	local stem = string.gsub(fileName, "%.luau$", "")
	local script: any
	if string.sub(stem, -7) == ".server" then
		script = Instance_.new("Script")
		script.Name = string.sub(stem, 1, -8)
		script.RunContext = Enum_.RunContext.Server
	elseif string.sub(stem, -7) == ".client" then
		-- LocalScript: Script с RunContext.Client в StarterPlayerScripts запускается дважды,
		-- в самой папке и в копии внутри PlayerScripts.
		script = Instance_.new("LocalScript")
		script.Name = string.sub(stem, 1, -8)
	else
		script = Instance_.new("ModuleScript")
		script.Name = stem
	end
	script.Source = source
	script.Parent = parent
	return script
end

local function addFolder(path: string, name: string, parent: any): any
	local folder = Instance_.new("Folder")
	folder.Name = name
	for _, entry in fs.readDir(path) do
		local entryPath = `{path}/{entry}`
		if fs.isDir(entryPath) then
			addFolder(entryPath, entry, folder)
		elseif string.sub(entry, -5) == ".luau" then
			addScript(entry, fs.readFile(entryPath), folder)
		end
	end
	folder.Parent = parent
	return folder
end

local game: any = Instance_.new("DataModel")
local workspace_ = game:GetService("Workspace")

local baseplate: any = Instance_.new("Part")
baseplate.Name = "Baseplate"
baseplate.Anchored = true
baseplate.Size = Vector3_.new(BASEPLATE_SIZE, BASEPLATE_THICKNESS, BASEPLATE_SIZE)
baseplate.CFrame = (roblox :: any).CFrame.new(0, -BASEPLATE_THICKNESS / 2, 0)
baseplate.Parent = workspace_

addFolder("src/Shared", "Shared", game:GetService("ReplicatedStorage"))
addFolder("src/Server", "Server", game:GetService("ServerScriptService"))
local starterPlayer = game:GetService("StarterPlayer")
local playerScripts = starterPlayer:FindFirstChild("StarterPlayerScripts")
if playerScripts == nil then
	playerScripts = Instance_.new("StarterPlayerScripts")
	playerScripts.Parent = starterPlayer
end
addFolder("src/Client", "Client", playerScripts)

if not fs.isDir(PLACE_DIR) then
	fs.writeDir(PLACE_DIR)
end
fs.writeFile(PLACE_PATH, roblox.serializePlace(game))

local check: any = roblox.deserializePlace(fs.readFile(PLACE_PATH))
local count = 0
for _, descendant in check:GetDescendants() do
	if descendant:IsA("LuaSourceContainer") then
		count += 1
	end
end
print(`Собрано {PLACE_PATH}: скриптов {count}`)

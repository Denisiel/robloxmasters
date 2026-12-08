--!strict
-- UI settings can call set(action, keyNames); no gameplay edits needed.
local CAS = game:GetService("ContextActionService")
local Config = require(game.ReplicatedStorage.Shared.Config)
local InputBindings = {}
local keys: any = {}
local callbacks: any = {}
for action, defaults in Config.Controls do keys[action] = table.clone(defaults) end
local function resolve(names: {string}): {EnumItem}
 local values = {}
 for _, name in names do
  local ok, value = pcall(function() return Enum.KeyCode[name] end)
  if not ok then ok, value = pcall(function() return Enum.UserInputType[name] end) end
  assert(ok and value ~= Enum.KeyCode.Unknown, "Invalid binding: " .. name)
  table.insert(values, value)
 end
 return values
end
function InputBindings.bind(action: string, callback: any): ()
 assert(keys[action], "Unknown action: " .. action)
 callbacks[action] = callback
 CAS:BindActionAtPriority("Controls_"..action, callback, false, Enum.ContextActionPriority.High.Value, table.unpack(resolve(keys[action])))
end
function InputBindings.get(action: string): {string}
 assert(keys[action], "Unknown action")
 return table.clone(keys[action])
end
function InputBindings.set(action: string, names: {string}): ()
 assert(keys[action], "Unknown action")
 resolve(names) -- validate before altering current bindings
 if callbacks[action] then callbacks[action](action, Enum.UserInputState.Cancel, nil) end
 CAS:UnbindAction("Controls_"..action)
 keys[action] = table.clone(names)
 if callbacks[action] then InputBindings.bind(action, callbacks[action]) end
end
return InputBindings

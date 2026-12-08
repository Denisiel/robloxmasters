--!strict
-- Swept body volume; discard only velocity directed into contact planes.
local Collision = {}
function Collision.move(origin: Vector3, delta: Vector3, size: Vector3, params: RaycastParams, skin: number, slideScale: number): Vector3
 local position = origin
 local remaining = delta
 for _ = 1, 5 do
  local distance = remaining.Magnitude
  if distance < 0.0001 then break end
  local hit = workspace:Blockcast(CFrame.new(position), size, remaining, params)
  if not hit then position += remaining; break end
  local travel = math.max(0, hit.Distance - skin)
  position += remaining.Unit * travel
  remaining *= math.max(0, 1 - travel / distance)
  local into = remaining:Dot(hit.Normal)
  if into < 0 then remaining -= hit.Normal * into end
  remaining *= slideScale
 end
 return position
end
return Collision

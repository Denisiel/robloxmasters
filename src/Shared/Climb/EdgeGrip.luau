--!strict
-- Верхний край прямоугольной детали в локальных координатах.
local EdgeGrip = {}
function EdgeGrip.find(point: vector, size: vector, upDot: number, normalY: number, tolerance: number, minUpDot: number): (vector?, vector?)
 if upDot < minUpDot or normalY < -0.5 then return nil, nil end
 local hx, hy, hz = size.x / 2, size.y / 2, size.z / 2
 local x, z = math.clamp(point.x, -hx, hx), math.clamp(point.z, -hz, hz)
 local edge: vector
 local normal: vector
 if hx - math.abs(x) <= hz - math.abs(z) then
  local sign = if x >= 0 then 1 else -1
  edge = vector.create(sign * hx, hy, z)
  normal = vector.create(sign, 0, 0)
 else
  local sign = if z >= 0 then 1 else -1
  edge = vector.create(x, hy, sign * hz)
  normal = vector.create(0, 0, sign)
 end
 if vector.magnitude(edge - point) > tolerance then return nil, nil end
 return edge, normal
end
-- Обхват требует двух узких измерений: длинная балка подходит, широкая тонкая стена нет.
function EdgeGrip.isNarrow(size: vector, width: number): boolean
 local dimensions = {size.x, size.y, size.z}
 table.sort(dimensions)
 return dimensions[2] <= width
end
return EdgeGrip

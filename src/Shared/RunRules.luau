--!strict
-- Параметры изолированной тестовой сессии. Время Inbox — абсолютные секунды.
local R = {
	height = 60,
	step = 6,
	depth = 9,
	portalSeconds = 3,
	capacity = 40,
	lifetime = 86400,
	names = { "Янтарные шахты", "Ледяной разлом" },
	meters = 0.28,
}
function R.origin(i: number): number
	return 512 + (i - 1) * 512
end
function R.eligible(y: number): boolean
	return y > R.height * 0.7 and y <= R.height
end
function R.refresh(s: any, now: number)
	local used = 0
	for _, it in s.items do
		if it.p == "store" then
			used += 1
		end
	end
	for i = #s.items, 1, -1 do
		local it = s.items[i]
		if it.p == "inbox" and it.expires <= now then
			table.remove(s.items, i)
		end
	end
	for _, it in s.items do
		if it.p == "inbox" and used < (s.capacity or R.capacity) then
			it.p = "store"
			it.expires = nil
			used += 1
		end
	end
end

function R.finish(s: any, success: boolean, now: number): any
	if not s.run then
		return nil
	end
	s.run = false
	R.refresh(s, now)
	local loot = {}
	local used = 0
	for _, it in s.items do
		if it.p == "store" then
			used += 1
		end
	end
	for _, it in s.items do
		if it.p == "store" or it.p == "inbox" then
			continue
		end
		if it.n > it.safe then
			table.insert(loot, { k = it.k, n = it.n - it.safe, origin = it.origin, variant = it.variant })
		end
		if not success then
			it.n = it.safe
		end
		it.safe = 0
		it.home = nil
		it.on = nil
		it.x = 0
		it.y = 0
		if it.n > 0 then
			used += 1
			if used > (s.capacity or R.capacity) then
				it.p = "inbox"
				it.expires = now + R.lifetime
			else
				it.p = "store"
			end
		end
	end
	for i = #s.items, 1, -1 do
		if s.items[i].n <= 0 then
			table.remove(s.items, i)
		end
	end
	return loot
end

function R.award(s: any, drop: any, grips: any, catalog: any): number
	local left = drop.n
	local limit = catalog[drop.k].max
	for _, it in s.items do
		if it.p ~= "store" and it.p ~= "inbox" and it.k == drop.k and it.n < limit then
			local n = math.min(left, limit - it.n)
			it.n += n
			left -= n
			if left == 0 then
				return drop.n
			end
		end
	end
	for _, side in { "L", "R" } do
		local free = not grips[side]
		for _, it in s.items do
			if it.p == side then
				free = false
			end
		end
		if free then
			s.serial += 1
			local n = math.min(limit, left)
			table.insert(
				s.items,
				{ k = drop.k, id = s.serial, n = n, safe = 0, x = 0, y = 0, p = side, origin = drop.origin, variant = drop.variant }
			)
			left -= n
			if left == 0 then
				break
			end
		end
	end
	return drop.n - left
end
return R

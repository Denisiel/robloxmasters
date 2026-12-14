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
				{
					k = drop.k,
					id = s.serial,
					n = n,
					safe = 0,
					x = 0,
					y = 0,
					p = side,
					origin = drop.origin,
					variant = drop.variant,
				}
			)
			left -= n
			if left == 0 then
				break
			end
		end
	end
	return drop.n - left
end
R.price =
	{ lamp = 22, rope = 5, ore = 4, gear = 8, food = 6, key = 10, relic = 45, sun = 135, moon = 70 } :: { [string]: number }
function R.cost(it: any): number
	return math.round(100 * 1.25 ^ ((it.origin or 1) - 1))
end
function R.identify(s: any, it: any): boolean
	if not it or it.p ~= "store" or it.k ~= "relic" or s.run or s.coins < R.cost(it) then
		return false
	end
	s.coins -= R.cost(it)
	it.k = if math.random() < 0.5 then "sun" else "moon"
	return true
end
function R.sale(s: any, ids: any): number
	if s.run or type(ids) ~= "table" or #ids > 40 then
		return 0
	end
	local total = 0
	local selected = {}
	for _, id in ipairs(ids) do
		if type(id) ~= "number" or id ~= id or selected[id] then
			return 0
		end
		local found = false
		for _, it in s.items do
			if it.id == id and it.p == "store" then
				selected[id] = true
				total += R.price[it.k] * it.n
				found = true
				break
			end
		end
		if not found then
			return 0
		end
	end
	for i = #s.items, 1, -1 do
		if selected[s.items[i].id] then
			table.remove(s.items, i)
		end
	end
	s.coins += total
	return total
end
-- Проверяем обе стороны до смены владельцев.
function R.trade(a: any, b: any, one: any, two: any): boolean
	if a == b or a.run or b.run then
		return false
	end
	local function plan(s: any, offer: any)
		if offer.coins < 0 or offer.coins % 1 ~= 0 or offer.coins > s.coins then
			return nil
		end
		local take = {}
		local used = 0
		for _, it in s.items do
			if it.p == "store" then
				used += 1
			end
		end
		for id, n in offer.items do
			local match = nil
			for _, it in s.items do
				if it.id == id and it.p == "store" then
					match = it
					break
				end
			end
			if not match or match.bound or n % 1 ~= 0 or n < 1 or n > match.n then
				return nil
			end
			if n == match.n then
				used -= 1
			end
			table.insert(take, { source = match, n = n })
		end
		return { take = take, used = used }
	end
	local x = plan(a, one)
	local y = plan(b, two)
	if not x or not y or x.used + #y.take > a.capacity or y.used + #x.take > b.capacity then
		return false
	end
	local function give(from: any, to: any, list: any)
		for _, line in list do
			local it = line.source
			local copy = table.clone(it)
			it.n -= line.n
			if it.n == 0 then
				table.remove(from.items, table.find(from.items, it) :: number)
			end
			to.serial += 1
			copy.id = to.serial
			copy.n = line.n
			table.insert(to.items, copy)
		end
	end
	give(a, b, x.take)
	give(b, a, y.take)
	a.coins += two.coins - one.coins
	b.coins += one.coins - two.coins
	return true
end
return R

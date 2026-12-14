--!strict
-- IN-02: координаты от центра круга. У каждого предмета одно место.
local M = {}
M.radius = 188
M.limit = 6
M.distance = 10
M.catalog = {
	lamp = {
		name = "Фонарь",
		w = 70,
		h = 96,
		max = 1,
		desc = "Включить или погасить свет",
	},
	rope = { name = "Верёвка", w = 94, h = 72, max = 8, desc = "Материал" },
	ore = { name = "Янтарь", w = 74, h = 64, max = 20, desc = "Материал" },
	food = {
		name = "Паёк",
		w = 76,
		h = 64,
		max = 12,
		desc = "Восполнить 20 ед. сил свободной руки",
	},
	compass = {
		name = "Компас",
		w = 76,
		h = 76,
		max = 1,
		desc = "Показать направление на север",
	},
	key = { name = "Ключ", w = 90, h = 52, max = 1, desc = "Старинный ключ" },
	sun = { name = "Сердце солнца", w = 68, h = 80, max = 1, desc = "Восстановить 30 сил руки" },
	moon = { name = "Осколок луны", w = 68, h = 80, max = 1, desc = "Восстановить 15 сил руки" },
	relic = { name = "Реликвия", w = 68, h = 80, max = 1, desc = "Не опознано", unknown = true },
	gear = { name = "Шестерня", w = 72, h = 72, max = 5, desc = "Материал" },
} :: { [string]: any }
function M.new(): any
	local s: any = {
		coins = 100,
		xp = 0,
		capacity = 40,
		items = {},
		bind = { "L", "R", "L", "R" },
		run = false,
		rev = 0,
		serial = 0,
	}
	local function add(k: string, n: number, p: string, x: number?, y: number?)
		s.serial += 1
		table.insert(s.items, { id = s.serial, k = k, n = n, safe = 0, p = p, x = x or 0, y = y or 0 })
	end
	add("lamp", 1, "bag", -72, -38)
	add("rope", 2, "bag", 42, -58)
	add("ore", 6, "bag", 5, 47)
	add("compass", 1, "1")
	add("food", 3, "store")
	add("gear", 2, "store")
	add("key", 1, "store")
	add("relic", 1, "store")
	s.items[#s.items].origin = 1
	return s
end

function M.at(s: any, p: string, x: number?, y: number?): any
	for _, it in s.items do
		if it.p ~= p then
			continue
		end
		if p ~= "bag" then
			return it
		end
		local d = M.catalog[it.k]
		if x and y and math.abs(x - it.x) <= d.w / 2 and math.abs(y - it.y) <= d.h / 2 then
			return it
		end
	end
	return nil
end

function M.byId(s: any, id: number): any
	for _, it in s.items do
		if it.id == id then
			return it
		end
	end
	return nil
end

function M.remove(s: any, it: any)
	local i = table.find(s.items, it)
	if i then
		table.remove(s.items, i)
	end
end

function M.count(s: any): number
	local n = 0
	for _, it in s.items do
		if it.p ~= "store" and it.p ~= "inbox" then
			n += 1
		end
	end
	return n
end

function M.fits(s: any, it: any, x: number, y: number): boolean
	local d = M.catalog[it.k]
	if not ((math.abs(x) + d.w / 2) ^ 2 + (math.abs(y) + d.h / 2) ^ 2 <= M.radius ^ 2) then
		return false
	end
	for _, o in s.items do
		if o == it or o.p ~= "bag" then
			continue
		end
		local b = M.catalog[o.k]
		if math.abs(x - o.x) < (d.w + b.w) / 2 and math.abs(y - o.y) < (d.h + b.h) / 2 then
			return false
		end
	end
	return true
end

local function slot(p: string): boolean
	return p == "1" or p == "2" or p == "3" or p == "4"
end

function M.move(s: any, it: any, p: string, x: number, y: number, near: boolean, grip: any): string?
	if not it or type(p) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then
		return "Нет предмета"
	end
	if not (math.abs(x) <= 1000 and math.abs(y) <= 1000) then
		return "За границей"
	end
	local from = it.p
	if from == "inbox" then
		return "Освободи место в хранилище"
	end
	if from == "store" or p == "store" then
		if s.run or not near then
			return "Подойди к сундуку"
		end
	end
	if from == "store" and p == "store" then
		return "Уже в хранилище"
	end
	if (from == "L" or from == "R") and grip[from] then
		return "Рука занята"
	end
	if p == "L" or p == "R" then
		if grip[p] or M.at(s, p) or from == "L" or from == "R" then
			return "Рука занята"
		end
	elseif p ~= "store" and p ~= "bag" and not slot(p) then
		return "Нет места"
	end
	if p == "store" then
		local used = 0
		for _, other in s.items do
			if other.p == "store" then
				used += 1
			end
		end
		if used >= (s.capacity or 40) then
			return "Хранилище заполнено"
		end
	end
	local dest = if p == "store" then nil else M.at(s, p, x, y)
	if dest and dest ~= it then
		if dest.k ~= it.k or dest.n >= M.catalog[it.k].max then
			return "Место занято"
		end
		local n = math.min(it.n, M.catalog[it.k].max - dest.n)
		local protected = math.max(0, n - (it.n - it.safe))
		dest.n += n
		dest.safe += protected
		it.n -= n
		it.safe -= protected
		if it.n == 0 then
			M.remove(s, it)
		end
		return nil
	end
	if from == "store" and M.count(s) >= M.limit then
		return "Рюкзак заполнен"
	end
	if p == "bag" and not M.fits(s, it, x, y) then
		return "Не помещается"
	end
	if p == "L" or p == "R" then
		it.home = if slot(from) then from else nil
	else
		it.home = nil
	end
	it.p = p
	it.x = x
	it.y = y
	if p ~= "L" and p ~= "R" then
		it.on = nil
	end
	return nil
end

function M.quick(s: any, i: number, grip: any): string?
	local hand = s.bind[i]
	if not hand or grip[hand] then
		return "Рука занята"
	end
	local held = M.at(s, hand)
	local key = tostring(i)
	local incoming = M.at(s, key)
	if held then
		if incoming then
			-- Обмен целых экземпляров без промежуточного размещения и слияния стопок.
			held.p, incoming.p = key, hand
			held.home, incoming.home = nil, key
			held.on = nil
			return nil
		end
		if held.home ~= key then
			return "Место занято"
		end
		return M.move(s, held, key, 0, 0, false, grip)
	end
	return M.move(s, incoming, hand, 0, 0, false, grip)
end

function M.depart(s: any): boolean
	if s.run or M.count(s) > M.limit then
		return false
	end
	s.run = true
	for _, it in s.items do
		if it.p ~= "store" and it.p ~= "inbox" then
			it.safe = it.n
		end
	end
	return true
end

function M.consume(s: any, it: any)
	it.n -= 1
	it.safe = math.min(it.safe, it.n)
	if it.n == 0 then
		M.remove(s, it)
	end
end

function M.returnHome(s: any)
	for i = #s.items, 1, -1 do
		local it = s.items[i]
		if it.p == "store" or it.p == "inbox" then
			continue
		end
		if s.run then
			it.n = it.safe
		end
		if it.n <= 0 then
			table.remove(s.items, i)
		else
			it.p = "store"
			it.safe = 0
			it.home = nil
			it.on = nil
		end
	end
	s.run = false
end
return M

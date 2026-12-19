--!strict
local Bag = {}
function Bag.arrange(M: any, s: any)
	local pending = {}
	for _, it in s.items do
		if it.p == "bag" then
			table.insert(pending, it)
		end
	end
	table.sort(pending, function(a, b)
		local x, y = M.catalog[a.k], M.catalog[b.k]
		if x.w * x.h == y.w * y.h then
			return a.id < b.id
		end
		return x.w * x.h > y.w * y.h
	end)
	local plan: any = { items = {} }
	for _, it in pending do
		local copy = table.clone(it)
		local best = math.huge
		for y = -144, 144, 6 do
			for x = -144, 144, 6 do
				local d = x * x + y * y
				if d < best and M.fits(plan, copy, x, y) then
					best = d
					copy.x = x
					copy.y = y
				end
			end
		end
		if best == math.huge then
			return "Could not pack all items"
		end
		table.insert(plan.items, copy)
	end
	for i, it in pending do
		it.x = plan.items[i].x
		it.y = plan.items[i].y
	end
	return nil
end
function Bag.stow(M: any, s: any, it: any, grip: any)
	if it.p ~= "L" and it.p ~= "R" then
		return "Choose an equipped item"
	end
	if it.home and not M.at(s, it.home) then
		return M.move(s, it, it.home, 0, 0, false, grip)
	end
	for y = -140, 140, 5 do
		for x = -140, 140, 5 do
			if M.fits(s, it, x, y) then
				return M.move(s, it, "bag", x, y, false, grip)
			end
		end
	end
	return "Make room in your bag"
end
function Bag.transfer(M: any, s: any, it: any, near: boolean, grip: any)
	if not near or it.p == "inbox" then
		return "Open storage"
	end
	if it.p ~= "store" then
		return M.move(s, it, "store", 0, 0, true, grip)
	end
	for _, o in s.items do
		if o.p == "bag" and o.k == it.k and o.n < M.catalog[it.k].max then
			return M.move(s, it, "bag", o.x, o.y, true, grip)
		end
	end
	for y = -140, 140, 5 do
		for x = -140, 140, 5 do
			if M.fits(s, it, x, y) then
				return M.move(s, it, "bag", x, y, true, grip)
			end
		end
	end
	return "Make room in your bag"
end
function Bag.move(M: any, s: any, it: any, dest: any, x: any, y: any, near: boolean, grip: any)
	if type(dest) == "string" and string.match(dest, "^[1-4]$") then
		local other = M.at(s, dest)
		if other and other ~= it and other.k ~= it.k then
			if it.p == "inbox" or (it.p == "store" and not near) or grip[it.p] then
				return "Unavailable"
			end
			if it.p == "bag" then
				local prev = it.p
				it.p = "pending"
				local fits = M.fits(s, other, it.x, it.y)
				it.p = prev
				if not fits then
					return "Does not fit"
				end
			end
			other.p, it.p = it.p, dest
			other.x, other.y = it.x, it.y
			it.x = 0
			it.y = 0
			it.home = nil
			it.on = nil
			other.home = if other.p == "R" or other.p == "L" then dest else nil
			return nil
		end
	end
	return M.move(s, it, dest, x, y, near, grip)
end
return Bag

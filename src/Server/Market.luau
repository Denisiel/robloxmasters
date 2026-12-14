--!strict
local R = require(game.ReplicatedStorage.Shared.RunRules)
local M = require(game.ReplicatedStorage.Shared.Inventory)
local E = require(script.Parent.Expedition)
local B: any = {}
local all: any
local live: any
local notify: any
local sites = { sell = Vector3.new(-10, 0, -6), identify = Vector3.new(-10, 0, 6) }
local function update(p: Player, msg: string?)
	local a = all[p]
	a.s.rev += 1
	notify(p, a, msg)
end
local function reset(a: any)
	a.shop = nil
	a.peer = nil
	a.offer = nil
	a.ready = nil
end
function B.unpair(p: Player)
	local a = all[p]
	local q = a.partner
	if q and all[q] and all[q].partner == p then
		all[q].partner = nil
		update(q, "Напарник вышел из группы")
	end
	a.partner = nil
end
function B.close(p: Player)
	local a = all[p]
	if not a then
		return
	end
	local other = a.peer
	reset(a)
	if other and all[other] and all[other].peer == p then
		reset(all[other])
		update(other, "Окно закрыто")
	end
end
local function available(p: Player)
	local a = all[p]
	return a and live(p) and not a.s.run and not a.report and not a.storage and not next(a.grip)
end
local function near(p: Player, k: string)
	local r = live(p)
	return r and (r.Position - (sites :: any)[k]).Magnitude <= 8
end
function B.view(p: Player, a: any)
	if not a.shop then
		return nil
	end
	local info: any = { kind = a.shop }
	if a.shop == "list" or a.shop == "party" then
		info.partner = if a.partner then a.partner.Name else nil
		info.people = {}
		for q, b in all do
			if q ~= p and available(q) and not b.shop and (a.shop == "list" or not b.partner) then
				table.insert(info.people, { name = q.Name, id = q.UserId })
			end
		end
	elseif a.peer then
		local b = all[a.peer]
		info.name = a.peer.Name
		if a.shop == "trade" then
			info.mine = {}
			info.theirs = {}
			info.accepted = a.ready
			info.confirmed = b.ready
			info.coins = a.offer.coins
			info.payment = b.offer.coins
			for id, n in a.offer.items do
				info.mine[tostring(id)] = n
			end
			for id, n in b.offer.items do
				local it = M.byId(b.s, id)
				if it then
					table.insert(info.theirs, { k = it.k, n = n, origin = it.origin })
				end
			end
		end
	end
	return info
end
function B.handle(p: Player, a: any, op: string, id: any)
	if (op == "social" or op == "party") and not a.shop and available(p) then
		a.shop = if op == "social" then "list" else "party"
		update(p)
		return true
	end
	local k = a.shop
	if not k then
		return false
	end
	local q = a.peer
	local b = if q then all[q] else nil
	if op == "leave" or not available(p) or ((sites :: any)[k] and not near(p, k)) then
		B.close(p)
		update(p)
		return true
	end
	local msg = nil
	if k == "sell" and op == "sell" then
		local net = R.sale(a.s, id)
		msg = if net > 0 then "Продано   +" .. net else "Выбери вещи"
	elseif k == "identify" and op == "identify" and type(id) == "number" then
		local it = M.byId(a.s, id)
		msg = if R.identify(a.s, it)
			then M.catalog[it.k].name
			else "Недостаточно монет или предмет недоступен"
	elseif k == "party" and op == "unpair" and a.partner then
		B.unpair(p)
		reset(a)
	elseif (k == "list" or (k == "party" and not a.partner)) and op == "invite" and type(id) == "number" then
		for target, t in all do
			if
				target.UserId == id
				and target ~= p
				and available(target)
				and (k == "list" or not t.partner)
				and not t.shop
				and os.clock() >= (a.nextInvite or 0)
			then
				a.nextInvite = os.clock() + 5
				a.peer = target
				t.peer = p
				a.shop = "sent"
				t.shop = if k == "party" then "join" else "invite"
				local ticket = {}
				a.ticket = ticket
				update(target)
				task.delay(20, function()
					if all[p] == a and a.ticket == ticket and a.shop == "sent" and a.peer == target then
						B.close(p)
						update(p)
					end
				end)
				break
			end
		end
	elseif b and b.peer == p and available(q) then
		if k == "join" and op == "accept" and not a.partner and not b.partner then
			a.partner = q
			b.partner = p
			reset(a)
			reset(b)
			msg = "Группа собрана"
		elseif k == "invite" and op == "accept" then
			for _, side in { a, b } do
				side.shop = "trade"
				side.offer = { coins = 0, items = {} }
				side.ready = false
			end
		elseif k == "trade" then
			if op == "accept" then
				a.ready = true
				if b.ready then
					msg = if R.trade(a.s, b.s, a.offer, b.offer)
						then "Обмен завершён"
						else "Обмен отклонён. Проверь место"
					reset(a)
					reset(b)
				end
			elseif op == "coin" or op == "offer" then
				a.ready = false
				b.ready = false
				if op == "coin" and type(id) == "number" and id % 1 == 0 and id >= 0 and id <= a.s.coins then
					a.offer.coins = id
				elseif op == "offer" and type(id) == "number" then
					local it = M.byId(a.s, id)
					if it and it.p == "store" and not it.bound then
						local n = (a.offer.items[id] or 0) + 1
						a.offer.items[id] = if n <= it.n then n else nil
					end
				end
			end
		end
		update(q, msg)
	end
	update(p, msg)
	return true
end
function B.start(sessions: any, send: any, getRoot: any)
	all = sessions
	notify = send
	live = getRoot
	for key, pos in sites do
		local model = Instance.new("Model")
		model.Name = key
		model.Parent = workspace
		local trim = Color3.fromRGB(211, 158, 78)
		local coat = if key == "sell" then Color3.fromRGB(87, 48, 36) else Color3.fromRGB(44, 55, 77)
		local disk = E.part(model, "Ring", Vector3.new(0.1, 12, 12), pos, trim, false)
		disk.Shape = Enum.PartType.Cylinder
		disk.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
		disk.Transparency = 0.58
		local body = E.part(model, "Coat", Vector3.new(2.4, 3, 2), pos + Vector3.new(0, 1.5, 0), coat, true)
		E.part(model, "Hood", Vector3.new(2.6, 2.6, 2.6), pos + Vector3.new(0, 3.8, 0), coat, false).Shape =
			Enum.PartType.Ball
		for _, i in { -1, 1 } do
			E.part(model, "Eye", Vector3.new(0.15, 0.35, 0.15), pos + Vector3.new(1.22, 3.85, i * 0.35), trim, false).Material =
				Enum.Material.Neon
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = if key == "sell" then "Скупщик" else "Знаток"
		prompt.ActionText = if key == "sell" then "Продать" else "Опознать"
		prompt.MaxActivationDistance = 7
		local anchor = Instance.new("Attachment", body)
		anchor.Position = Vector3.new(0, 2.1, 0)
		prompt.Parent = anchor
		prompt.Triggered:Connect(function(p)
			if available(p) and not all[p].shop and near(p, key) then
				all[p].shop = key
				update(p)
			end
		end)
	end
	task.spawn(function()
		while task.wait(0.5) do
			for p, a in all do
				if a.shop and (not available(p) or ((sites :: any)[a.shop] and not near(p, a.shop))) then
					B.close(p)
					update(p)
				end
			end
		end
	end)
end
return B

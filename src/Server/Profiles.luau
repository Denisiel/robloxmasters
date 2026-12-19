--!strict
-- Сохраняем только данные рюкзака. Studio использует изолированное хранилище в памяти.
local Profiles = {}
function Profiles.snapshot(s: any)
	local items = {}
	for _, it in s.items do
		local copy = table.clone(it)
		copy.on = nil
		table.insert(items, copy)
	end
	return {
		items = items,
		coins = s.coins,
		xp = s.xp,
		serial = s.serial,
		bind = table.clone(s.bind),
		capacity = s.capacity,
		run = false,
		rev = s.rev,
	}
end
function Profiles.new(store: any, token: string, factory: () -> any)
	local memory: any = {}
	local api: any = {}
	function api.open(uid: number)
		if not store then
			return memory[uid] or factory()
		end
		local record = store:UpdateAsync("user/" .. uid, function(prev: any)
			if prev and (prev.schema ~= 1 or (prev.owner ~= token and (prev.expires or 0) > os.time())) then
				return nil
			end
			return { schema = 1, owner = token, expires = os.time() + 180, data = if prev then prev.data else factory() }
		end)
		return if record and record.owner == token then record.data else nil
	end
	function api.write(uid: number, s: any, release: boolean)
		local snapshot = Profiles.snapshot(s)
		if not store then
			memory[uid] = snapshot
			return true
		end
		local saved = store:UpdateAsync("user/" .. uid, function(prev: any)
			if not prev or prev.owner ~= token or prev.data.rev > snapshot.rev then
				return nil
			end
			return {
				schema = 1,
				owner = if release then "" else token,
				expires = if release then 0 else os.time() + 180,
				data = snapshot,
			}
		end)
		return saved ~= nil
	end
	return api
end
return Profiles

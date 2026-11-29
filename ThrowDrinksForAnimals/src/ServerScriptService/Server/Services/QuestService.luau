--!nonstrict
-- QuestService: daily (3/day), weekly (3/week), chain quests (world, throw, collection,
-- training, rebirth, secret) and event quests. Services report progress with
--   S.Quest.Progress(player, eventName, amount, ctx)
-- Value events (Power, Species, Zone, Combo, ...) track a maximum instead of a sum.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)

local Quest = Content.Quest
local Rarity = Content.Rarity

local QuestService = {}
local S

local function dayKey(): string
	return tostring(math.floor(os.time() / 86400))
end
local function weekKey(): string
	return tostring(math.floor((os.time() - 345600) / 604800))
end
QuestService.DayKey = dayKey
QuestService.WeekKey = weekKey

local function filterOk(q, ctx): boolean
	local f = q.Filter
	if not f then
		return true
	end
	ctx = ctx or {}
	if f.World and ctx.World ~= f.World then
		return false
	end
	if f.MinRarity and (not ctx.Rarity or Rarity.Index(ctx.Rarity) < Rarity.Index(f.MinRarity)) then
		return false
	end
	if f.MinZone and (not ctx.Zone or ctx.Zone < f.MinZone) then
		return false
	end
	return true
end

-- current value for value-type quests when they become active
local function currentValue(data, q): number
	local e = q.Event
	if e == "Power" then
		return data.ThrowPower
	elseif e == "Species" then
		return Formulas.DiscoveredCount(data)
	elseif string.sub(e, 1, 12) == "WorldSpecies" then
		return Formulas.DiscoveredCount(data, tonumber(string.sub(e, 13)))
	elseif e == "Zone" and q.Filter and q.Filter.World then
		return (data.Stats.BestZones and data.Stats.BestZones[tostring(q.Filter.World)]) or 0
	elseif e == "Rebirth" then
		return data.Rebirths
	elseif e == "Secret" then
		return data.Stats.SecretsFound or 0
	elseif e == "WorldReached" then
		return data.Worlds.HighestEver
	end
	return 0
end

local function pickRandom(pool, n, seed)
	local rng = Random.new(seed)
	local copy = table.clone(pool)
	local out = {}
	for _ = 1, math.min(n, #copy) do
		local i = rng:NextInteger(1, #copy)
		table.insert(out, table.remove(copy, i))
	end
	return out
end

local function makeEntry(player, data, q)
	local target = q.Target
	if q.TargetIncomeSeconds then
		local world = Content.World.Get(data.Worlds.Highest)
		target = math.max(S.Stats.Income(player) * q.TargetIncomeSeconds, world.IncomeScale * 500)
		local mag = 10 ^ math.max(0, math.floor(math.log10(target)) - 1)
		target = math.floor(target / mag + 0.5) * mag
	end
	local p = Quest.IsValueEvent(q.Event) and math.min(currentValue(data, q), target) or 0
	return { Id = q.Id, P = p, T = target, C = false }
end

-- makes sure daily / weekly lists are current and chains are initialised
function QuestService.Refresh(player: Player)
	local data = S.PlayerData.Get(player)
	if not data then
		return
	end
	local qd = data.Quests
	local changed = false
	local dk, wk = dayKey(), weekKey()
	if qd.Daily.Key ~= dk then
		qd.Daily = { Key = dk, List = {} }
		for _, q in ipairs(pickRandom(Quest.DailyPool, Quest.DailyCount, (tonumber(dk) or 0) * 7 + player.UserId % 1000)) do
			table.insert(qd.Daily.List, makeEntry(player, data, q))
		end
		changed = true
	end
	if qd.Weekly.Key ~= wk then
		qd.Weekly = { Key = wk, List = {} }
		for _, q in ipairs(pickRandom(Quest.WeeklyPool, Quest.WeeklyCount, (tonumber(wk) or 0) * 13 + player.UserId % 1000)) do
			table.insert(qd.Weekly.List, makeEntry(player, data, q))
		end
		changed = true
	end
	for _, chainId in ipairs(Quest.ChainOrder) do
		local chain = Quest.Chains[chainId]
		local st = qd.Chains[chainId]
		if not st then
			st = { Step = 1 }
			local q = chain.Quests[1]
			local e = makeEntry(player, data, q)
			st.P, st.T = e.P, e.T
			qd.Chains[chainId] = st
			changed = true
		end
	end
	local ev = S.Event.GetActive()
	if ev then
		qd.Event[ev.Id] = qd.Event[ev.Id] or {}
		for i, q in ipairs(ev.Quests) do
			local k = tostring(i)
			if not qd.Event[ev.Id][k] then
				qd.Event[ev.Id][k] = { P = 0, T = q.Target, C = false }
				changed = true
			end
		end
	end
	if changed then
		S.PlayerData.MarkDirty(player, "Quests")
	end
end

local function bump(entry, q, amount, isValue): boolean
	if entry.C or entry.P >= entry.T then
		return false
	end
	if isValue then
		if amount <= entry.P then
			return false
		end
		entry.P = math.min(amount, entry.T)
	else
		entry.P = math.min(entry.P + amount, entry.T)
	end
	return entry.P >= entry.T
end

function QuestService.Progress(player: Player, event: string, amount: number, ctx)
	local data = S.PlayerData.Get(player)
	if not data or not amount or amount ~= amount then
		return
	end
	local qd = data.Quests
	if qd.Daily.Key ~= dayKey() or qd.Weekly.Key ~= weekKey() then
		QuestService.Refresh(player)
	end
	local isValue = Quest.IsValueEvent(event)
	local changed, completed = false, {}
	local function try(entry, q)
		if q and q.Event == event and filterOk(q, ctx) then
			local before = entry.P
			if bump(entry, q, amount, isValue) then
				table.insert(completed, q.Name)
			end
			if entry.P ~= before then
				changed = true
			end
		end
	end
	for _, e in ipairs(qd.Daily.List) do
		try(e, Quest.Get(e.Id))
	end
	for _, e in ipairs(qd.Weekly.List) do
		try(e, Quest.Get(e.Id))
	end
	for chainId, st in pairs(qd.Chains) do
		local chain = Quest.Chains[chainId]
		local q = chain and chain.Quests[st.Step]
		if q then
			st.C = false
			try(st, q)
		end
	end
	local ev = S.Event.GetActive()
	if ev and qd.Event[ev.Id] then
		for i, q in ipairs(ev.Quests) do
			local entry = qd.Event[ev.Id][tostring(i)]
			if entry then
				try(entry, q)
			end
		end
	end
	if changed then
		S.PlayerData.MarkDirty(player, "Quests")
	end
	for _, name in ipairs(completed) do
		S.Notify.Toast(player, "Quest complete: " .. name .. "! Claim your reward.", "Success", "📜")
	end
end

------------------------------------------------------------------------------------------
-- Claiming
------------------------------------------------------------------------------------------
local function claim(player, payload)
	local data = S.PlayerData.Get(player)
	QuestService.Refresh(player)
	local category = S.AntiExploit.String(payload.Category, 16)
	local qd = data.Quests
	local reward, title
	if category == "Daily" or category == "Weekly" then
		local idx = S.AntiExploit.Integer(payload.Index, 1, 10)
		local entry = idx and qd[category].List[idx]
		if not entry or entry.C or entry.P < entry.T then
			return { Ok = false, Error = "Quest not completed" }
		end
		entry.C = true
		local q = Quest.Get(entry.Id)
		reward, title = q.Reward, q.Name
	elseif category == "Chain" then
		local chainId = S.AntiExploit.String(payload.Chain, 32)
		local chain = chainId and Quest.Chains[chainId]
		local st = chain and qd.Chains[chainId]
		local q = st and chain.Quests[st.Step]
		if not q or st.P < st.T then
			return { Ok = false, Error = "Quest not completed" }
		end
		reward, title = q.Reward, q.Name
		st.Step += 1
		local nextQ = chain.Quests[st.Step]
		if nextQ then
			local e = makeEntry(player, data, nextQ)
			st.P, st.T = e.P, e.T
		else
			st.P, st.T = 0, 0
			st.Done = true
		end
	elseif category == "Event" then
		local ev = S.Event.GetActive()
		local idx = S.AntiExploit.Integer(payload.Index, 1, 20)
		local entry = ev and idx and qd.Event[ev.Id] and qd.Event[ev.Id][tostring(idx)]
		if not entry or entry.C or entry.P < entry.T then
			return { Ok = false, Error = "Quest not completed" }
		end
		entry.C = true
		local q = ev.Quests[idx]
		reward = table.clone(q.Reward)
		reward.EventId = ev.Id
		title = q.Name
	else
		return { Ok = false, Error = "Invalid quest" }
	end
	S.PlayerData.MarkDirty(player, "Quests")
	local lines = S.Reward.Grant(player, reward, "Quest")
	S.Notify.Popup(player, "Quest Reward: " .. title, lines, "📜")
	return { Ok = true }
end

function QuestService.Init(registry)
	S = registry
	S.Action.Register("ClaimQuest", claim, { Rate = 3, Burst = 6 })
end

function QuestService.Start()
	S.PlayerData.Loaded:Connect(function(player)
		QuestService.Refresh(player)
	end)
	S.PlayerData.CurrencyAdded:Connect(function(player, currency, amount, source)
		if currency == "Cash" and source ~= "Trade" then
			QuestService.Progress(player, "EarnCash", amount)
		end
	end)
	-- daily reset check for long sessions
	task.spawn(function()
		while true do
			task.wait(60)
			for player in pairs(S.PlayerData.AllLoaded()) do
				QuestService.Refresh(player)
			end
		end
	end)
end

QuestService.Format = Format
return QuestService

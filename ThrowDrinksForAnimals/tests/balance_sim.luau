--!nonstrict
-- Economy balance simulation: a greedy "average active player" plays the game using the
-- real configs + Formulas. Prints when each world / rebirth is reached.
--   lune run tests/balance_sim.luau [hours] [seed]

local process = require("@lune/process")
local Harness = require("./harness")
local Shared = Harness.Shared()
local Content = Harness.require(Shared.Content)
local Formulas = Harness.require(Shared.Util.Formulas)
local Format = Harness.require(Shared.Util.Format)

local HOURS = tonumber(process.args[1]) or 45
local SEED = tonumber(process.args[2]) or 12345
local rng = Harness.Random.new(SEED)

local World, Drink, Animal, Upgrade, Training, Rebirth, Pet, Economy =
	Content.World, Content.Drink, Content.Animal, Content.Upgrade, Content.Training, Content.Rebirth, Content.Pet, Content.Economy

local function newData()
	return {
		Cash = 0, Gems = 25, ThrowPower = Economy.StartingPower, Rebirths = 0, RebirthTokens = 0,
		Upgrades = {}, RebirthShop = {}, Passes = {}, Animals = {}, Index = {},
		Drinks = { Owned = { WaterBottle = { Level = 0 } }, Equipped = "WaterBottle" },
		Pets = { Inventory = {}, Equipped = {}, NextId = 1 },
		Worlds = { Unlocked = { ["1"] = true }, Highest = 1, HighestEver = 1, Current = 1 },
		Boosts = {}, WorldPerks = {}, Collection = {},
	}
end

local data = newData()
local t = 0
local log = {}
local function event(msg)
	table.insert(log, { t, msg })
	print(("%7s  %s"):format(Format.LongTime(t), msg))
end

local statsCache, statsAt = nil, -999
local function stats()
	if t - statsAt >= 10 or not statsCache then
		statsCache = Formulas.GetStats(data, 0)
		statsAt = t
	end
	return statsCache
end
local function dirty()
	statsAt = -999
end

local function incomeTick(dt)
	local s = stats()
	data.Cash += Formulas.Income(data, s) * dt
end

-- capacity rule: replace the worst animal if the new one is better, otherwise sell new
local function addAnimal(id, tier)
	local s = stats()
	data.Index[id] = data.Index[id] or { Caught = 0 }
	data.Index[id].Caught += 1
	local def = Animal.Get(id)
	local highest = Formulas.HighestWorld(data)
	local key = Animal.Key(id, tier)
	if Formulas.AnimalCount(data) < s.Capacity then
		data.Animals[key] = (data.Animals[key] or 0) + 1
		return
	end
	local worstKey, worstIncome = nil, math.huge
	for k, c in pairs(data.Animals) do
		if c > 0 then
			local aid, at = Animal.ParseKey(k)
			local inc = Animal.GetIncome(Animal.Get(aid), at, highest)
			if inc < worstIncome then
				worstIncome, worstKey = inc, k
			end
		end
	end
	local newIncome = Animal.GetIncome(def, tier, highest)
	if worstKey and newIncome > worstIncome then
		data.Animals[worstKey] -= 1
		if data.Animals[worstKey] <= 0 then
			data.Animals[worstKey] = nil
		end
		data.Cash += worstIncome * Animal.SellSeconds
		data.Animals[key] = (data.Animals[key] or 0) + 1
	else
		data.Cash += newIncome * Animal.SellSeconds
	end
end

local combo = 0
local function doThrow()
	local s = stats()
	local _, ds = Formulas.GetEquippedDrinkStats(data)
	local meter = rng:NextNumber(0.75, 1)
	local perfect = rng:NextNumber() < 0.3
	if perfect then
		meter = 1
	end
	local crit = rng:NextNumber() < s.CritChance
	combo = math.min(combo + 1, s.ComboMax)
	local dist = Formulas.ThrowDistance(data.ThrowPower, ds, s, meter, perfect, crit, combo) * rng:NextNumber(0.95, 1.05)
	local world = World.Get(data.Worlds.Current)
	local zone = World.ZoneForDistance(world, dist)
	local lucky = rng:NextNumber() < s.LuckyChance
	local luck = s.Luck * ds.Luck * (lucky and Economy.LuckyThrowLuck or 1)
	local count = Formulas.AttractCount(ds, s)
	for _, a in ipairs(Formulas.RollAnimals(world.Id, zone, count, luck, ds.RarityBonus + s.RarityBonus, rng)) do
		addAnimal(a.Id, a.Tier)
	end
	data.Cash += Formulas.ThrowCash(ds, s, world.Zones[zone].ValueMult)
	return s.Cooldown + 0.55, zone
end

local function bestStation()
	local list = Training.Stations[data.Worlds.Current]
	local best
	for _, st in ipairs(list) do
		if data.ThrowPower >= st.RequiredPower then
			best = st
		end
	end
	return best
end

local function doTrain(seconds)
	local s = stats()
	local st = bestStation()
	local reps = seconds / s.RepInterval
	data.ThrowPower += Formulas.TrainingGain(st, 0, s) * reps
end

local function tryBuyUpgrades(budgetFrac)
	local bought = true
	local guard = 0
	while bought and guard < 200 do
		bought = false
		guard += 1
		local best, bestCost
		for _, u in ipairs(Upgrade.Cash) do
			local l = data.Upgrades[u.Id] or 0
			if l < u.MaxLevel then
				local cost = Upgrade.GetCost(u, l)
				if cost <= data.Cash * budgetFrac and (not bestCost or cost < bestCost) then
					best, bestCost = u, cost
				end
			end
		end
		if best then
			data.Cash -= bestCost
			data.Upgrades[best.Id] = (data.Upgrades[best.Id] or 0) + 1
			bought = true
			dirty()
		end
	end
end

local function tryBuyDrinks(budgetFrac)
	for w = 1, data.Worlds.Highest do
		for _, d in ipairs(Drink.GetByWorld(w)) do
			if not data.Drinks.Owned[d.Id] then
				local price = Drink.GetPrice(d)
				if price <= data.Cash * budgetFrac then
					data.Cash -= price
					data.Drinks.Owned[d.Id] = { Level = 0 }
				end
			end
		end
	end
	-- equip best by distance product
	local best, bestScore = nil, 0
	for id, o in pairs(data.Drinks.Owned) do
		local s = Drink.GetStats(Drink.Get(id), o.Level, Formulas.HighestWorld(data))
		local score = s.DistanceMult * s.PowerMult
		if score > bestScore then
			best, bestScore = id, score
		end
	end
	data.Drinks.Equipped = best
end

local lastHatch = -999
local hatchedInWorld = {}
local function tryHatch(budgetFrac)
	if t - lastHatch < 90 then
		return
	end
	local hw = data.Worlds.Highest
	if (hatchedInWorld[hw] or 0) >= 25 then
		return
	end
	lastHatch = t
	local egg = nil
	for _, id in ipairs(Pet.EggOrder) do
		local e = Pet.GetEgg(id)
		if e.Currency == "Cash" and e.World == data.Worlds.Highest then
			egg = e
		end
	end
	if not egg then
		return
	end
	local cost = Pet.GetEggCost(egg)
	local hatched = 0
	while cost <= data.Cash * budgetFrac and hatched < 1 do
		data.Cash -= cost
		hatched += 1
		local roll = rng:NextNumber() * 100
		local acc, pick = 0, egg.Pets[1].Id
		for _, p in ipairs(egg.Pets) do
			acc += p.Chance
			if roll <= acc then
				pick = p.Id
				break
			end
		end
		local uid = tostring(data.Pets.NextId)
		data.Pets.NextId += 1
		data.Pets.Inventory[uid] = { Id = pick, Tier = 0, Level = 1 }
	end
	if hatched > 0 then
		hatchedInWorld[hw] = (hatchedInWorld[hw] or 0) + hatched
		-- equip best
		local list = {}
		for uid, p in pairs(data.Pets.Inventory) do
			local b = Pet.GetBoosts(Pet.Get(p.Id), p.Tier, p.Level, Formulas.HighestWorld(data))
			table.insert(list, { uid, (b.Cash or 0) * 2 + (b.Training or 0) + (b.Luck or 0) + (b.Range or 0) })
		end
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		data.Pets.Equipped = {}
		for i = 1, math.min(stats().PetSlots, #list) do
			table.insert(data.Pets.Equipped, list[i][1])
		end
		-- keep inventory small
		for i = 40, #list do
			data.Pets.Inventory[list[i][1]] = nil
		end
		dirty()
	end
end

local reqMet = {}
local zoneAtEntry = 0
local function trackRequirements()
	local nextId = data.Worlds.Highest + 1
	local w = World.Get(nextId)
	if not w then
		return
	end
	reqMet[nextId] = reqMet[nextId] or {}
	local r = reqMet[nextId]
	if not r.Power and data.ThrowPower >= w.Requirements.Power then
		r.Power = t
	end
	if not r.Cash and data.Cash >= w.Requirements.Cash then
		r.Cash = t
	end
	if not r.Species and Formulas.DiscoveredCount(data, nextId - 1) >= w.Requirements.Species then
		r.Species = t
	end
	local cw = World.Get(data.Worlds.Current)
	local z = World.ZoneForDistance(cw, Formulas.PreviewDistance(data, stats()))
	if z >= 6 and not r.Zone6 then
		r.Zone6 = t
	end
end

local function tryUnlockWorld()
	local nextId = data.Worlds.Highest + 1
	if nextId > World.Count then
		return false
	end
	trackRequirements()
	local ok = Formulas.CanUnlockWorld(data, nextId)
	if ok then
		local w = World.Get(nextId)
		if nextId > data.Worlds.HighestEver then
			local cur = World.Get(data.Worlds.Current)
			local pvExit = Formulas.PreviewDistance(data, stats())
			print(("        EXIT w%d preview %s base %s ratio %.2f  -> suggested base %s | trainMult %.1f distMult %.1f"):format(
				cur.Id, Format.Number(pvExit), Format.Number(cur.DistanceBase), pvExit / cur.DistanceBase, Format.Number(pvExit / 16),
				stats().TrainingMult, stats().ThrowMult * stats().DistanceMult))
		end
		data.Cash -= w.Requirements.Cash
		data.Worlds.Unlocked[tostring(nextId)] = true
		data.Worlds.Highest = nextId
		data.Worlds.Current = nextId
		local firstTime = nextId > data.Worlds.HighestEver
		data.Worlds.HighestEver = math.max(data.Worlds.HighestEver, nextId)
		local r = reqMet[nextId] or {}
		local function at(x)
			return x and Format.LongTime(x) or "-"
		end
		local st = Formulas.GetStats(data, 0)
		local pv = Formulas.PreviewDistance(data, st)
		local entryZone = World.ZoneForDistance(w, pv)
		if firstTime then
			print(("        ENTRY w%d preview %s base %s ratio %.2f"):format(nextId, Format.Number(pv), Format.Number(w.DistanceBase), pv / w.DistanceBase))
		end
		event(("%s World %d %s  power %s inc %s/s animals %d/%d rb %d | met: P %s C %s S %s z6 %s | entry zone %d"):format(
			firstTime and "NEW " or "    ", nextId, w.Name, Format.Number(data.ThrowPower),
			Format.Number(Formulas.Income(data, st)), Formulas.AnimalCount(data), st.Capacity, data.Rebirths,
			at(r.Power), at(r.Cash), at(r.Species), at(r.Zone6), entryZone))
		reqMet[nextId] = nil
		dirty()
		return true
	end
	return false
end

local function spendTokens()
	local prio = { "KeepWorlds", "StartingCash", "PowerMemory", "KeepDrinks", "CashBoost", "TrainBoost", "PowerBoost", "LuckBoost", "FastThrow", "ExtraPetSlot" }
	local bought = true
	while bought do
		bought = false
		for _, id in ipairs(prio) do
			local item = Rebirth.ShopById[id]
			local l = data.RebirthShop[id] or 0
			if l < item.MaxLevel then
				local cost = Rebirth.GetShopCost(item, l)
				if cost <= data.RebirthTokens then
					data.RebirthTokens -= cost
					data.RebirthShop[id] = l + 1
					bought = true
					break
				end
			end
		end
	end
end

local function doRebirth()
	local ok, cost = Formulas.CanRebirth(data)
	if not ok then
		return false
	end
	local tokens = Rebirth.GetTokens(data.Rebirths, data.Worlds.Highest)
	data.Rebirths += 1
	data.RebirthTokens += tokens
	spendTokens()
	local rs = data.RebirthShop
	local keepWorld = 1 + (rs.KeepWorlds or 0)
	data.Cash = (rs.StartingCash or 0) > 0 and World.Get(math.min(rs.StartingCash + 1, 10)).Requirements.Cash * 0.5 or 0
	data.ThrowPower = math.max(Economy.StartingPower, data.ThrowPower * 0.02 * (rs.PowerMemory or 0))
	if (rs.KeepDrinks or 0) == 0 then
		data.Drinks = { Owned = { WaterBottle = { Level = 0 } }, Equipped = "WaterBottle" }
	end
	data.Worlds.Unlocked = {}
	for w = 1, keepWorld do
		data.Worlds.Unlocked[tostring(w)] = true
	end
	data.Worlds.Highest = math.min(keepWorld, data.Worlds.Highest)
	data.Worlds.Current = data.Worlds.Highest
	for _, u in ipairs(Upgrade.Cash) do
		if u.Reset then
			data.Upgrades[u.Id] = nil
		end
	end
	dirty()
	event(("REBIRTH #%d (cost %s, +%d tokens)"):format(data.Rebirths, Format.Number(cost), tokens))
	return true
end

------------------------------------------------------------------------------------------
local endT = HOURS * 3600
local lastRebirthT = 0
local nextReport = 3600
while t < endT do
	local s = stats()
	local nextWorld = World.Get(data.Worlds.Highest + 1)
	local reqPower = nextWorld and nextWorld.Requirements.Power or math.huge
	local current = World.Get(data.Worlds.Current)
	-- how far can we throw vs current world's last zone
	local preview = Formulas.PreviewDistance(data, s)
	local wantPower = data.ThrowPower < reqPower or preview < current.Zones[6].Start
	local storageFull = Formulas.AnimalCount(data) >= s.Capacity
	local block = 30
	if wantPower and (storageFull or rng:NextNumber() < 0.55) then
		doTrain(block)
		incomeTick(block)
		t += block
	else
		local used = 0
		while used < block do
			local dt = doThrow()
			used += dt
		end
		incomeTick(used)
		t += used
	end
	-- spending decisions
	local canAfford = nextWorld and data.ThrowPower >= reqPower
	tryBuyDrinks(canAfford and 0.1 or 0.5)
	tryBuyUpgrades(canAfford and 0.05 or 0.3)
	tryHatch(canAfford and 0.02 or 0.08)
	tryUnlockWorld()
	-- rebirth when available and the next world is more than ~15 min of income away
	if Formulas.CanRebirth(data) and (t - lastRebirthT) > 300 then
		local nw = World.Get(data.Worlds.Highest + 1)
		local inc = Formulas.Income(data, stats())
		local eta = nw and math.max(0, nw.Requirements.Cash - data.Cash) / math.max(inc, 1) or math.huge
		if eta > 900 or (nw and data.ThrowPower < nw.Requirements.Power * 0.3) then
			doRebirth()
			lastRebirthT = t
		end
	end
	if t >= nextReport then
		nextReport += 3600
		local st = Formulas.GetStats(data, 0)
		print(("        [%dh] world %d, power %s, cash %s, income %s/s, animals %d/%d, species %d, rebirths %d"):format(
			math.floor(t / 3600), data.Worlds.Highest, Format.Number(data.ThrowPower), Format.Number(data.Cash),
			Format.Number(Formulas.Income(data, st)), Formulas.AnimalCount(data), st.Capacity, Formulas.DiscoveredCount(data), data.Rebirths))
	end
end

print("\nSpecies discovered: " .. Formulas.DiscoveredCount(data) .. " / " .. Content.TotalSpecies)

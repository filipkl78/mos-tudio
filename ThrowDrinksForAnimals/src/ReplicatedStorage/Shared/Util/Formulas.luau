--!nonstrict
-- Formulas: every gameplay calculation, shared by server (authoritative) and client
-- (display only). The server never trusts client numbers; the client uses the same
-- functions to show accurate previews.

local Shared = script.Parent.Parent
local Content = require(Shared:WaitForChild("Content"))

local Rarity = Content.Rarity
local World = Content.World
local Economy = Content.Economy
local Drink = Content.Drink
local Animal = Content.Animal
local Pet = Content.Pet
local Upgrade = Content.Upgrade
local Rebirth = Content.Rebirth
local Monetization = Content.Monetization
local Reward = Content.Reward
local Training = Content.Training

local Formulas = {}

local function level(map, id): number
	return (map and map[id]) or 0
end

function Formulas.HighestWorld(data): number
	return math.clamp(data.Worlds and data.Worlds.HighestEver or 1, 1, World.Count)
end

-- Set of species the player currently owns (at least one animal of any tier)
function Formulas.OwnedSpecies(data)
	local owned = {}
	for key, count in pairs(data.Animals or {}) do
		if count > 0 then
			local id = Animal.ParseKey(key)
			if id then
				owned[id] = true
			end
		end
	end
	return owned
end

function Formulas.DiscoveredCount(data, worldKey): number
	local n = 0
	for id in pairs(data.Index or {}) do
		local def = Animal.Get(id)
		if def and (worldKey == nil or def.World == worldKey) then
			n += 1
		end
	end
	return n
end

function Formulas.HasMilestoneUnlock(data, unlockName: string): boolean
	local rebirths = data.Rebirths or 0
	for _, m in ipairs(Rebirth.Milestones) do
		if rebirths >= m.Rebirths and (m.Rewards.Unlock == unlockName or m.Rewards.Unlock2 == unlockName) then
			return true
		end
	end
	return false
end

function Formulas.BoostActive(data, boostType: string, now: number): boolean
	local b = data.Boosts and data.Boosts[boostType]
	return b ~= nil and b > now
end

--------------------------------------------------------------------------------------
-- Aggregated stats
--------------------------------------------------------------------------------------
function Formulas.GetStats(data, now)
	now = now or os.time()
	local upg = data.Upgrades or {}
	local rshop = data.RebirthShop or {}
	local passes = data.Passes or {}
	local rebirths = data.Rebirths or 0
	local highest = Formulas.HighestWorld(data)

	local s = {
		CashMult = 1, TrainingMult = 1, ThrowMult = 1, DistanceMult = 1, Luck = 1, GemMult = 1,
		RarityBonus = 0, CritChance = Economy.CritChance, CritMult = Economy.CritMult,
		LuckyChance = Economy.LuckyThrowChance, ValueMult = 1, EventTokenMult = 1,
		AttractBonus = 0, Capacity = Economy.AnimalCapacityBase, PetSlots = Economy.PetSlotsBase,
		PetStorage = Economy.PetStorageBase, PerfectWindow = Economy.PerfectWindow,
		ComboWindow = Economy.ComboWindow, ComboMax = Economy.ComboMax, OfflinePct = Economy.OfflineEarningsBase,
		AutoTrain = false, AutoCollect = false, AutoThrow = false, TripleHatch = false,
		HighestWorld = highest,
	}

	-- 1) upgrades (additive inside each stat)
	local add = { CashMult = 0, TrainingMult = 0, ThrowMult = 0, DistanceMult = 0, Luck = 0, GemMult = 0 }
	local cooldownReduction, repReduction = 0, 0
	for _, u in ipairs(Upgrade.Cash) do
		local l = level(upg, u.Id)
		if l > 0 then
			if u.Stat == "CooldownReduction" then
				cooldownReduction += l * u.PerLevel
			elseif u.Stat == "RepReduction" then
				repReduction += l * u.PerLevel
			elseif u.Stat == "CritChance" then
				s.CritChance += l * u.PerLevel
			elseif u.Stat == "AttractBonus" then
				s.AttractBonus += l * u.PerLevel
			elseif u.Stat == "Capacity" then
				s.Capacity += l * u.PerLevel
			elseif add[u.Stat] ~= nil then
				add[u.Stat] += l * u.PerLevel
			end
		end
	end
	for _, u in ipairs(Upgrade.Gems) do
		local l = level(upg, u.Id)
		if l > 0 then
			if u.Stat == "AutoTrain" then
				s.AutoTrain = true
			elseif u.Stat == "AutoCollect" then
				s.AutoCollect = true
			elseif u.Stat == "PerfectWindow" then
				s.PerfectWindow += l * u.PerLevel
			elseif u.Stat == "ComboWindow" then
				s.ComboWindow += l * u.PerLevel
				s.ComboMax += l * 5
			elseif u.Stat == "OfflinePct" then
				s.OfflinePct += l * u.PerLevel
			elseif u.Stat == "GemMult" then
				add.GemMult += l * u.PerLevel
			elseif u.Stat == "PetStorage" then
				s.PetStorage += l * u.PerLevel
			elseif u.Stat == "LuckyChance" then
				s.LuckyChance += l * u.PerLevel
			end
		end
	end
	for stat, v in pairs(add) do
		s[stat] *= (1 + v)
	end

	-- 2) world token perks
	for _, perk in ipairs(Reward.WorldPerks) do
		local l = level(data.WorldPerks, perk.Id)
		if l > 0 then
			s[perk.Stat] *= (1 + l * perk.PerLevel)
		end
	end

	-- 3) rebirths + rebirth shop + milestones
	s.CashMult *= 1 + rebirths * Rebirth.CashMultPerRebirth
	s.TrainingMult *= 1 + rebirths * Rebirth.PowerMultPerRebirth
	s.CashMult *= 1 + level(rshop, "CashBoost") * 0.1
	s.TrainingMult *= 1 + level(rshop, "TrainBoost") * 0.1
	s.ThrowMult *= 1 + level(rshop, "PowerBoost") * 0.1
	s.Luck *= 1 + level(rshop, "LuckBoost") * 0.05
	cooldownReduction += level(rshop, "FastThrow") * 0.04
	s.PetSlots += level(rshop, "ExtraPetSlot")
	s.TripleHatch = level(rshop, "TripleHatch") > 0
	if level(rshop, "AutoThrow") > 0 then
		s.AutoThrow = true
	end
	for _, m in ipairs(Rebirth.Milestones) do
		if rebirths >= m.Rebirths then
			local r = m.Rewards
			if r.PetSlot then
				s.PetSlots += r.PetSlot
			end
			if r.Capacity then
				s.Capacity += r.Capacity
			end
			for _, unlock in ipairs({ r.Unlock, r.Unlock2 }) do
				if unlock == "AutoTrain" then
					s.AutoTrain = true
				elseif unlock == "AutoThrow" then
					s.AutoThrow = true
				elseif unlock == "AutoCollect" then
					s.AutoCollect = true
				end
			end
		end
	end

	-- 4) game passes
	if passes.DoubleCash then
		s.CashMult *= 2
	end
	if passes.DoublePower then
		s.TrainingMult *= 2
	end
	if passes.ExtraStorage then
		s.Capacity += 150
	end
	if passes.VIP then
		s.CashMult *= 1.25
		s.Luck *= 1.1
		s.Capacity += 50
	end
	if passes.AutoThrow then
		s.AutoThrow = true
		s.AutoCollect = true
	end
	if passes.ExtraPetSlots then
		s.PetSlots += 2
		s.PetStorage += 50
	end

	-- 5) equipped pets
	local petAdd = { Cash = 0, Training = 0, Luck = 0, Range = 0, Gems = 0 }
	local pets = data.Pets
	if pets and pets.Equipped then
		for _, uid in ipairs(pets.Equipped) do
			local inst = pets.Inventory[uid]
			local def = inst and Pet.Get(inst.Id)
			if def then
				for t, v in pairs(Pet.GetBoosts(def, inst.Tier, inst.Level, highest)) do
					petAdd[t] = (petAdd[t] or 0) + v
				end
			end
		end
	end
	s.CashMult *= 1 + petAdd.Cash
	s.TrainingMult *= 1 + petAdd.Training
	s.Luck *= 1 + petAdd.Luck
	s.DistanceMult *= 1 + petAdd.Range
	s.GemMult *= 1 + petAdd.Gems
	s.PetBoosts = petAdd

	-- 6) animal traits (each owned species counts once) + collection bonuses
	local trait = { Cash = 0, Luck = 0, Power = 0, Distance = 0, Gems = 0, Crit = 0, Value = 0 }
	for id in pairs(Formulas.OwnedSpecies(data)) do
		local def = Animal.Get(id)
		if def and def.Trait and trait[def.Trait] then
			trait[def.Trait] += Animal.GetTraitValue(def)
		end
	end
	local collectionCash = 0
	for _, claimed in pairs(data.Collection or {}) do
		for _, step in ipairs(Reward.Collection) do
			if claimed[tostring(step.Percent)] then
				collectionCash += step.CashBonus
			end
		end
	end
	s.CashMult *= 1 + trait.Cash + collectionCash
	s.Luck *= 1 + trait.Luck
	s.TrainingMult *= 1 + trait.Power
	s.DistanceMult *= 1 + trait.Distance
	s.GemMult *= 1 + trait.Gems
	s.CritChance += math.min(trait.Crit, 0.25)
	s.ValueMult *= 1 + trait.Value
	s.Traits = trait

	-- 7) timed boosts
	for boostType, def in pairs(Monetization.Boosts) do
		if Formulas.BoostActive(data, boostType, now) then
			s[def.Stat] *= def.Mult
		end
	end

	s.Cooldown = math.max(Economy.MinThrowCooldown, Economy.ThrowCooldown * (1 - math.min(cooldownReduction, 0.7)))
	s.RepInterval = math.max(Economy.MinRepInterval, Economy.RepInterval * (1 - math.min(repReduction, 0.7)))
	s.CritChance = math.min(s.CritChance, 0.75)
	s.PerfectWindow = math.min(s.PerfectWindow, 0.3)
	s.OfflinePct = math.min(s.OfflinePct, 0.75)
	return s
end

--------------------------------------------------------------------------------------
-- Drinks
--------------------------------------------------------------------------------------
function Formulas.GetEquippedDrinkStats(data)
	local id = data.Drinks and data.Drinks.Equipped or Economy.StartingDrink
	local def = Drink.Get(id) or Drink.Get(Economy.StartingDrink)
	local owned = data.Drinks and data.Drinks.Owned and data.Drinks.Owned[def.Id]
	return def, Drink.GetStats(def, owned and owned.Level or 0, Formulas.HighestWorld(data))
end

--------------------------------------------------------------------------------------
-- Throwing
--------------------------------------------------------------------------------------
-- triangle wave 0 -> 1 -> 0 over ChargeCycle seconds
function Formulas.MeterValue(elapsed: number): number
	local c = Economy.ChargeCycle
	local phase = (math.max(0, elapsed) % c) / c
	if phase < 0.5 then
		return phase * 2
	end
	return 2 - phase * 2
end

function Formulas.ChargeFactor(meter: number): number
	return Economy.ChargeMin + (1 - Economy.ChargeMin) * math.clamp(meter, 0, 1)
end

function Formulas.IsPerfect(meter: number, stats): boolean
	return meter >= 1 - (stats and stats.PerfectWindow or Economy.PerfectWindow)
end

-- raw distance before randomness
function Formulas.ThrowDistance(power: number, drinkStats, stats, meter: number, perfect: boolean, crit: boolean, combo: number)
	local d = power * drinkStats.PowerMult * stats.ThrowMult * drinkStats.DistanceMult * stats.DistanceMult
	d *= Formulas.ChargeFactor(meter)
	if perfect then
		d *= Economy.PerfectMult
	end
	if crit then
		d *= stats.CritMult
	end
	d *= 1 + math.min(combo or 0, stats.ComboMax or Economy.ComboMax) * Economy.ComboStep
	return d
end

-- "Effective" throw power (no distance multipliers) - used for boss damage
function Formulas.EffectivePower(power: number, drinkStats, stats): number
	return power * drinkStats.PowerMult * stats.ThrowMult
end

-- average distance at full meter, no perfect/crit/combo: shown in the HUD
function Formulas.PreviewDistance(data, stats)
	local _, ds = Formulas.GetEquippedDrinkStats(data)
	return Formulas.ThrowDistance(data.ThrowPower or 0, ds, stats, 1, false, false, 0)
end

function Formulas.FlightTime(studs: number): number
	return math.clamp(0.9 + studs / 900, Economy.MinFlightTime, Economy.MaxFlightTime)
end

function Formulas.AttractCount(drinkStats, stats): number
	return math.clamp(Drink.AttractCount(drinkStats.Radius) + (stats.AttractBonus or 0), 1, Economy.MaxAttract)
end

function Formulas.ThrowCash(drinkStats, stats, zoneValueMult: number): number
	return drinkStats.Value * zoneValueMult * stats.CashMult * stats.ValueMult
end

--------------------------------------------------------------------------------------
-- Animal spawning
--------------------------------------------------------------------------------------
function Formulas.EntryWeight(entry, luck: number): number
	local r = Rarity.Get(entry.Animal.Rarity)
	return r.Weight * entry.ZoneFactor * (math.max(luck, 0.01) ^ r.LuckPower)
end

-- Returns list of { Id, Tier } for `count` attracted animals
function Formulas.RollAnimals(worldId: number, zone: number, count: number, luck: number, rarityBonus: number, rng)
	local pool = Animal.GetZonePool(worldId, zone)
	local out = {}
	if #pool == 0 then
		return out
	end
	local total = 0
	local weights = table.create(#pool)
	for i, e in ipairs(pool) do
		local w = Formulas.EntryWeight(e, luck)
		weights[i] = w
		total += w
	end
	for _ = 1, count do
		local roll = rng:NextNumber() * total
		local acc = 0
		local picked = pool[#pool]
		for i, e in ipairs(pool) do
			acc += weights[i]
			if roll <= acc then
				picked = e
				break
			end
		end
		local tier = 0
		local t = rng:NextNumber()
		if t < rarityBonus / 8 then
			tier = 2
		elseif t < rarityBonus then
			tier = 1
		end
		table.insert(out, { Id = picked.Animal.Id, Tier = tier })
	end
	return out
end

-- Probabilities shown in the Index / zone info: array of { Animal = def, Chance = p }
function Formulas.ZoneChances(worldId: number, zone: number, luck: number)
	local pool = Animal.GetZonePool(worldId, zone)
	local total = 0
	for _, e in ipairs(pool) do
		total += Formulas.EntryWeight(e, luck)
	end
	local out = {}
	for _, e in ipairs(pool) do
		table.insert(out, { Animal = e.Animal, Chance = total > 0 and Formulas.EntryWeight(e, luck) / total or 0 })
	end
	table.sort(out, function(a, b)
		return a.Chance > b.Chance
	end)
	return out
end

--------------------------------------------------------------------------------------
-- Economy
--------------------------------------------------------------------------------------
function Formulas.AnimalCount(data): number
	local n = 0
	for _, count in pairs(data.Animals or {}) do
		n += count
	end
	return n
end

-- cash per second from all animals, including multipliers
function Formulas.Income(data, stats): number
	local highest = Formulas.HighestWorld(data)
	local total = 0
	for key, count in pairs(data.Animals or {}) do
		if count > 0 then
			local id, tier = Animal.ParseKey(key)
			local def = id and Animal.Get(id)
			if def then
				total += count * Animal.GetIncome(def, tier, highest)
			end
		end
	end
	return total * stats.CashMult
end

function Formulas.TrainingGain(station, stationLevel: number, stats): number
	return station.Gain * (1 + (stationLevel or 0) * Training.LevelBonus) * stats.TrainingMult
end

function Formulas.FusionCost(def, resultTier: number, highestWorld: number): (number, string)
	if resultTier >= Animal.MaxTier then
		return Economy.CosmicFusionGems, "Gems"
	end
	local income = Animal.GetIncome(def, resultTier, highestWorld)
	local cost = income * Economy.FusionCostSeconds
	local mag = 10 ^ math.max(0, math.floor(math.log10(math.max(cost, 1))) - 1)
	return math.floor(cost / mag + 0.5) * mag, "Cash"
end

-- Can the player unlock world `id`? returns ok, reasons table
function Formulas.CanUnlockWorld(data, id: number)
	local w = World.Get(id)
	if not w then
		return false, { "Unknown world" }
	end
	local reasons = {}
	if not (data.Worlds.Unlocked[tostring(id - 1)] or id == 1) then
		table.insert(reasons, "Unlock " .. (World.Get(id - 1) and World.Get(id - 1).Name or "the previous world") .. " first")
	end
	if (data.ThrowPower or 0) < w.Requirements.Power then
		table.insert(reasons, "Need Throw Power")
	end
	if (data.Cash or 0) < w.Requirements.Cash then
		table.insert(reasons, "Need Cash")
	end
	if id > 1 and Formulas.DiscoveredCount(data, id - 1) < w.Requirements.Species then
		table.insert(reasons, "Discover more species")
	end
	return #reasons == 0, reasons
end

function Formulas.CanRebirth(data)
	local n = data.Rebirths or 0
	local cost = Rebirth.GetCost(n)
	local reqWorld = Rebirth.RequiredWorld(n)
	local current = data.Worlds and data.Worlds.Highest or 1
	return (data.Cash or 0) >= cost and current >= reqWorld, cost, reqWorld
end

-- capacity check
function Formulas.FreeSlots(data, stats): number
	return math.max(0, stats.Capacity - Formulas.AnimalCount(data))
end

return Formulas

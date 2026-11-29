--!nonstrict
-- Validates that every config references existing content and that the data is sane.
-- Run from the project folder:  lune run tests/validate_content.luau

local Harness = require("./harness")
local Shared = Harness.Shared()
local Content = Harness.require(Shared.Content)
local Formulas = Harness.require(Shared.Util.Formulas)
local Format = Harness.require(Shared.Util.Format)

local errors = 0
local function fail(msg)
	errors += 1
	print("  [FAIL] " .. msg)
end
local function check(cond, msg)
	if not cond then
		fail(msg)
	end
end

local DRINK_KINDS = { Bottle = 1, MilkBottle = 1, Carton = 1, Can = 1, Cup = 1, BubbleTea = 1, Mug = 1, Glass = 1, Coconut = 1, Chalice = 1, Potion = 1, Flask = 1, Orb = 1 }
local FX = { Drops = 1, Bubbles = 1, Sparkle = 1, Frost = 1, Leaves = 1, Electric = 1, Steam = 1, Aurora = 1, Candy = 1, Rainbow = 1, Gold = 1, Sand = 1, Holy = 1, Fire = 1, Plasma = 1, Stars = 1, Nebula = 1, Feathers = 1, Void = 1 }
local MODEL_TYPES = { Quad = 1, Biped = 1, Bird = 1, Fish = 1, Serpent = 1, Blob = 1, Bug = 1, Dragon = 1 }

print("== Rarity ==")
check(#Content.Rarity.Order == 10, "10 rarities expected")

print("== Drinks ==")
local drinkCount = 0
for _, id in ipairs(Content.Drink.Order) do
	local d = Content.Drink.Get(id)
	drinkCount += 1
	check(Content.Rarity.Rarities[d.Rarity] ~= nil, id .. ": bad rarity " .. tostring(d.Rarity))
	check(d.World >= 1 and d.World <= 10, id .. ": bad world")
	check(DRINK_KINDS[d.Kind] ~= nil, id .. ": unknown kind " .. tostring(d.Kind))
	check(FX[d.Fx] ~= nil, id .. ": unknown fx " .. tostring(d.Fx))
	check(d.P > 0 and d.D > 0 and d.R > 0 and d.L > 0 and d.V > 0, id .. ": stats must be positive")
	check(typeof(d.Liquid) == "Color3", id .. ": Liquid color missing")
	local s = Content.Drink.GetStats(d, 0, 1)
	check(s.DistanceMult > 0 and s.Value > 0, id .. ": derived stats")
	if d.Source == "Shop" then
		check(d.PriceFrac ~= nil, id .. ": shop drink needs PriceFrac")
	end
end
-- shop drinks per world must be strictly improving in distance
for w = 1, 10 do
	local list = Content.Drink.GetByWorld(w)
	check(#list >= 6, "world " .. w .. " needs >= 6 shop drinks")
	local last = 0
	for _, d in ipairs(list) do
		local s = Content.Drink.GetStats(d, 0)
		check(s.DistanceMult * s.PowerMult > last, d.Id .. ": shop drinks of a world must improve distance")
		last = s.DistanceMult * s.PowerMult
	end
end

print("== Animals ==")
local animalCount = 0
for _, id in ipairs(Content.Animal.Order) do
	local a = Content.Animal.Get(id)
	animalCount += 1
	check(Content.Rarity.Rarities[a.Rarity] ~= nil, id .. ": bad rarity")
	check(Content.Animal.Traits[a.Trait] ~= nil, id .. ": bad trait " .. tostring(a.Trait))
	check(a.M and MODEL_TYPES[a.M.T] ~= nil, id .. ": bad model type")
	check(typeof(a.M.C1) == "Color3" and typeof(a.M.C2) == "Color3", id .. ": model colors")
	if a.World >= 1 and a.World <= 10 then
		check(a.Zone >= 1 and a.Zone <= 6, id .. ": zone out of range")
	elseif a.World > 100 then
		check(a.Zone >= 1 and a.Zone <= 4, id .. ": event zone out of range")
	else
		check(a.Exclusive == true, id .. ": world 0 animals must be exclusive")
	end
	check(Content.Animal.GetIncome(a, 0, 1) > 0, id .. ": income")
end
for w = 1, 10 do
	for z = 1, 6 do
		check(#Content.Animal.GetZonePool(w, z) >= 2, ("world %d zone %d pool too small"):format(w, z))
	end
end
for _, ev in ipairs(Content.Event.Events) do
	for z = 1, 4 do
		check(#Content.Animal.GetZonePool(ev.WorldId, z) >= 1, ev.Id .. " zone " .. z .. " empty pool")
	end
end

print("== Pets & Eggs ==")
local petCount, eggCount = 0, 0
for _ in pairs(Content.Pet.Pets) do
	petCount += 1
end
for _, eggId in ipairs(Content.Pet.EggOrder) do
	local egg = Content.Pet.GetEgg(eggId)
	eggCount += 1
	local sum = 0
	for _, p in ipairs(egg.Pets) do
		check(Content.Pet.Get(p.Id) ~= nil, eggId .. ": missing pet " .. p.Id)
		sum += p.Chance
	end
	check(math.abs(sum - 100) < 0.01, eggId .. (": chances sum to %.3f"):format(sum))
	check(Content.Pet.GetEggCost(egg) > 0, eggId .. ": cost")
end
for id, p in pairs(Content.Pet.Pets) do
	check(MODEL_TYPES[p.M.T] ~= nil, "pet " .. id .. " model type")
	for t in pairs(p.Boosts) do
		check(Content.Pet.BoostNames[t] ~= nil, "pet " .. id .. " boost type " .. t)
	end
end

local function checkReward(where, r)
	if not r then
		return
	end
	if r.Drink then
		check(Content.Drink.Get(r.Drink) ~= nil, where .. ": drink " .. r.Drink)
	end
	if r.Animal then
		check(Content.Animal.Get(r.Animal) ~= nil, where .. ": animal " .. r.Animal)
	end
	if r.Title then
		check(Content.Cosmetic.Titles[r.Title] ~= nil, where .. ": title " .. r.Title)
	end
	if r.Trail then
		check(Content.Cosmetic.Trails[r.Trail] ~= nil, where .. ": trail " .. r.Trail)
	end
	if r.LandingEffect then
		check(Content.Cosmetic.LandingEffects[r.LandingEffect] ~= nil, where .. ": landing fx " .. r.LandingEffect)
	end
	if r.Boost then
		check(r.Boost.Type == "All" or Content.Monetization.Boosts[r.Boost.Type] ~= nil, where .. ": boost " .. tostring(r.Boost.Type))
	end
end

print("== Quests ==")
local questCount = 0
for id, q in pairs(Content.Quest.ById) do
	questCount += 1
	check(q.Target or q.TargetIncomeSeconds, id .. ": target")
	check(q.Desc and string.find(q.Desc, "%%s"), id .. ": description needs %s")
	checkReward("quest " .. id, q.Reward)
end
for _, ev in ipairs(Content.Event.Events) do
	for _, q in ipairs(ev.Quests) do
		checkReward("event quest " .. q.Id, q.Reward)
	end
	for _, item in ipairs(ev.Shop) do
		if item.Type == "Drink" then
			check(Content.Drink.Get(item.Id) ~= nil, ev.Id .. " shop drink " .. item.Id)
		elseif item.Type == "Title" then
			check(Content.Cosmetic.Titles[item.Title] ~= nil, ev.Id .. " shop title " .. item.Title)
		elseif item.Type == "Boost" then
			check(Content.Monetization.Boosts[item.Boost] ~= nil, ev.Id .. " shop boost")
		end
	end
end

print("== Achievements / Rebirth / Rewards ==")
for _, a in ipairs(Content.Achievement.List) do
	check(#a.Tiers == #a.Gems, a.Id .. ": tiers/gems length")
	checkReward("achievement " .. a.Id, { Drink = a.Drink, Animal = a.Animal, Title = a.Title })
end
for _, m in ipairs(Content.Rebirth.Milestones) do
	checkReward("milestone " .. m.Rebirths, m.Rewards)
end
for _, d in ipairs(Content.Reward.Daily) do
	checkReward("daily " .. d.Day, d.Rewards)
end
for _, p in ipairs(Content.Reward.Playtime) do
	checkReward("playtime " .. p.Minutes, p.Rewards)
end
for id, s in pairs(Content.Reward.Secrets) do
	checkReward("secret " .. id, s.Rewards)
end
for key, p in pairs(Content.Monetization.Products) do
	checkReward("product " .. key, p.Grant)
end

print("== Training ==")
for w = 1, 10 do
	local list = Content.Training.Stations[w]
	check(#list == 4, "world " .. w .. " needs 4 stations")
	for s = 2, 4 do
		check(list[s].Gain > list[s - 1].Gain, list[s].Id .. ": gain must increase")
		check(list[s].RequiredPower >= list[s - 1].RequiredPower, list[s].Id .. ": requirement must not decrease")
	end
end

print("== World zone math ==")
for w = 1, 10 do
	local world = Content.World.Get(w)
	local prev = -1
	for _, d in ipairs({ 0, world.DistanceBase * 0.5, world.DistanceBase * 3, world.DistanceBase * 20, world.DistanceBase * 1000 }) do
		local studs = Content.World.DistanceToFieldStuds(world, d)
		check(studs >= prev, "world " .. w .. " field mapping must be monotonic")
		check(studs <= Content.World.FieldLength(), "world " .. w .. " field mapping overflow")
		prev = studs
	end
end

print("== Format ==")
check(Format.Number(999) == "999", "Format 999 -> " .. Format.Number(999))
check(Format.Number(1000) == "1K", "Format 1000 -> " .. Format.Number(1000))
check(Format.Number(1234567) == "1.23M", "Format 1234567 -> " .. Format.Number(1234567))
check(Format.Number(999999) == "999K", "Format 999999 -> " .. Format.Number(999999))
check(Format.Number(1.5e15) == "1.5Qa", "Format 1.5e15 -> " .. Format.Number(1.5e15))
check(Format.Commas(1234567) == "1,234,567", "Commas -> " .. Format.Commas(1234567))
check(Format.Time(75) == "1:15", "Time 75 -> " .. Format.Time(75))

print("== Formulas sanity ==")
local data = {
	Cash = 0, ThrowPower = 10, Rebirths = 0, Upgrades = {}, RebirthShop = {}, Passes = {},
	Animals = { ["Rabbit:0"] = 3, ["Fox:1"] = 1 }, Index = { Rabbit = {}, Fox = {} },
	Drinks = { Owned = { WaterBottle = { Level = 0 } }, Equipped = "WaterBottle" },
	Pets = { Inventory = {}, Equipped = {} }, Worlds = { Unlocked = { ["1"] = true }, Highest = 1, HighestEver = 1 },
	Boosts = {}, WorldPerks = {}, Collection = {},
}
local stats = Formulas.GetStats(data, 0)
check(stats.DistanceMult > 1 and stats.Luck > 1, "Rabbit (Distance) and Fox (Luck) traits should apply")
check(stats.CashMult == 1, "no cash trait owned -> CashMult 1")
local income = Formulas.Income(data, stats)
check(income > 0, "income > 0")
local _, ds = Formulas.GetEquippedDrinkStats(data)
local dist = Formulas.ThrowDistance(10, ds, stats, 1, false, false, 0)
check(dist > 5 and dist < 30, ("starting throw distance should be ~10m, got %.2f"):format(dist))
check(Formulas.MeterValue(0) == 0 and math.abs(Formulas.MeterValue(Content.Economy.ChargeCycle / 2) - 1) < 1e-6, "meter wave")

print(("\nContent: %d drinks, %d animals, %d pets, %d eggs, %d quests, %d achievements, %d events, %d worlds"):format(
	drinkCount, animalCount, petCount, eggCount, questCount, #Content.Achievement.List, #Content.Event.Events, Content.World.Count))
if errors > 0 then
	print(("\n%d ERRORS"):format(errors))
	error("validation failed")
end
print("\nALL CONTENT CHECKS PASSED")

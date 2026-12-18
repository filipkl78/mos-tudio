--[[
	Testy logiki (Lune). Wczytują ZBUDOWANY plik CoinEggPetSystem.rbxl i uruchamiają
	moduły gry (konfiguracja, szanse, ekwipunek, dane, limiter) poza Roblox Studio.

	Uruchomienie z katalogu CoinEggPetSystem:
		lune run build/build.luau
		lune run tests/run.luau
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local ModuleRunner = require("../build/lib/ModuleRunner")

local ROOT = process.args[1] or "."
local game = roblox.deserializePlace(fs.readFile(ROOT .. "/CoinEggPetSystem.rbxl"))

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage:FindFirstChild("Shared")

local function load(instance: any): any
	return ModuleRunner.Require(instance, game)
end

local Config = Shared:FindFirstChild("Config")
local Modules = Shared:FindFirstChild("Modules")
local CurrencyConfig = load(Config:FindFirstChild("CurrencyConfig"))
local RarityConfig = load(Config:FindFirstChild("RarityConfig"))
local PetConfig = load(Config:FindFirstChild("PetConfig"))
local EggConfig = load(Config:FindFirstChild("EggConfig"))
local MultiplierConfig = load(Config:FindFirstChild("MultiplierConfig"))
local Format = load(Modules:FindFirstChild("Format"))
local ChanceCalculator = load(Modules:FindFirstChild("ChanceCalculator"))
local MultiplierMath = load(Modules:FindFirstChild("MultiplierMath"))
local ServerModules = ServerScriptService:FindFirstChild("Modules")
local PetInventory = load(ServerModules:FindFirstChild("PetInventory"))
local DataTemplate = load(ServerModules:FindFirstChild("DataTemplate"))
local RateLimiter = load(ServerModules:FindFirstChild("RateLimiter"))
local Validation = load(ServerModules:FindFirstChild("Validation"))

local passed, failed = 0, 0
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("  PASS  " .. name)
	else
		failed += 1
		print("  FAIL  " .. name .. "\n        " .. tostring(err))
	end
end

local function expectEqual(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function expectNear(actual: number, expected: number, tolerance: number, label: string?)
	if math.abs(actual - expected) > tolerance then
		error(string.format("%s: expected %.4f +/- %.4f, got %.4f", label or "value", expected, tolerance, actual), 2)
	end
end

print("== Konfiguracja ==")

test("rarity chances sum to 100% and match the specification", function()
	local expected = { Common = 45, Uncommon = 25, Rare = 15, Epic = 8, Legendary = 4, Mythical = 2, Secret = 0.9, Exclusive = 0.1 }
	local total = 0
	for _, rarityId in RarityConfig.Order do
		local rarity = RarityConfig.Rarities[rarityId]
		expectEqual(rarity.Chance, expected[rarityId], rarityId)
		total += rarity.Chance
	end
	expectNear(total, 100, 1e-9, "sum")
end)

test("egg prices match the specification", function()
	expectEqual(EggConfig.Eggs.GoldenEgg.Price, 500, "Golden Egg")
	expectEqual(EggConfig.Eggs.GoldenEgg.Currency, "Gold", "Golden Egg currency")
	expectEqual(EggConfig.Eggs.TurquoiseEgg.Price, 2500, "Turquoise Egg")
	expectEqual(EggConfig.Eggs.TurquoiseEgg.Currency, "Turquoise", "Turquoise Egg currency")
	expectEqual(EggConfig.Eggs.RainbowEgg.Price, 10000, "Rainbow Egg")
	expectEqual(EggConfig.Eggs.RainbowEgg.Currency, "Rainbow", "Rainbow Egg currency")
end)

test("hatch counts are 1, 3 and 8 only", function()
	assert(EggConfig.IsValidCount(1) and EggConfig.IsValidCount(3) and EggConfig.IsValidCount(8))
	assert(not EggConfig.IsValidCount(2) and not EggConfig.IsValidCount(0) and not EggConfig.IsValidCount(-1))
	assert(not EggConfig.IsValidCount(0 / 0), "NaN must be rejected")
	assert(not EggConfig.IsValidCount("8"), "string must be rejected")
end)

test("every pet referenced by eggs exists, has a model and a valid rarity", function()
	local pets = ReplicatedStorage:FindFirstChild("Assets"):FindFirstChild("Pets")
	for eggId, egg in EggConfig.Eggs do
		for _, petId in egg.Pets do
			local pet = PetConfig.Pets[petId]
			assert(pet, eggId .. " -> missing pet " .. petId)
			assert(RarityConfig.Rarities[pet.Rarity], petId .. " has invalid rarity")
			assert(pets:FindFirstChild(pet.Model), petId .. " has no model " .. pet.Model)
			expectEqual(pet.Egg, eggId, petId .. ".Egg")
		end
	end
end)

test("each egg contains exactly one pet of every rarity", function()
	for eggId, egg in EggConfig.Eggs do
		local seen = {}
		for _, petId in egg.Pets do
			local rarity = PetConfig.Pets[petId].Rarity
			assert(not seen[rarity], eggId .. " has two " .. rarity .. " pets")
			seen[rarity] = true
		end
		for _, rarityId in RarityConfig.Order do
			assert(seen[rarityId], eggId .. " has no " .. rarityId .. " pet")
		end
	end
end)

test("assets exist for every currency, egg and remote", function()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	for _, currencyId in CurrencyConfig.Order do
		assert(assets.Coins:FindFirstChild(CurrencyConfig.Currencies[currencyId].CoinModel), "coin model " .. currencyId)
		assert(assets.UI.CoinIcons:FindFirstChild(currencyId), "coin icon " .. currencyId)
	end
	for _, egg in EggConfig.Eggs do
		assert(assets.Eggs:FindFirstChild(egg.Model), "egg model " .. egg.Model)
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	for _, name in { "CollectCoin", "CurrencyChanged", "InventoryChanged", "MultipliersChanged", "CoinsSpawned", "CoinsRemoved", "CoinCollected", "Notify", "Announcement", "SettingsChanged" } do
		local remote = remotes:FindFirstChild(name)
		assert(remote and remote.ClassName == "RemoteEvent", "RemoteEvent " .. name)
	end
	for _, name in { "GetData", "HatchEgg", "PetAction", "UpdateSetting" } do
		local remote = remotes:FindFirstChild(name)
		assert(remote and remote.ClassName == "RemoteFunction", "RemoteFunction " .. name)
	end
end)

test("every model has a PrimaryPart", function()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	for _, folderName in { "Coins", "Eggs", "Pets" } do
		for _, model in assets:FindFirstChild(folderName):GetChildren() do
			assert(model.PrimaryPart, folderName .. "/" .. model.Name .. " has no PrimaryPart")
		end
	end
	for _, stand in game:GetService("Workspace"):FindFirstChild("EggStands"):GetChildren() do
		assert(stand.PrimaryPart, "stand " .. stand.Name)
		assert(stand:HasTag("EggStand"), "stand tag " .. stand.Name)
		assert(EggConfig.Eggs[stand:GetAttribute("EggId")], "stand EggId " .. stand.Name)
	end
end)

print("== Szanse ==")

test("egg chance tables sum to 100%", function()
	for eggId in EggConfig.Eggs do
		local total = 0
		for _, entry in ChanceCalculator.GetChances(eggId) do
			total += entry.Chance
		end
		expectNear(total, 100, 1e-9, eggId)
	end
end)

test("per-pet chance equals the rarity chance (one pet per rarity)", function()
	for eggId, egg in EggConfig.Eggs do
		for _, petId in egg.Pets do
			local rarity = RarityConfig.Rarities[PetConfig.Pets[petId].Rarity]
			expectNear(ChanceCalculator.GetPetChance(eggId, petId), rarity.Chance, 1e-9, petId)
		end
	end
end)

test("rolling 400k eggs follows the configured distribution", function()
	local rng = ModuleRunner.Random.new(12345)
	local counts = {}
	local rolls = 400000
	for _ = 1, rolls do
		local petId = ChanceCalculator.Roll("GoldenEgg", rng)
		counts[petId] = (counts[petId] or 0) + 1
	end
	for _, entry in ChanceCalculator.GetChances("GoldenEgg") do
		local observed = (counts[entry.PetId] or 0) / rolls * 100
		-- tolerancja ~5 odchyleń standardowych
		local sigma = math.sqrt(entry.Chance / 100 * (1 - entry.Chance / 100) / rolls) * 100
		expectNear(observed, entry.Chance, math.max(5 * sigma, 0.02), entry.PetId)
	end
end)

test("weights split a rarity between several pets", function()
	EggConfig.Eggs.TestEgg = {
		Id = "TestEgg",
		DisplayName = "Test",
		Currency = "Gold",
		Price = 1,
		Order = 99,
		Model = "GoldenEgg",
		Pets = { "GoldenPup", "AquaPenguin", "HoneyCat" },
		Weights = { GoldenPup = 3, AquaPenguin = 1 },
	}
	ChanceCalculator.ClearCache()
	-- Common (45) i Uncommon (25) -> normalizacja do 100: Common = 64.2857%, Uncommon = 35.714%
	local common = 45 / 70 * 100
	expectNear(ChanceCalculator.GetPetChance("TestEgg", "GoldenPup"), common * 0.75, 1e-9, "GoldenPup")
	expectNear(ChanceCalculator.GetPetChance("TestEgg", "AquaPenguin"), common * 0.25, 1e-9, "AquaPenguin")
	expectNear(ChanceCalculator.GetPetChance("TestEgg", "HoneyCat"), 25 / 70 * 100, 1e-9, "HoneyCat")
	EggConfig.Eggs.TestEgg = nil
	ChanceCalculator.ClearCache()
end)

print("== Mnożniki ==")

test("additive pet multiplier stacking", function()
	-- 1 + (1.10 - 1) + (2.00 - 1) = 2.10
	expectNear(MultiplierMath.PetMultiplier({ "GoldenPup", "BlazeFox" }), 2.1, 1e-9, "pets")
	expectNear(MultiplierMath.PetMultiplier({}), 1, 1e-9, "no pets")
	expectNear(MultiplierMath.Total("Gold", 2.1, 2, 1), 4.2, 1e-9, "total")
end)

test("multiplicative stacking option", function()
	MultiplierConfig.PetStacking = "Multiplicative"
	expectNear(MultiplierMath.PetMultiplier({ "GoldenPup", "BlazeFox" }), 2.2, 1e-9, "pets")
	MultiplierConfig.PetStacking = "Additive"
end)

test("invalid multipliers are sanitized", function()
	expectNear(MultiplierMath.Total("Gold", 0 / 0, 1, 1), 1, 1e-9, "NaN")
	expectNear(MultiplierMath.Total("Gold", 1, math.huge, 1), 1, 1e-9, "inf")
	expectNear(MultiplierMath.Total("Gold", 1e9, 1e9, 1), MultiplierConfig.MaxTotal, 1e-9, "cap")
end)

print("== Ekwipunek ==")

local function newData()
	return DataTemplate.CreateDefault()
end

test("add, lock, delete", function()
	local data = newData()
	local uid = PetInventory.Add(data, "GoldenPup", 1)
	expectEqual(uid, "P1", "first uid")
	expectEqual(PetInventory.Count(data), 1, "count")
	assert(PetInventory.SetLocked(data, uid, true))
	local ok, err = PetInventory.Delete(data, uid)
	assert(not ok and err == "PetLocked", "locked pet must not be deleted")
	PetInventory.SetLocked(data, uid, false)
	assert(PetInventory.Delete(data, uid))
	expectEqual(PetInventory.Count(data), 0, "count after delete")
	local again, againErr = PetInventory.Delete(data, uid)
	assert(not again and againErr == "PetNotFound", "double delete must fail")
end)

test("equip respects the limit and equip best picks the strongest pets", function()
	local data = newData()
	local ids = { "GoldenPup", "PrismSeraph", "HoneyCat", "BlazeFox", "AquaPenguin", "CosmicCat" }
	local uids = {}
	for index, petId in ids do
		uids[index] = PetInventory.Add(data, petId, index)
	end
	for index = 1, 4 do
		assert(PetInventory.Equip(data, uids[index], 4))
	end
	local ok, err = PetInventory.Equip(data, uids[5], 4)
	assert(not ok and err == "EquipLimit", "5th equip must fail")
	expectEqual(PetInventory.EquippedCount(data), 4, "equipped")

	PetInventory.EquipBest(data, 4)
	local equipped = {}
	for _, entry in PetInventory.GetEquipped(data) do
		equipped[entry.Id] = true
	end
	-- najlepsze: PrismSeraph 25, CosmicCat 6, BlazeFox 2, AquaPenguin 1.5
	assert(equipped.PrismSeraph and equipped.CosmicCat and equipped.BlazeFox and equipped.AquaPenguin, "equip best")
	assert(not equipped.GoldenPup and not equipped.HoneyCat, "weaker pets unequipped")
	expectEqual(PetInventory.UnequipAll(data), 4, "unequip all")
end)

test("client list is sorted by uid and skips unknown pets", function()
	local data = newData()
	for index = 1, 12 do
		PetInventory.Add(data, "GoldenPup", index)
	end
	data.Pets.P99 = { Id = "RemovedPet", Locked = false, Equipped = false, Time = 0 }
	local list = PetInventory.ToClientList(data)
	expectEqual(#list, 12, "unknown pet hidden")
	expectEqual(list[1].Uid, "P1", "first")
	expectEqual(list[10].Uid, "P10", "numeric order")
	assert(PetInventory.HasSpace(data, 47, 60) and not PetInventory.HasSpace(data, 48, 60), "capacity counts all pets")
end)

print("== Dane ==")

test("default profile has every currency and rarity setting", function()
	local data = newData()
	for _, currencyId in CurrencyConfig.Order do
		expectEqual(data.Currencies[currencyId], 0, currencyId)
	end
	for _, rarityId in RarityConfig.Order do
		expectEqual(data.Settings.AutoDelete[rarityId], false, rarityId)
	end
	expectEqual(data.Version, DataTemplate.Version, "version")
end)

test("reconcile repairs corrupted and malicious data", function()
	local stored = {
		Version = 0,
		Currencies = { Gold = "999", Turquoise = -50, Rainbow = 0 / 0, Fake = 100 },
		Pets = {
			P3 = { Id = "GoldenPup", Locked = true, Equipped = true, Time = 10 },
			P7 = { Id = "BlazeFox", Equipped = true },
			P8 = { Id = "HoneyCat", Equipped = true },
			P9 = { Id = "SunnyChick", Equipped = true },
			P10 = { Id = "AmberBear", Equipped = true },
			bad = { Id = "GoldenPup" },
			P11 = "not a table",
			P12 = { Id = "DeletedFromConfig", Equipped = true },
		},
		NextPetUid = 2,
		Settings = { SkipAnimation = true, AutoDelete = { Common = true, Exclusive = true, Secret = true } },
		Stats = { EggsOpened = 5, CoinsCollected = -3 },
	}
	local data, isNew = DataTemplate.Reconcile(stored)
	expectEqual(isNew, false, "isNew")
	expectEqual(data.Currencies.Gold, 0, "string currency rejected")
	expectEqual(data.Currencies.Turquoise, 0, "negative clamped")
	expectEqual(data.Currencies.Rainbow, 0, "NaN rejected")
	expectEqual(data.Currencies.Fake, nil, "unknown currency dropped")
	expectEqual(data.Pets.bad, nil, "invalid uid dropped")
	expectEqual(data.Pets.P11, nil, "invalid pet dropped")
	assert(data.Pets.P12 and data.Pets.P12.Equipped == false, "unknown pet kept but unequipped")
	expectEqual(data.NextPetUid, 13, "next uid after highest")
	expectEqual(PetInventory.EquippedCount(data), 4, "equip limit enforced")
	expectEqual(data.Settings.SkipAnimation, true, "skip")
	expectEqual(data.Settings.AutoDelete.Common, true, "auto delete common")
	expectEqual(data.Settings.AutoDelete.Secret, false, "secret protected")
	expectEqual(data.Settings.AutoDelete.Exclusive, false, "exclusive protected")
	expectEqual(data.Stats.EggsOpened, 5, "stats")
	expectEqual(data.Stats.CoinsCollected, 0, "negative stat")
end)

test("save payload round-trips and carries the session lock", function()
	local data = newData()
	data.Currencies.Gold = 1234
	PetInventory.Add(data, "GoldenPup", 1)
	local payload = DataTemplate.ForSave(data, { Id = "job-1", Time = 100 })
	expectEqual(payload.SessionLock.Id, "job-1", "lock id")
	local restored = DataTemplate.Reconcile(payload)
	expectEqual(restored.Currencies.Gold, 1234, "gold")
	expectEqual(restored.Pets.P1.Id, "GoldenPup", "pet")
	expectEqual(DataTemplate.ForSave(data, nil).SessionLock, nil, "released lock")
end)

print("== Bezpieczeństwo ==")

test("rate limiter allows bursts then throttles", function()
	local now = 0
	RateLimiter.Clock = function()
		return now
	end
	local limiter = RateLimiter.new(2, 3)
	assert(limiter:Check("p") and limiter:Check("p") and limiter:Check("p"), "burst")
	assert(not limiter:Check("p"), "throttled")
	now += 0.5
	assert(limiter:Check("p"), "refilled one token")
	assert(not limiter:Check("p"), "throttled again")
	RateLimiter.RemovePlayer("p")
	assert(limiter:Check("p"), "reset after removal")
	RateLimiter.Clock = os.clock
end)

test("validation rejects hostile arguments", function()
	assert(Validation.IsPetUid("P12"))
	assert(not Validation.IsPetUid("P"), "empty number")
	assert(not Validation.IsPetUid("p12"), "lowercase")
	assert(not Validation.IsPetUid(string.rep("P1", 100)), "too long")
	assert(not Validation.IsPetUid(12), "number")
	assert(Validation.IsInteger(5) and not Validation.IsInteger(5.5) and not Validation.IsInteger(0 / 0) and not Validation.IsInteger(math.huge))
	assert(not Validation.IsFiniteNumber("5"))
end)

print("== Formatowanie ==")

test("number formatting", function()
	expectEqual(Format.Abbreviate(999), "999")
	expectEqual(Format.Abbreviate(1000), "1K")
	expectEqual(Format.Abbreviate(1500), "1.5K")
	expectEqual(Format.Abbreviate(12345), "12.3K")
	expectEqual(Format.Abbreviate(999999), "999K")
	expectEqual(Format.Abbreviate(2500000), "2.5M")
	expectEqual(Format.Abbreviate(1e15), "1Qa")
	expectEqual(Format.Commas(1234567), "1,234,567")
	expectEqual(Format.Commas(500), "500")
	expectEqual(Format.Currency(10000), "10,000")
	expectEqual(Format.Currency(250000), "250K")
	expectEqual(Format.Chance(45), "45%")
	expectEqual(Format.Chance(0.9), "0.9%")
	expectEqual(Format.Chance(0.1), "0.1%")
	expectEqual(Format.Chance(4), "4%")
	expectEqual(Format.Chance(0.001), "1/100,000")
	expectEqual(Format.Multiplier(1.1), "x1.1")
	expectEqual(Format.Multiplier(25), "x25")
	expectEqual(Format.Multiplier(2.75), "x2.75")
end)

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end

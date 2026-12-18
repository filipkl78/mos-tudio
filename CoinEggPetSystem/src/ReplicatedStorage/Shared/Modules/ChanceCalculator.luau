--!strict
--[[
	ChanceCalculator
	Explorer: ReplicatedStorage > Shared > Modules > ChanceCalculator

	Jedno źródło prawdy dla szans w jajkach:
	- serwer używa Roll() do losowania (EggService),
	- klient używa GetChances() do wyświetlania szans w GUI i na billboardach.

	Algorytm:
	1. Pety jajka grupowane są po rzadkości.
	2. Każda obecna rzadkość dostaje swoją szansę z RarityConfig. Jeżeli w jajku brakuje
	   jakiejś rzadkości, szanse są normalizowane tak, aby suma wynosiła 100%.
	3. Szansa rzadkości jest dzielona między pety tej rzadkości według EggConfig.Weights (domyślnie po równo).
]]

local Config = script.Parent.Parent:WaitForChild("Config")
local EggConfig = require(Config:WaitForChild("EggConfig"))
local PetConfig = require(Config:WaitForChild("PetConfig"))
local RarityConfig = require(Config:WaitForChild("RarityConfig"))

export type PetChance = {
	PetId: string,
	Rarity: string,
	Chance: number, -- w procentach (0-100)
}

local ChanceCalculator = {}

local cache: { [string]: { PetChance } } = {}

local function buildChances(eggId: string): { PetChance }
	local egg = EggConfig.Get(eggId)
	if not egg then
		return {}
	end

	local weights = egg.Weights or {}
	local rarityWeightSum: { [string]: number } = {}
	local validPets: { string } = {}

	for _, petId in egg.Pets do
		local pet = PetConfig.Get(petId)
		if pet and RarityConfig.IsValid(pet.Rarity) then
			local weight = weights[petId] or 1
			if weight > 0 then
				rarityWeightSum[pet.Rarity] = (rarityWeightSum[pet.Rarity] or 0) + weight
				table.insert(validPets, petId)
			end
		else
			warn(`[ChanceCalculator] Egg "{eggId}" references unknown pet or rarity: {petId}`)
		end
	end

	local totalRarityChance = 0
	for rarityId in rarityWeightSum do
		local rarity = RarityConfig.Get(rarityId)
		if rarity then
			totalRarityChance += rarity.Chance
		end
	end
	if totalRarityChance <= 0 then
		return {}
	end

	local result: { PetChance } = {}
	for _, petId in validPets do
		local pet = PetConfig.Get(petId) :: PetConfig.PetDefinition
		local rarity = RarityConfig.Get(pet.Rarity) :: RarityConfig.RarityDefinition
		local weight = weights[petId] or 1
		local chance = rarity.Chance / totalRarityChance * 100 * (weight / rarityWeightSum[pet.Rarity])
		table.insert(result, { PetId = petId, Rarity = pet.Rarity, Chance = chance })
	end

	-- od najczęstszych do najrzadszych (stabilnie wg kolejności w EggConfig)
	local order: { [string]: number } = {}
	for index, petId in egg.Pets do
		order[petId] = index
	end
	table.sort(result, function(a, b)
		local ra, rb = RarityConfig.GetOrder(a.Rarity), RarityConfig.GetOrder(b.Rarity)
		if ra ~= rb then
			return ra < rb
		end
		return order[a.PetId] < order[b.PetId]
	end)

	return result
end

-- Zwraca listę szans (kopii nie trzeba modyfikować - traktuj jako tylko do odczytu).
function ChanceCalculator.GetChances(eggId: string): { PetChance }
	local cached = cache[eggId]
	if cached then
		return cached
	end
	local chances = buildChances(eggId)
	cache[eggId] = chances
	return chances
end

function ChanceCalculator.GetPetChance(eggId: string, petId: string): number
	for _, entry in ChanceCalculator.GetChances(eggId) do
		if entry.PetId == petId then
			return entry.Chance
		end
	end
	return 0
end

-- Losowanie peta (używane przez serwer). rng: obiekt Random.
function ChanceCalculator.Roll(eggId: string, rng: Random): string?
	local chances = ChanceCalculator.GetChances(eggId)
	local count = #chances
	if count == 0 then
		return nil
	end
	local total = 0
	for _, entry in chances do
		total += entry.Chance
	end
	local roll = rng:NextNumber() * total
	local accumulated = 0
	for _, entry in chances do
		accumulated += entry.Chance
		if roll < accumulated then
			return entry.PetId
		end
	end
	return chances[count].PetId
end

-- Czyści cache (np. po zmianie konfiguracji w trakcie testów).
function ChanceCalculator.ClearCache()
	table.clear(cache)
end

return ChanceCalculator

--!strict
--[[
	EggConfig
	Explorer: ReplicatedStorage > Shared > Config > EggConfig

	Definicje jajek. Klucz = Id jajka (atrybut "EggId" na modelu stojaka w Workspace > EggStands).
	Price    - cena JEDNEGO jajka w walucie Currency (Hatch x3 kosztuje 3 * Price, x8 = 8 * Price).
	Pets     - lista petów w jajku. Szanse wynikają z RarityConfig (Chance rzadkości),
	           a opcjonalne Weights rozdzielają szansę między pety tej samej rzadkości.
	Model    - nazwa modelu jajka w ReplicatedStorage > Assets > Eggs.

	Gamepasses - Id gamepassów wymaganych do Hatch x3 / x8 / Auto Hatch (0 = funkcja darmowa).
]]

export type EggDefinition = {
	Id: string,
	DisplayName: string,
	Currency: string,
	Price: number,
	Order: number,
	Model: string,
	Pets: { string },
	Weights: { [string]: number }?,
}

local EggConfig = {}

-- Dozwolone ilości otwierania jednocześnie (serwer odrzuca inne wartości).
EggConfig.HatchCounts = { 1, 3, 8 }

EggConfig.Gamepasses = {
	[3] = 0, -- Hatch x3
	[8] = 0, -- Hatch x8
	Auto = 0, -- Auto Hatch
}

-- Odległość (w studach), z której klient pokazuje panel jajka.
EggConfig.InteractDistance = 13
-- Maksymalna odległość weryfikowana przez serwer (z zapasem na opóźnienia sieci).
EggConfig.ServerMaxDistance = 26
-- Czy serwer wymaga, aby gracz stał przy stojaku jajka (zalecane: true).
EggConfig.RequireProximity = true
-- Minimalny odstęp między otwarciami jajek po stronie serwera (sekundy).
EggConfig.HatchCooldown = 0.45
-- Auto Hatch wybiera największą dostępną ilość z tej listy (którą gracz może opłacić).
EggConfig.AutoHatchCounts = { 8, 3, 1 }

EggConfig.Eggs = {
	GoldenEgg = {
		Id = "GoldenEgg",
		DisplayName = "Golden Egg",
		Currency = "Gold",
		Price = 500,
		Order = 1,
		Model = "GoldenEgg",
		Pets = { "GoldenPup", "HoneyCat", "SunnyChick", "AmberBear", "BlazeFox", "GildedDragon", "RoyalUnicorn", "CrownPhoenix" },
	} :: EggDefinition,

	TurquoiseEgg = {
		Id = "TurquoiseEgg",
		DisplayName = "Turquoise Egg",
		Currency = "Turquoise",
		Price = 2500,
		Order = 2,
		Model = "TurquoiseEgg",
		Pets = { "AquaPenguin", "LagoonBunny", "CrystalSlime", "FrostCat", "GlacierBear", "TidalDragon", "AbyssAngel", "AuroraPhoenix" },
	} :: EggDefinition,

	RainbowEgg = {
		Id = "RainbowEgg",
		DisplayName = "Rainbow Egg",
		Currency = "Rainbow",
		Price = 10000,
		Order = 3,
		Model = "RainbowEgg",
		Pets = { "PrismSlime", "CandyBunny", "NeonFox", "SpectrumPup", "CosmicCat", "RainbowDragon", "CelestialUnicorn", "PrismSeraph" },
	} :: EggDefinition,
} :: { [string]: EggDefinition }

function EggConfig.Get(eggId: string): EggDefinition?
	return EggConfig.Eggs[eggId]
end

function EggConfig.IsValid(eggId: any): boolean
	return type(eggId) == "string" and EggConfig.Eggs[eggId] ~= nil
end

function EggConfig.IsValidCount(count: any): boolean
	if type(count) ~= "number" then
		return false
	end
	for _, allowed in EggConfig.HatchCounts do
		if allowed == count then
			return true
		end
	end
	return false
end

return EggConfig

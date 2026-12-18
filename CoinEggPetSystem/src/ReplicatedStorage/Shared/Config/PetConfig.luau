--!strict
--[[
	PetConfig
	Explorer: ReplicatedStorage > Shared > Config > PetConfig

	Definicje petów. Klucz = Id peta zapisywany w DataStore (NIE zmieniaj po publikacji).
	Model     - nazwa modelu w ReplicatedStorage > Assets > Pets (możesz podmienić na własny model/mesh,
	            wystarczy zachować nazwę i ustawić PrimaryPart; przód modelu = oś -Z / LookVector).
	Multiplier - mnożnik zarobków peta (x1.10 = +10%). Sposób łączenia mnożników: MultiplierConfig.PetStacking.
	Flying    - pet lata (wyższe unoszenie, brak podskoków przy chodzeniu).
	Egg       - jajko, z którego pochodzi pet (informacyjnie w GUI).
]]

export type PetDefinition = {
	DisplayName: string,
	Rarity: string,
	Multiplier: number,
	Egg: string,
	Model: string,
	Flying: boolean,
}

local PetConfig = {}

-- Limity ekwipunku.
PetConfig.MaxEquipped = 4
PetConfig.MaxInventory = 60

PetConfig.Pets = {
	-- ===== GOLDEN EGG =====
	GoldenPup = { DisplayName = "Golden Pup", Rarity = "Common", Multiplier = 1.10, Egg = "GoldenEgg", Model = "GoldenPup", Flying = false },
	HoneyCat = { DisplayName = "Honey Cat", Rarity = "Uncommon", Multiplier = 1.20, Egg = "GoldenEgg", Model = "HoneyCat", Flying = false },
	SunnyChick = { DisplayName = "Sunny Chick", Rarity = "Rare", Multiplier = 1.35, Egg = "GoldenEgg", Model = "SunnyChick", Flying = false },
	AmberBear = { DisplayName = "Amber Bear", Rarity = "Epic", Multiplier = 1.60, Egg = "GoldenEgg", Model = "AmberBear", Flying = false },
	BlazeFox = { DisplayName = "Blaze Fox", Rarity = "Legendary", Multiplier = 2.00, Egg = "GoldenEgg", Model = "BlazeFox", Flying = false },
	GildedDragon = { DisplayName = "Gilded Dragon", Rarity = "Mythical", Multiplier = 2.75, Egg = "GoldenEgg", Model = "GildedDragon", Flying = true },
	RoyalUnicorn = { DisplayName = "Royal Unicorn", Rarity = "Secret", Multiplier = 4.00, Egg = "GoldenEgg", Model = "RoyalUnicorn", Flying = false },
	CrownPhoenix = { DisplayName = "Crown Phoenix", Rarity = "Exclusive", Multiplier = 6.00, Egg = "GoldenEgg", Model = "CrownPhoenix", Flying = true },

	-- ===== TURQUOISE EGG =====
	AquaPenguin = { DisplayName = "Aqua Penguin", Rarity = "Common", Multiplier = 1.50, Egg = "TurquoiseEgg", Model = "AquaPenguin", Flying = false },
	LagoonBunny = { DisplayName = "Lagoon Bunny", Rarity = "Uncommon", Multiplier = 1.75, Egg = "TurquoiseEgg", Model = "LagoonBunny", Flying = false },
	CrystalSlime = { DisplayName = "Crystal Slime", Rarity = "Rare", Multiplier = 2.10, Egg = "TurquoiseEgg", Model = "CrystalSlime", Flying = false },
	FrostCat = { DisplayName = "Frost Cat", Rarity = "Epic", Multiplier = 2.60, Egg = "TurquoiseEgg", Model = "FrostCat", Flying = false },
	GlacierBear = { DisplayName = "Glacier Bear", Rarity = "Legendary", Multiplier = 3.30, Egg = "TurquoiseEgg", Model = "GlacierBear", Flying = false },
	TidalDragon = { DisplayName = "Tidal Dragon", Rarity = "Mythical", Multiplier = 4.50, Egg = "TurquoiseEgg", Model = "TidalDragon", Flying = true },
	AbyssAngel = { DisplayName = "Abyss Angel", Rarity = "Secret", Multiplier = 6.50, Egg = "TurquoiseEgg", Model = "AbyssAngel", Flying = true },
	AuroraPhoenix = { DisplayName = "Aurora Phoenix", Rarity = "Exclusive", Multiplier = 10.00, Egg = "TurquoiseEgg", Model = "AuroraPhoenix", Flying = true },

	-- ===== RAINBOW EGG =====
	PrismSlime = { DisplayName = "Prism Slime", Rarity = "Common", Multiplier = 2.50, Egg = "RainbowEgg", Model = "PrismSlime", Flying = false },
	CandyBunny = { DisplayName = "Candy Bunny", Rarity = "Uncommon", Multiplier = 3.00, Egg = "RainbowEgg", Model = "CandyBunny", Flying = false },
	NeonFox = { DisplayName = "Neon Fox", Rarity = "Rare", Multiplier = 3.75, Egg = "RainbowEgg", Model = "NeonFox", Flying = false },
	SpectrumPup = { DisplayName = "Spectrum Pup", Rarity = "Epic", Multiplier = 4.75, Egg = "RainbowEgg", Model = "SpectrumPup", Flying = false },
	CosmicCat = { DisplayName = "Cosmic Cat", Rarity = "Legendary", Multiplier = 6.00, Egg = "RainbowEgg", Model = "CosmicCat", Flying = false },
	RainbowDragon = { DisplayName = "Rainbow Dragon", Rarity = "Mythical", Multiplier = 8.50, Egg = "RainbowEgg", Model = "RainbowDragon", Flying = true },
	CelestialUnicorn = { DisplayName = "Celestial Unicorn", Rarity = "Secret", Multiplier = 13.00, Egg = "RainbowEgg", Model = "CelestialUnicorn", Flying = true },
	PrismSeraph = { DisplayName = "Prism Seraph", Rarity = "Exclusive", Multiplier = 25.00, Egg = "RainbowEgg", Model = "PrismSeraph", Flying = true },
} :: { [string]: PetDefinition }

function PetConfig.Get(petId: string): PetDefinition?
	return PetConfig.Pets[petId]
end

function PetConfig.IsValid(petId: any): boolean
	return type(petId) == "string" and PetConfig.Pets[petId] ~= nil
end

return PetConfig

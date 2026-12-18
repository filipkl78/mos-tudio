--!strict
--[[
	RarityConfig
	Explorer: ReplicatedStorage > Shared > Config > RarityConfig

	Poziomy rzadkości petów. Chance = szansa (w %) na wylosowanie rzadkości z jajka.
	Suma wszystkich szans = 100. Jeżeli jajko zawiera kilka petów tej samej rzadkości,
	szansa rzadkości jest dzielona między nie (patrz Shared > Modules > ChanceCalculator).

	CanAutoDelete - czy gracz może włączyć Auto Delete dla tej rzadkości (Secret/Exclusive są chronione).
	Celebrate     - duży baner + fanfara u gracza, który wylosował peta.
	Announce      - ogłoszenie dla wszystkich graczy na serwerze.
	Scale         - skala modelu peta w świecie (rzadsze pety są większe).
]]

export type RarityDefinition = {
	Id: string,
	DisplayName: string,
	Order: number,
	Chance: number,
	Color: Color3,
	StrokeColor: Color3,
	Gradient: ColorSequence,
	Animated: boolean,
	CanAutoDelete: boolean,
	Celebrate: boolean,
	Announce: boolean,
	Scale: number,
}

local RarityConfig = {}

RarityConfig.Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythical", "Secret", "Exclusive" }

local DARK_STROKE = Color3.fromRGB(18, 18, 34)

local function gradient(top: Color3, bottom: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, top),
		ColorSequenceKeypoint.new(1, bottom),
	})
end

RarityConfig.Rarities = {
	Common = {
		Id = "Common",
		DisplayName = "Common",
		Order = 1,
		Chance = 45,
		Color = Color3.fromRGB(196, 204, 216),
		StrokeColor = DARK_STROKE,
		Gradient = gradient(Color3.fromRGB(236, 240, 246), Color3.fromRGB(146, 156, 172)),
		Animated = false,
		CanAutoDelete = true,
		Celebrate = false,
		Announce = false,
		Scale = 1,
	} :: RarityDefinition,
	Uncommon = {
		Id = "Uncommon",
		DisplayName = "Uncommon",
		Order = 2,
		Chance = 25,
		Color = Color3.fromRGB(92, 226, 107),
		StrokeColor = DARK_STROKE,
		Gradient = gradient(Color3.fromRGB(176, 255, 176), Color3.fromRGB(34, 178, 72)),
		Animated = false,
		CanAutoDelete = true,
		Celebrate = false,
		Announce = false,
		Scale = 1,
	} :: RarityDefinition,
	Rare = {
		Id = "Rare",
		DisplayName = "Rare",
		Order = 3,
		Chance = 15,
		Color = Color3.fromRGB(64, 170, 255),
		StrokeColor = DARK_STROKE,
		Gradient = gradient(Color3.fromRGB(156, 218, 255), Color3.fromRGB(28, 104, 255)),
		Animated = false,
		CanAutoDelete = true,
		Celebrate = false,
		Announce = false,
		Scale = 1.05,
	} :: RarityDefinition,
	Epic = {
		Id = "Epic",
		DisplayName = "Epic",
		Order = 4,
		Chance = 8,
		Color = Color3.fromRGB(186, 92, 255),
		StrokeColor = DARK_STROKE,
		Gradient = gradient(Color3.fromRGB(230, 168, 255), Color3.fromRGB(118, 38, 255)),
		Animated = false,
		CanAutoDelete = true,
		Celebrate = false,
		Announce = false,
		Scale = 1.1,
	} :: RarityDefinition,
	Legendary = {
		Id = "Legendary",
		DisplayName = "Legendary",
		Order = 5,
		Chance = 4,
		Color = Color3.fromRGB(255, 184, 40),
		StrokeColor = DARK_STROKE,
		Gradient = gradient(Color3.fromRGB(255, 238, 120), Color3.fromRGB(255, 118, 18)),
		Animated = false,
		CanAutoDelete = true,
		Celebrate = true,
		Announce = false,
		Scale = 1.15,
	} :: RarityDefinition,
	Mythical = {
		Id = "Mythical",
		DisplayName = "Mythical",
		Order = 6,
		Chance = 2,
		Color = Color3.fromRGB(255, 64, 136),
		StrokeColor = DARK_STROKE,
		Gradient = gradient(Color3.fromRGB(255, 156, 198), Color3.fromRGB(204, 14, 92)),
		Animated = false,
		CanAutoDelete = true,
		Celebrate = true,
		Announce = false,
		Scale = 1.2,
	} :: RarityDefinition,
	Secret = {
		Id = "Secret",
		DisplayName = "Secret",
		Order = 7,
		Chance = 0.9,
		Color = Color3.fromRGB(34, 34, 42),
		StrokeColor = Color3.fromRGB(255, 255, 255),
		Gradient = gradient(Color3.fromRGB(96, 96, 108), Color3.fromRGB(8, 8, 12)),
		Animated = false,
		CanAutoDelete = false,
		Celebrate = true,
		Announce = true,
		Scale = 1.3,
	} :: RarityDefinition,
	Exclusive = {
		Id = "Exclusive",
		DisplayName = "Exclusive",
		Order = 8,
		Chance = 0.1,
		Color = Color3.fromRGB(255, 92, 214),
		StrokeColor = DARK_STROKE,
		Gradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 79, 216)),
			ColorSequenceKeypoint.new(0.2, Color3.fromRGB(150, 92, 255)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(63, 169, 255)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(61, 255, 154)),
			ColorSequenceKeypoint.new(0.8, Color3.fromRGB(255, 225, 77)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 123, 61)),
		}),
		Animated = true,
		CanAutoDelete = false,
		Celebrate = true,
		Announce = true,
		Scale = 1.4,
	} :: RarityDefinition,
}

function RarityConfig.Get(rarityId: string): RarityDefinition?
	return (RarityConfig.Rarities :: any)[rarityId]
end

function RarityConfig.IsValid(rarityId: any): boolean
	return type(rarityId) == "string" and (RarityConfig.Rarities :: any)[rarityId] ~= nil
end

function RarityConfig.GetOrder(rarityId: string): number
	local rarity = RarityConfig.Get(rarityId)
	return if rarity then rarity.Order else 0
end

return RarityConfig

--!strict
--[[
	CurrencyConfig
	Explorer: ReplicatedStorage > Shared > Config > CurrencyConfig

	Definicje trzech walut gry. Klucz (Id) jest używany w kodzie, w RemoteEventach
	i w DataStore - po publikacji gry NIE zmieniaj kluczy (zmieniaj tylko DisplayName).

	Wartość monety = losowa wartość z CoinValue (Min..Max)
	               * ValueMultiplier wylosowanego rozmiaru (CoinTiers)
	               * mnożnik strefy (atrybut "ValueMultiplier" na części CoinZone, opcjonalnie)
	Przy zebraniu serwer mnoży wynik przez mnożniki gracza (pety, gamepassy, event) - patrz MultiplierConfig.
]]

export type CurrencyDefinition = {
	Id: string,
	DisplayName: string,
	ShortName: string,
	Order: number,
	Color: Color3, -- kolor główny (tekst, poświata)
	LightColor: Color3, -- jasny odcień (refleksy)
	DarkColor: Color3, -- ciemny odcień (obrys, cień)
	Gradient: ColorSequence, -- gradient ikon / przycisków
	Animated: boolean, -- true = tęczowe, animowane gradienty i kolory
	StartingAmount: number,
	MaxAmount: number,
	SpawnWeight: number, -- waga losowania typu monety przy spawnie
	CoinValue: { Min: number, Max: number },
	CoinModel: string, -- nazwa modelu w ReplicatedStorage > Assets > Coins
}

export type CoinTier = {
	Id: string,
	Weight: number,
	ValueMultiplier: number,
	Scale: number, -- skala modelu 3D monety
}

local CurrencyConfig = {}

-- Kolejność wyświetlania (HUD, leaderstats).
CurrencyConfig.Order = { "Gold", "Turquoise", "Rainbow" }

CurrencyConfig.Currencies = {
	Gold = {
		Id = "Gold",
		DisplayName = "Golden Coins",
		ShortName = "Gold",
		Order = 1,
		Color = Color3.fromRGB(255, 196, 46),
		LightColor = Color3.fromRGB(255, 241, 168),
		DarkColor = Color3.fromRGB(176, 96, 0),
		Gradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 186)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 200, 40)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 128, 0)),
		}),
		Animated = false,
		StartingAmount = 0,
		MaxAmount = 1e15,
		SpawnWeight = 72,
		CoinValue = { Min = 8, Max = 14 },
		CoinModel = "GoldCoin",
	} :: CurrencyDefinition,

	Turquoise = {
		Id = "Turquoise",
		DisplayName = "Turquoise Coins",
		ShortName = "Turquoise",
		Order = 2,
		Color = Color3.fromRGB(52, 236, 226),
		LightColor = Color3.fromRGB(200, 255, 252),
		DarkColor = Color3.fromRGB(0, 120, 140),
		Gradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(214, 255, 252)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(46, 230, 224)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 150, 178)),
		}),
		Animated = false,
		StartingAmount = 0,
		MaxAmount = 1e15,
		SpawnWeight = 21,
		CoinValue = { Min = 20, Max = 35 },
		CoinModel = "TurquoiseCoin",
	} :: CurrencyDefinition,

	Rainbow = {
		Id = "Rainbow",
		DisplayName = "Rainbow Coins",
		ShortName = "Rainbow",
		Order = 3,
		Color = Color3.fromRGB(214, 110, 255),
		LightColor = Color3.fromRGB(255, 214, 250),
		DarkColor = Color3.fromRGB(92, 40, 170),
		Gradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 79, 216)),
			ColorSequenceKeypoint.new(0.2, Color3.fromRGB(150, 92, 255)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(63, 169, 255)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(61, 255, 154)),
			ColorSequenceKeypoint.new(0.8, Color3.fromRGB(255, 225, 77)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 123, 61)),
		}),
		Animated = true,
		StartingAmount = 0,
		MaxAmount = 1e15,
		SpawnWeight = 7,
		CoinValue = { Min = 60, Max = 100 },
		CoinModel = "RainbowCoin",
	} :: CurrencyDefinition,
}

-- Rozmiary monet: im większa moneta, tym rzadsza i cenniejsza.
CurrencyConfig.CoinTiers = {
	{ Id = "Small", Weight = 80, ValueMultiplier = 1, Scale = 1 },
	{ Id = "Big", Weight = 17, ValueMultiplier = 4, Scale = 1.45 },
	{ Id = "Huge", Weight = 3, ValueMultiplier = 15, Scale = 2.1 },
} :: { CoinTier }

function CurrencyConfig.Get(currencyId: string): CurrencyDefinition?
	return (CurrencyConfig.Currencies :: any)[currencyId]
end

function CurrencyConfig.IsValid(currencyId: any): boolean
	return type(currencyId) == "string" and (CurrencyConfig.Currencies :: any)[currencyId] ~= nil
end

function CurrencyConfig.GetTier(tierId: string): CoinTier?
	for _, tier in CurrencyConfig.CoinTiers do
		if tier.Id == tierId then
			return tier
		end
	end
	return nil
end

return CurrencyConfig

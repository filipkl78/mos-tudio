--!strict
--[[
	MultiplierConfig
	Explorer: ReplicatedStorage > Shared > Config > MultiplierConfig

	Mnożnik zarobków przy zebraniu monety:
		Total = Global * Currency[waluta] * Pety * Gamepassy * Event
	Wynik jest przycinany do MaxTotal. Liczy go wyłącznie serwer (MultiplierService),
	klient dostaje gotowe wartości tylko do wyświetlenia.
]]

export type GamepassMultiplier = {
	Id: number, -- 0 = wyłączony
	Name: string,
	Multiplier: number,
	Currencies: { string }?, -- nil = wszystkie waluty
}

local MultiplierConfig = {}

-- "Additive":       1 + suma(mnożnik_peta - 1)   (x1.5 + x1.5 = x2.0) - stabilny balans (domyślnie)
-- "Multiplicative": iloczyn mnożników            (x1.5 * x1.5 = x2.25)
MultiplierConfig.PetStacking = "Additive"

-- Mnożnik bazowy wszystkich walut.
MultiplierConfig.Global = 1

-- Mnożniki per waluta.
MultiplierConfig.Currency = {
	Gold = 1,
	Turquoise = 1,
	Rainbow = 1,
} :: { [string]: number }

-- Event serwerowy (np. weekend x2). Można zmienić w trakcie gry: MultiplierService:SetEventMultiplier(2)
MultiplierConfig.Event = {
	Multiplier = 1,
	Name = "Coin Event",
}

-- Gamepassy zwiększające zarobki (Id = 0 -> nieaktywny). Przykład: { Id = 123456789, Name = "x2 Coins", Multiplier = 2 }
MultiplierConfig.Gamepasses = {
	{ Id = 0, Name = "x2 Coins", Multiplier = 2, Currencies = nil },
} :: { GamepassMultiplier }

-- Bezpiecznik: maksymalny łączny mnożnik.
MultiplierConfig.MaxTotal = 1e6

return MultiplierConfig

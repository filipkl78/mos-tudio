--!strict
--[[
	MultiplierMath
	Explorer: ReplicatedStorage > Shared > Modules > MultiplierMath

	Wspólne obliczenia mnożników (serwer liczy wartości wiążące, klient - podgląd w GUI).
]]

local Config = script.Parent.Parent:WaitForChild("Config")
local MultiplierConfig = require(Config:WaitForChild("MultiplierConfig"))
local PetConfig = require(Config:WaitForChild("PetConfig"))

local MultiplierMath = {}

local function sanitize(value: number?): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value < 0 then
		return 1
	end
	return value
end

-- Mnożnik ze wszystkich założonych petów (lista Id petów).
function MultiplierMath.PetMultiplier(petIds: { string }): number
	if MultiplierConfig.PetStacking == "Multiplicative" then
		local total = 1
		for _, petId in petIds do
			local pet = PetConfig.Get(petId)
			if pet then
				total *= sanitize(pet.Multiplier)
			end
		end
		return total
	end

	local bonus = 0
	for _, petId in petIds do
		local pet = PetConfig.Get(petId)
		if pet then
			bonus += sanitize(pet.Multiplier) - 1
		end
	end
	return math.max(1 + bonus, 0)
end

-- Łączny mnożnik dla waluty.
function MultiplierMath.Total(currencyId: string, petMultiplier: number, gamepassMultiplier: number, eventMultiplier: number): number
	local currencyMultiplier = sanitize(MultiplierConfig.Currency[currencyId] or 1)
	local total = sanitize(MultiplierConfig.Global)
		* currencyMultiplier
		* sanitize(petMultiplier)
		* sanitize(gamepassMultiplier)
		* sanitize(eventMultiplier)
	return math.clamp(total, 0, MultiplierConfig.MaxTotal)
end

return MultiplierMath

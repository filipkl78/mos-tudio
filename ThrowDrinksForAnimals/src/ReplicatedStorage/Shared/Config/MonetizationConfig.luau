--!nonstrict
-- MonetizationConfig: fair, optional purchases. Every core mechanic is free.
--
-- IMPORTANT: create the Game Passes / Developer Products on the Roblox website
-- (Creator Dashboard -> your experience -> Monetization) and paste their IDs below.
-- While an ID is 0:
--   * in Roblox Studio the purchase is SIMULATED (granted for free) so you can test it,
--   * in a live server the item is hidden from the shop.

local MonetizationConfig = {}

MonetizationConfig.GamePasses = {
	DoubleCash = { Id = 0, Name = "2x Cash", Icon = "💵", Price = 299, Desc = "Permanently double all cash income." },
	DoublePower = { Id = 0, Name = "2x Throw Power", Icon = "💪", Price = 249, Desc = "Permanently double Throw Power from training." },
	ExtraStorage = { Id = 0, Name = "Extra Animal Slots", Icon = "🏠", Price = 149, Desc = "+150 animal storage slots." },
	VIP = { Id = 0, Name = "VIP", Icon = "👑", Price = 399, Desc = "+25% cash, +10% luck, +50 storage, VIP title and gold trail." },
	AutoThrow = { Id = 0, Name = "Auto Throw", Icon = "🔁", Price = 199, Desc = "Throws automatically and collects the animals (also free at Rebirth 5)." },
	ExtraPetSlots = { Id = 0, Name = "Extra Pet Slots", Icon = "🐾", Price = 199, Desc = "+2 pet equip slots and +50 pet storage." },
}
MonetizationConfig.GamePassOrder = { "DoubleCash", "DoublePower", "AutoThrow", "VIP", "ExtraStorage", "ExtraPetSlots" }

MonetizationConfig.Products = {
	Gems100 = { Id = 0, Name = "Pouch of Gems", Icon = "💎", Price = 49, Grant = { Gems = 100 } },
	Gems550 = { Id = 0, Name = "Bag of Gems", Icon = "💎", Price = 199, Grant = { Gems = 550 } },
	Gems1200 = { Id = 0, Name = "Chest of Gems", Icon = "💎", Price = 399, Grant = { Gems = 1200 } },
	Gems3000 = { Id = 0, Name = "Vault of Gems", Icon = "💎", Price = 899, Grant = { Gems = 3000 } },
	BoostCash = { Id = 0, Name = "2x Cash Boost (30m)", Icon = "💵", Price = 39, Grant = { Boost = { Type = "Cash", Minutes = 30 } } },
	BoostTraining = { Id = 0, Name = "2x Training Boost (30m)", Icon = "💪", Price = 39, Grant = { Boost = { Type = "Training", Minutes = 30 } } },
	BoostPack = { Id = 0, Name = "Mega Boost Pack (30m)", Icon = "🚀", Price = 99, Grant = { Boost = { Type = "All", Minutes = 30 } } },
	LuckBoost = { Id = 0, Name = "3x Luck (15m)", Icon = "🍀", Price = 59, Grant = { Boost = { Type = "SuperLuck", Minutes = 15 } } },
	EventBoost = { Id = 0, Name = "2x Event Tokens (30m)", Icon = "🎉", Price = 49, Grant = { Boost = { Type = "Event", Minutes = 30 } } },
}
MonetizationConfig.ProductOrder = { "Gems100", "Gems550", "Gems1200", "Gems3000", "BoostCash", "BoostTraining", "BoostPack", "LuckBoost", "EventBoost" }

-- Gem shop (in-game currency, no Robux)
MonetizationConfig.GemShop = {
	{ Id = "GemBoostCash", Name = "2x Cash (10m)", Icon = "💵", Cost = 60, Grant = { Boost = { Type = "Cash", Minutes = 10 } } },
	{ Id = "GemBoostLuck", Name = "2x Luck (10m)", Icon = "🍀", Cost = 80, Grant = { Boost = { Type = "Luck", Minutes = 10 } } },
	{ Id = "GemBoostTraining", Name = "2x Training (10m)", Icon = "💪", Cost = 60, Grant = { Boost = { Type = "Training", Minutes = 10 } } },
}

-- boost definitions: what each boost type multiplies
MonetizationConfig.Boosts = {
	Cash = { Name = "2x Cash", Icon = "💵", Stat = "CashMult", Mult = 2 },
	Luck = { Name = "2x Luck", Icon = "🍀", Stat = "Luck", Mult = 2 },
	Training = { Name = "2x Training", Icon = "💪", Stat = "TrainingMult", Mult = 2 },
	SuperLuck = { Name = "3x Luck", Icon = "🌈", Stat = "Luck", Mult = 3 },
	Event = { Name = "2x Event Tokens", Icon = "🎉", Stat = "EventTokenMult", Mult = 2 },
}

function MonetizationConfig.FindProductById(productId: number)
	for key, p in pairs(MonetizationConfig.Products) do
		if p.Id ~= 0 and p.Id == productId then
			return key, p
		end
	end
	return nil
end

function MonetizationConfig.FindPassById(passId: number)
	for key, p in pairs(MonetizationConfig.GamePasses) do
		if p.Id ~= 0 and p.Id == passId then
			return key, p
		end
	end
	return nil
end

return MonetizationConfig

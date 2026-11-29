--!nonstrict
-- RewardConfig: daily login rewards (7-day streak cycle), playtime gifts and secrets.

local RewardConfig = {}

-- Daily rewards cycle. Missing a day resets the streak to day 1.
RewardConfig.Daily = {
	{ Day = 1, Rewards = { Gems = 15, CashSeconds = 120 } },
	{ Day = 2, Rewards = { Gems = 25 } },
	{ Day = 3, Rewards = { Gems = 25, Boost = { Type = "Luck", Minutes = 15 } } },
	{ Day = 4, Rewards = { Gems = 40, CashSeconds = 600 } },
	{ Day = 5, Rewards = { Gems = 40, Boost = { Type = "Cash", Minutes = 30 } } },
	{ Day = 6, Rewards = { Gems = 75, Boost = { Type = "Training", Minutes = 30 } } },
	{ Day = 7, Rewards = { Gems = 150, Animal = "LoyalPup", CashSeconds = 1800 } },
}

-- Free playtime gifts, reset every UTC day. Minutes of play needed.
RewardConfig.Playtime = {
	{ Minutes = 3, Rewards = { Gems = 5 } },
	{ Minutes = 8, Rewards = { CashSeconds = 180 } },
	{ Minutes = 15, Rewards = { Gems = 10 } },
	{ Minutes = 25, Rewards = { Boost = { Type = "Luck", Minutes = 10 } } },
	{ Minutes = 40, Rewards = { Gems = 20 } },
	{ Minutes = 60, Rewards = { CashSeconds = 900 } },
	{ Minutes = 90, Rewards = { Gems = 35, Boost = { Type = "Cash", Minutes = 15 } } },
	{ Minutes = 120, Rewards = { Gems = 60 } },
}

-- Secrets: one cave (hidden passage -> underground room) + one hidden chest per world.
RewardConfig.Secrets = {}
local SECRET_DRINKS = {
	"CloverDew", "MermaidTears", "AncientSap", "FrozenTime", "SugarCrystalSoda",
	"SphinxRiddle", "CoreMagma", "GlitchJuice", "BlackHoleBrew", "ThroneNectar",
}
for w = 1, 10 do
	RewardConfig.Secrets["W" .. w .. "_Cave"] = {
		Id = "W" .. w .. "_Cave", World = w, Kind = "Cave", Name = "Secret Cave Chest",
		Rewards = { Drink = SECRET_DRINKS[w], Gems = 50 + 25 * w, WorldTokens = 3 },
	}
	RewardConfig.Secrets["W" .. w .. "_Hidden"] = {
		Id = "W" .. w .. "_Hidden", World = w, Kind = "Hidden", Name = "Mystery Chest",
		Rewards = { Gems = 25 + 10 * w, WorldTokens = 1, Boost = { Type = "Luck", Minutes = 15 } },
		-- placed at the far side of a field zone, behind scenery
		Zone = ((w * 7) % 4) + 2, Side = (w % 2 == 0) and -1 or 1,
	}
end

-- World completion rewards (Index % of a world's species discovered)
RewardConfig.Collection = {
	{ Percent = 25, Rewards = { Gems = 20, WorldTokens = 1 }, CashBonus = 0.02 },
	{ Percent = 50, Rewards = { Gems = 40, WorldTokens = 2 }, CashBonus = 0.03 },
	{ Percent = 75, Rewards = { Gems = 80, WorldTokens = 3 }, CashBonus = 0.05 },
	{ Percent = 100, Rewards = { Gems = 200, WorldTokens = 5 }, CashBonus = 0.1, Title = "World Champion" },
}

-- World Token perks (permanent, kept on rebirth)
RewardConfig.WorldPerks = {
	{ Id = "PerkCash", Name = "World Riches", Icon = "💵", Stat = "CashMult", PerLevel = 0.05, MaxLevel = 30, BaseCost = 2, Growth = 1.15,
		Desc = "+5% cash income per level." },
	{ Id = "PerkLuck", Name = "World Fortune", Icon = "🍀", Stat = "Luck", PerLevel = 0.03, MaxLevel = 30, BaseCost = 2, Growth = 1.15,
		Desc = "+3% luck per level." },
	{ Id = "PerkPower", Name = "World Might", Icon = "💪", Stat = "TrainingMult", PerLevel = 0.05, MaxLevel = 30, BaseCost = 2, Growth = 1.15,
		Desc = "+5% training gains per level." },
	{ Id = "PerkRange", Name = "World Winds", Icon = "📏", Stat = "DistanceMult", PerLevel = 0.04, MaxLevel = 30, BaseCost = 2, Growth = 1.15,
		Desc = "+4% throw distance per level." },
}
RewardConfig.WorldPerksById = {}
for _, p in ipairs(RewardConfig.WorldPerks) do
	RewardConfig.WorldPerksById[p.Id] = p
end

function RewardConfig.GetPerkCost(perk, level: number): number
	return math.floor(perk.BaseCost * (perk.Growth ^ level) + 0.5)
end

return RewardConfig

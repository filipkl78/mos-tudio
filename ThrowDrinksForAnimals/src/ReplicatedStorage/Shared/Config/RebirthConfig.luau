--!nonstrict
-- RebirthConfig: requirements, permanent rewards, Rebirth Shop and milestones.
-- Rebirth RESETS: Cash, Throw Power, shop drinks (unless Keep Drinks), unlocked worlds
--   (unless Keep Worlds), cash upgrades flagged Reset, station levels.
-- Rebirth KEEPS: animals, pets, gems, tokens, index, achievements, quests, cosmetics,
--   secret/event/exclusive drinks, storage upgrades, gem upgrades, gamepasses.

local WorldConfig = require(script.Parent.WorldConfig)

local RebirthConfig = {}

RebirthConfig.CashMultPerRebirth = 0.6 -- +60% cash income per rebirth
RebirthConfig.PowerMultPerRebirth = 0.35 -- +35% training & throw power per rebirth
RebirthConfig.CostFraction = 0.25 -- of the cash needed to unlock the world after the required one
RebirthConfig.LateGrowth = 9 -- cost growth per rebirth once World 10 is the requirement

function RebirthConfig.RequiredWorld(rebirths: number): number
	return math.clamp(3 + math.floor(rebirths / 2), 3, WorldConfig.Count)
end

-- Cost is tied to world progression: rebirth n needs World RequiredWorld(n) and a share
-- of the cash needed for the following world (doubled on odd rebirths).
function RebirthConfig.GetCost(rebirths: number): number
	local req = RebirthConfig.RequiredWorld(rebirths)
	local nextCash = WorldConfig.Worlds[req].NextCash
	local cost = nextCash * RebirthConfig.CostFraction * ((rebirths % 2 == 1) and 3 or 1)
	local lateSteps = rebirths - 14
	if lateSteps > 0 then
		cost = WorldConfig.Worlds[WorldConfig.Count].NextCash * RebirthConfig.CostFraction * (RebirthConfig.LateGrowth ^ lateSteps)
	end
	local mag = 10 ^ (math.floor(math.log10(cost)) - 1)
	return math.floor(cost / mag + 0.5) * mag
end

-- tokens granted for performing rebirth number (rebirths + 1)
function RebirthConfig.GetTokens(rebirths: number, highestWorld: number): number
	return math.max(1, highestWorld - 2) + math.floor(rebirths / 4)
end

RebirthConfig.Shop = {
	{ Id = "StartingCash", Name = "Head Start", Icon = "💰", MaxLevel = 9, BaseCost = 2, Growth = 1.6,
		Desc = "Start every rebirth with half the cash needed for World (level + 1)." },
	{ Id = "KeepWorlds", Name = "World Memory", Icon = "🌍", MaxLevel = 8, BaseCost = 3, Growth = 1.7,
		Desc = "Keep worlds up to World (level + 1) unlocked after rebirth." },
	{ Id = "KeepDrinks", Name = "Drink Vault", Icon = "🥤", MaxLevel = 1, BaseCost = 12, Growth = 1,
		Desc = "Keep all owned drinks (and their levels) after rebirth." },
	{ Id = "PowerMemory", Name = "Power Memory", Icon = "🧠", MaxLevel = 10, BaseCost = 3, Growth = 1.5,
		Desc = "Keep 2% of your Throw Power per level after rebirth." },
	{ Id = "PowerBoost", Name = "Eternal Strength", Icon = "💪", MaxLevel = 25, BaseCost = 1, Growth = 1.35,
		Desc = "+10% Throw Power permanently per level." },
	{ Id = "CashBoost", Name = "Eternal Wealth", Icon = "💵", MaxLevel = 25, BaseCost = 1, Growth = 1.35,
		Desc = "+10% Cash income permanently per level." },
	{ Id = "TrainBoost", Name = "Eternal Training", Icon = "🏋️", MaxLevel = 25, BaseCost = 1, Growth = 1.35,
		Desc = "+10% Training gains permanently per level." },
	{ Id = "LuckBoost", Name = "Eternal Luck", Icon = "🍀", MaxLevel = 15, BaseCost = 2, Growth = 1.4,
		Desc = "+5% Luck permanently per level." },
	{ Id = "FastThrow", Name = "Quick Hands", Icon = "⚡", MaxLevel = 5, BaseCost = 4, Growth = 1.8,
		Desc = "-4% throw cooldown per level." },
	{ Id = "ExtraPetSlot", Name = "Pet Slot", Icon = "🐾", MaxLevel = 2, BaseCost = 8, Growth = 2.5,
		Desc = "+1 pet equip slot per level." },
	{ Id = "TripleHatch", Name = "Triple Hatch", Icon = "🥚", MaxLevel = 1, BaseCost = 10, Growth = 1,
		Desc = "Hatch 3 eggs at once." },
	{ Id = "AutoThrow", Name = "Auto Throw", Icon = "🔁", MaxLevel = 1, BaseCost = 15, Growth = 1,
		Desc = "Unlock Auto Throw forever (free alternative to the game pass)." },
}

RebirthConfig.ShopById = {}
for _, item in ipairs(RebirthConfig.Shop) do
	RebirthConfig.ShopById[item.Id] = item
end

function RebirthConfig.GetShopCost(item, level: number): number
	return math.floor(item.BaseCost * (item.Growth ^ level) + 0.5)
end

-- Milestones are granted automatically when the rebirth count is reached.
RebirthConfig.Milestones = {
	{ Rebirths = 1, Desc = "Title 'Reborn' + 100 Gems", Rewards = { Title = "Reborn", Gems = 100 } },
	{ Rebirths = 2, Desc = "Auto Train unlocked for free", Rewards = { Unlock = "AutoTrain" } },
	{ Rebirths = 3, Desc = "+1 Pet equip slot", Rewards = { PetSlot = 1 } },
	{ Rebirths = 5, Desc = "Auto Throw + Auto Collect unlocked", Rewards = { Unlock = "AutoThrow", Unlock2 = "AutoCollect" } },
	{ Rebirths = 8, Desc = "Trail 'Phoenix Flames' + 250 Gems", Rewards = { Trail = "PhoenixFlames", Gems = 250 } },
	{ Rebirths = 10, Desc = "Exclusive drink 'Reborn Elixir' + Title 'Phoenix'", Rewards = { Drink = "RebornElixir", Title = "Phoenix" } },
	{ Rebirths = 15, Desc = "+50 Animal storage", Rewards = { Capacity = 50 } },
	{ Rebirths = 25, Desc = "+1 Pet equip slot + 1,000 Gems", Rewards = { PetSlot = 1, Gems = 1000 } },
	{ Rebirths = 40, Desc = "Landing effect 'Supernova' + Title 'Ascended'", Rewards = { LandingEffect = "Supernova", Title = "Ascended" } },
	{ Rebirths = 60, Desc = "+100 Animal storage + 2,500 Gems", Rewards = { Capacity = 100, Gems = 2500 } },
	{ Rebirths = 100, Desc = "Title 'Infinite Soul' + 5,000 Gems", Rewards = { Title = "Infinite Soul", Gems = 5000 } },
}

return RebirthConfig

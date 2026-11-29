--!nonstrict
-- Content: single entry point that loads every config (in the right order, so event
-- content is registered) and returns them in one table.

local Config = script.Parent:WaitForChild("Config")

local Content = {}

Content.Game = require(Config:WaitForChild("GameConfig"))
Content.Rarity = require(Config:WaitForChild("RarityConfig"))
Content.World = require(Config:WaitForChild("WorldConfig"))
Content.Economy = require(Config:WaitForChild("EconomyConfig"))
Content.Drink = require(Config:WaitForChild("DrinkConfig"))
Content.Animal = require(Config:WaitForChild("AnimalConfig"))
Content.Pet = require(Config:WaitForChild("PetConfig"))
Content.Upgrade = require(Config:WaitForChild("UpgradeConfig"))
Content.Training = require(Config:WaitForChild("TrainingConfig"))
Content.Rebirth = require(Config:WaitForChild("RebirthConfig"))
Content.Quest = require(Config:WaitForChild("QuestConfig"))
Content.Achievement = require(Config:WaitForChild("AchievementConfig"))
Content.Event = require(Config:WaitForChild("EventConfig")) -- registers event drinks/animals/eggs
Content.Cosmetic = require(Config:WaitForChild("CosmeticConfig"))
Content.Monetization = require(Config:WaitForChild("MonetizationConfig"))
Content.Audio = require(Config:WaitForChild("AudioConfig"))
Content.Reward = require(Config:WaitForChild("RewardConfig"))

-- after events registered: rebuild pool caches
Content.Animal.ClearPoolCache()

-- species lists used by the Index
Content.SpeciesByWorld = {}
Content.TotalSpecies = 0
for _, id in ipairs(Content.Animal.Order) do
	local def = Content.Animal.Animals[id]
	local key = def.World
	Content.SpeciesByWorld[key] = Content.SpeciesByWorld[key] or {}
	table.insert(Content.SpeciesByWorld[key], def)
	Content.TotalSpecies += 1
end

return Content

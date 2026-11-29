--!nonstrict
-- QuestConfig: daily, weekly, world, throw, collection, training, rebirth and secret quests.
--
-- Quest fields:
--   Event   counter event name (see QuestService). Value events (Power, Distance, Zone, Combo,
--           Species, PerfectStreak) track a maximum instead of a sum.
--   Target  amount needed. TargetIncomeSeconds = target computed from income at assignment.
--   Filter  { World = n, MinRarity = "Epic", MinZone = n }
--   Reward  { Gems, CashSeconds, WorldTokens, RebirthTokens, Boost = {Type, Minutes}, Drink, Animal, Title }
-- Chains unlock their next quest after the previous one is claimed.

local WorldConfig = require(script.Parent.WorldConfig)

local QuestConfig = {}

QuestConfig.ValueEvents = {
	Power = true, Distance = true, Zone = true, Combo = true, Species = true, PerfectStreak = true, WorldReached = true,
	Rebirth = true, Secret = true,
}

QuestConfig.DailyCount = 3
QuestConfig.WeeklyCount = 3

QuestConfig.DailyPool = {
	{ Id = "D_Throw", Name = "Warm Up", Desc = "Throw %s drinks", Event = "Throw", Target = 60, Reward = { Gems = 15, CashSeconds = 180 } },
	{ Id = "D_Catch", Name = "Animal Friends", Desc = "Attract %s animals", Event = "Catch", Target = 50, Reward = { Gems = 15, CashSeconds = 180 } },
	{ Id = "D_Train", Name = "Gym Day", Desc = "Do %s training reps", Event = "Train", Target = 200, Reward = { Gems = 15, Boost = { Type = "Training", Minutes = 10 } } },
	{ Id = "D_Perfect", Name = "Perfect Form", Desc = "Make %s PERFECT throws", Event = "Perfect", Target = 15, Reward = { Gems = 20, Boost = { Type = "Luck", Minutes = 10 } } },
	{ Id = "D_Earn", Name = "Payday", Desc = "Earn %s cash", Event = "EarnCash", TargetIncomeSeconds = 900, Reward = { Gems = 15, Boost = { Type = "Cash", Minutes = 10 } } },
	{ Id = "D_Hatch", Name = "Egg Hunter", Desc = "Hatch %s eggs", Event = "Hatch", Target = 4, Reward = { Gems = 20, CashSeconds = 240 } },
	{ Id = "D_Epic", Name = "Rare Finds", Desc = "Attract %s Epic+ animals", Event = "Catch", Target = 3, Filter = { MinRarity = "Epic" }, Reward = { Gems = 25, CashSeconds = 300 } },
	{ Id = "D_Combo", Name = "Combo Breaker", Desc = "Reach a x%s combo", Event = "Combo", Target = 12, Reward = { Gems = 20, CashSeconds = 240 } },
	{ Id = "D_Zone", Name = "Long Shot", Desc = "Land %s drinks in zone 5+", Event = "Throw", Target = 15, Filter = { MinZone = 5 }, Reward = { Gems = 25, Boost = { Type = "Luck", Minutes = 10 } } },
	{ Id = "D_Crit", Name = "Critical Mass", Desc = "Land %s critical throws", Event = "Crit", Target = 4, Reward = { Gems = 20, CashSeconds = 240 } },
}

QuestConfig.WeeklyPool = {
	{ Id = "W_Throw", Name = "Throwing Marathon", Desc = "Throw %s drinks", Event = "Throw", Target = 1200, Reward = { Gems = 150, Boost = { Type = "Cash", Minutes = 30 } } },
	{ Id = "W_Catch", Name = "Zookeeper", Desc = "Attract %s animals", Event = "Catch", Target = 900, Reward = { Gems = 150, Boost = { Type = "Luck", Minutes = 30 } } },
	{ Id = "W_Train", Name = "Iron Will", Desc = "Do %s training reps", Event = "Train", Target = 4000, Reward = { Gems = 150, Boost = { Type = "Training", Minutes = 30 } } },
	{ Id = "W_Hatch", Name = "Hatchery", Desc = "Hatch %s eggs", Event = "Hatch", Target = 40, Reward = { Gems = 180, CashSeconds = 1800 } },
	{ Id = "W_Fuse", Name = "Mad Scientist", Desc = "Fuse animals %s times", Event = "Fuse", Target = 15, Reward = { Gems = 180, CashSeconds = 1800 } },
	{ Id = "W_Legend", Name = "Legend Hunter", Desc = "Attract %s Legendary+ animals", Event = "Catch", Target = 8, Filter = { MinRarity = "Legendary" }, Reward = { Gems = 250, Boost = { Type = "Luck", Minutes = 30 } } },
	{ Id = "W_Boss", Name = "Boss Buster", Desc = "Help defeat %s Secret Bosses", Event = "BossDefeat", Target = 2, Reward = { Gems = 250, CashSeconds = 3600 } },
	{ Id = "W_Perfect", Name = "Precision", Desc = "Make %s PERFECT throws", Event = "Perfect", Target = 250, Reward = { Gems = 180, Boost = { Type = "Cash", Minutes = 30 } } },
}

-- Chains -----------------------------------------------------------------------------
QuestConfig.Chains = {}
QuestConfig.ChainOrder = {}

local function chain(id, name, category, quests, hidden)
	for i, q in ipairs(quests) do
		q.Id = q.Id or (id .. "_" .. i)
		q.Chain = id
		q.Step = i
	end
	QuestConfig.Chains[id] = { Id = id, Name = name, Category = category, Quests = quests, Hidden = hidden }
	table.insert(QuestConfig.ChainOrder, id)
end

chain("ThrowMaster", "Throw Master", "Throw", {
	{ Name = "First Throws", Desc = "Throw %s drinks", Event = "Throw", Target = 25, Reward = { Gems = 20, CashSeconds = 60 } },
	{ Name = "Getting Good", Desc = "Make %s PERFECT throws", Event = "Perfect", Target = 25, Reward = { Gems = 30, CashSeconds = 120 } },
	{ Name = "Arm of Steel", Desc = "Throw %s drinks", Event = "Throw", Target = 500, Reward = { Gems = 50, Boost = { Type = "Cash", Minutes = 15 } } },
	{ Name = "Combo King", Desc = "Reach a x%s combo", Event = "Combo", Target = 20, Reward = { Gems = 75, CashSeconds = 600 } },
	{ Name = "Critical Legend", Desc = "Land %s critical throws", Event = "Crit", Target = 200, Reward = { Gems = 100, Drink = "ChampionsCola" } },
	{ Name = "Throw Master", Desc = "Throw %s drinks", Event = "Throw", Target = 10000, Reward = { Gems = 250, Animal = "QuestOwl", Title = "Throw Master" } },
})

chain("Collector", "Animal Collector", "Collection", {
	{ Name = "New Friends", Desc = "Discover %s species", Event = "Species", Target = 5, Reward = { Gems = 20, CashSeconds = 60 } },
	{ Name = "Growing Zoo", Desc = "Attract %s animals", Event = "Catch", Target = 300, Reward = { Gems = 30, CashSeconds = 180 } },
	{ Name = "Biologist", Desc = "Discover %s species", Event = "Species", Target = 25, Reward = { Gems = 60, Boost = { Type = "Luck", Minutes = 15 } } },
	{ Name = "Rare Collector", Desc = "Attract %s Legendary+ animals", Event = "Catch", Target = 10, Filter = { MinRarity = "Legendary" }, Reward = { Gems = 80, Drink = "CollectorsSmoothie" } },
	{ Name = "Zoologist", Desc = "Discover %s species", Event = "Species", Target = 60, Reward = { Gems = 150, CashSeconds = 1800 } },
	{ Name = "Master Collector", Desc = "Discover %s species", Event = "Species", Target = 100, Reward = { Gems = 300, Animal = "CollectorFox", Title = "Collector" } },
})

chain("Trainer", "Iron Trainer", "Training", {
	{ Name = "First Rep", Desc = "Do %s training reps", Event = "Train", Target = 50, Reward = { Gems = 15, CashSeconds = 60 } },
	{ Name = "Gym Rat", Desc = "Reach %s Throw Power", Event = "Power", Target = 1000, Reward = { Gems = 30, Boost = { Type = "Training", Minutes = 10 } } },
	{ Name = "Strongman", Desc = "Do %s training reps", Event = "Train", Target = 2500, Reward = { Gems = 60, Drink = "ProteinShake" } },
	{ Name = "Powerhouse", Desc = "Reach %s Throw Power", Event = "Power", Target = 2e6, Reward = { Gems = 120, CashSeconds = 1200 } },
	{ Name = "Titan", Desc = "Do %s training reps", Event = "Train", Target = 30000, Reward = { Gems = 200, Animal = "TrainerGorilla" } },
	{ Name = "Godlike Strength", Desc = "Reach %s Throw Power", Event = "Power", Target = 1e11, Reward = { Gems = 400, Title = "Titan" } },
})

chain("Reborn", "Cycle of Rebirth", "Rebirth", {
	{ Name = "A New Life", Desc = "Rebirth %s time(s)", Event = "Rebirth", Target = 1, Reward = { Gems = 50, RebirthTokens = 1 } },
	{ Name = "Again and Again", Desc = "Rebirth %s times", Event = "Rebirth", Target = 3, Reward = { Gems = 80, RebirthTokens = 2 } },
	{ Name = "Eternal Cycle", Desc = "Rebirth %s times", Event = "Rebirth", Target = 7, Reward = { Gems = 150, RebirthTokens = 3 } },
	{ Name = "Phoenix Soul", Desc = "Rebirth %s times", Event = "Rebirth", Target = 15, Reward = { Gems = 300, Animal = "RebirthPhoenix" } },
	{ Name = "Infinite Cycle", Desc = "Rebirth %s times", Event = "Rebirth", Target = 30, Reward = { Gems = 600, RebirthTokens = 10, Title = "Reincarnated" } },
})

chain("Secrets", "Secret Seeker", "Secret", {
	{ Name = "Something Hidden", Desc = "Find %s secret", Event = "Secret", Target = 1, Reward = { Gems = 50, WorldTokens = 2 } },
	{ Name = "Boss Slayer", Desc = "Help defeat %s Secret Bosses", Event = "BossDefeat", Target = 5, Reward = { Gems = 100, Drink = "BossSlayerBrew" } },
	{ Name = "Perfect Streak", Desc = "Make %s PERFECT throws in a row", Event = "PerfectStreak", Target = 10, Reward = { Gems = 120, Boost = { Type = "Luck", Minutes = 30 } } },
	{ Name = "Treasure Hunter", Desc = "Find %s secrets", Event = "Secret", Target = 10, Reward = { Gems = 250, WorldTokens = 10 } },
	{ Name = "The Unseen", Desc = "Attract %s Secret+ animal", Event = "Catch", Target = 1, Filter = { MinRarity = "Secret" }, Reward = { Gems = 500, Title = "Secret Keeper" } },
	{ Name = "Master of Secrets", Desc = "Find %s secrets", Event = "Secret", Target = 20, Reward = { Gems = 1000, WorldTokens = 25, Title = "Mythbuster" } },
}, true)

-- World quests (5 per world, generated) --------------------------------------------
for w, world in ipairs(WorldConfig.Worlds) do
	chain("World" .. w, world.Name, "World", {
		{ Name = "Explorer", Desc = "Attract %s animals in " .. world.Name, Event = "Catch", Target = 25, Filter = { World = w }, Reward = { Gems = 10 + w * 2, WorldTokens = 1, CashSeconds = 120 } },
		{ Name = "Naturalist", Desc = "Discover %s species from " .. world.Name, Event = "WorldSpecies" .. w, Target = 5, Reward = { Gems = 15 + w * 2, WorldTokens = 1 } },
		{ Name = "Far Reach", Desc = "Land a drink in zone %s of " .. world.Name, Event = "Zone", Target = 5, Filter = { World = w }, Reward = { Gems = 20 + w * 3, WorldTokens = 1, CashSeconds = 300 } },
		{ Name = "Strength Test", Desc = "Reach %s Throw Power", Event = "Power", Target = math.max(500, world.NextPower * 0.6), Reward = { Gems = 25 + w * 3, WorldTokens = 2 } },
		{ Name = "World Legend", Desc = "Attract %s Legendary+ animal in " .. world.Name, Event = "Catch", Target = 1, Filter = { World = w, MinRarity = "Legendary" }, Reward = { Gems = 40 + w * 5, WorldTokens = 3, Boost = { Type = "Luck", Minutes = 15 } } },
	})
end

QuestConfig.ById = {}
for _, q in ipairs(QuestConfig.DailyPool) do
	q.Category = "Daily"
	QuestConfig.ById[q.Id] = q
end
for _, q in ipairs(QuestConfig.WeeklyPool) do
	q.Category = "Weekly"
	QuestConfig.ById[q.Id] = q
end
for _, ch in pairs(QuestConfig.Chains) do
	for _, q in ipairs(ch.Quests) do
		q.Category = ch.Category
		QuestConfig.ById[q.Id] = q
	end
end

function QuestConfig.Get(id: string)
	return QuestConfig.ById[id]
end

function QuestConfig.IsValueEvent(event: string): boolean
	return QuestConfig.ValueEvents[event] == true or string.sub(event, 1, 12) == "WorldSpecies"
end

return QuestConfig

--!nonstrict
-- AchievementConfig: long-term goals with tiered rewards. Each achievement reads a stat
-- (see AchievementService.GetStat) and grants the reward of every tier reached.

local AchievementConfig = {}

AchievementConfig.List = {
	{ Id = "Thrower", Name = "Thrower", Icon = "🥤", Stat = "TotalThrows", Desc = "Throw %s drinks",
		Tiers = { 10, 100, 1000, 10000, 50000, 250000 }, Gems = { 10, 25, 60, 150, 400, 1000 }, Title = "Arm of Legend" },
	{ Id = "Catcher", Name = "Animal Magnet", Icon = "🐾", Stat = "TotalCaught", Desc = "Attract %s animals",
		Tiers = { 10, 100, 1000, 10000, 100000 }, Gems = { 10, 30, 80, 250, 800 }, Animal = "GoldenRetriever", AnimalTier = 3, Title = "Animal Whisperer" },
	{ Id = "Species", Name = "Encyclopedia", Icon = "📖", Stat = "Species", Desc = "Discover %s species",
		Tiers = { 5, 20, 50, 100, 150 }, Gems = { 15, 40, 120, 400, 1200 }, Title = "Professor" },
	{ Id = "Gym", Name = "Gym Legend", Icon = "🏋️", Stat = "TotalReps", Desc = "Do %s training reps",
		Tiers = { 50, 500, 5000, 50000, 250000 }, Gems = { 10, 30, 80, 250, 700 }, Title = "Muscle Machine" },
	{ Id = "Power", Name = "Unstoppable", Icon = "💪", Stat = "ThrowPower", Desc = "Reach %s Throw Power",
		Tiers = { 500, 1e4, 1e6, 1e8, 1e10, 1e12 }, Gems = { 15, 40, 100, 250, 600, 1500 }, Title = "Unstoppable" },
	{ Id = "Distance", Name = "Long Distance", Icon = "📏", Stat = "BestDistance", Desc = "Throw %s meters",
		Tiers = { 100, 1e4, 1e6, 1e9, 1e12, 1e15 }, Gems = { 15, 40, 100, 250, 600, 1500 }, Drink = "LegendsLemonade", Title = "Sky Breaker" },
	{ Id = "Rebirths", Name = "Reborn", Icon = "♻️", Stat = "Rebirths", Desc = "Rebirth %s times",
		Tiers = { 1, 5, 15, 40, 100 }, Gems = { 50, 120, 300, 800, 2500 }, Title = "Eternal" },
	{ Id = "Worlds", Name = "World Traveler", Icon = "🌍", Stat = "HighestWorld", Desc = "Unlock world %s",
		Tiers = { 2, 4, 6, 8, 10 }, Gems = { 25, 60, 150, 400, 1000 }, Title = "Traveler" },
	{ Id = "Hatcher", Name = "Egg Master", Icon = "🥚", Stat = "EggsHatched", Desc = "Hatch %s eggs",
		Tiers = { 5, 50, 250, 1000, 5000 }, Gems = { 10, 40, 120, 350, 900 }, Title = "Egg Master" },
	{ Id = "Fusion", Name = "Fusion Scientist", Icon = "🧪", Stat = "Fusions", Desc = "Fuse animals %s times",
		Tiers = { 1, 25, 100, 500, 2500 }, Gems = { 10, 50, 150, 400, 1000 }, Title = "Mad Scientist" },
	{ Id = "Secrets", Name = "Treasure Seeker", Icon = "🗝️", Stat = "SecretsFound", Desc = "Find %s secrets",
		Tiers = { 1, 5, 10, 20 }, Gems = { 30, 100, 250, 800 }, Title = "Explorer" },
	{ Id = "Perfect", Name = "Perfectionist", Icon = "✨", Stat = "PerfectThrows", Desc = "Make %s PERFECT throws",
		Tiers = { 10, 250, 2500, 25000 }, Gems = { 10, 50, 150, 500 }, Title = "Perfectionist" },
	{ Id = "Legendary", Name = "Legend Finder", Icon = "🌟", Stat = "LegendaryCaught", Desc = "Attract %s Legendary+ animals",
		Tiers = { 1, 10, 100, 1000 }, Gems = { 20, 80, 300, 1000 }, Title = "Legend Finder" },
	{ Id = "Bosses", Name = "Boss Hunter", Icon = "👹", Stat = "BossesDefeated", Desc = "Help defeat %s bosses",
		Tiers = { 1, 10, 50, 200 }, Gems = { 30, 120, 400, 1200 }, Title = "Boss Hunter" },
	{ Id = "Playtime", Name = "Dedicated", Icon = "⏰", Stat = "PlayTimeHours", Desc = "Play for %s hours",
		Tiers = { 1, 5, 24, 100, 500 }, Gems = { 20, 60, 200, 600, 2000 }, Title = "No-Lifer" },
	{ Id = "Streak", Name = "Loyal Player", Icon = "📅", Stat = "BestStreak", Desc = "Reach a %s-day login streak",
		Tiers = { 3, 7, 14, 30, 100 }, Gems = { 20, 60, 150, 400, 1500 }, Title = "Loyal" },
	{ Id = "Rich", Name = "Tycoon", Icon = "💰", Stat = "TotalCashEarned", Desc = "Earn %s cash in total",
		Tiers = { 1e4, 1e7, 1e10, 1e13, 1e16 }, Gems = { 15, 50, 150, 400, 1000 }, Title = "Tycoon" },
}

AchievementConfig.ById = {}
for _, a in ipairs(AchievementConfig.List) do
	AchievementConfig.ById[a.Id] = a
end

function AchievementConfig.Get(id: string)
	return AchievementConfig.ById[id]
end

return AchievementConfig

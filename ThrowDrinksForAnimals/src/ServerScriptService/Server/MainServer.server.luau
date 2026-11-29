--!nonstrict
-- MainServer: boots the game. Creates remotes, initialises every service with a shared
-- registry (so services can call each other without circular requires), builds the
-- lobby synchronously, starts all services (player data last, so every listener is
-- connected before the first profile loads) and then builds the remaining worlds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Content = require(Shared.Content)

Net.Init()

local Services = script.Parent:WaitForChild("Services")
local WorldFolder = script.Parent:WaitForChild("World")

local S = {}
local ORDER = {
	{ "AntiExploit", Services.AntiExploitService },
	{ "Action", Services.ActionService },
	{ "Notify", Services.NotifyService },
	{ "PlayerData", Services.PlayerDataService },
	{ "Stats", Services.StatsService },
	{ "Reward", Services.RewardService },
	{ "WorldBuilder", WorldFolder.WorldBuilder },
	{ "World", Services.WorldService },
	{ "Event", Services.EventService },
	{ "Quest", Services.QuestService },
	{ "Achievement", Services.AchievementService },
	{ "Economy", Services.EconomyService },
	{ "Animal", Services.AnimalService },
	{ "Drink", Services.DrinkService },
	{ "Upgrade", Services.UpgradeService },
	{ "Training", Services.TrainingService },
	{ "Throw", Services.ThrowService },
	{ "Boss", Services.BossService },
	{ "Rebirth", Services.RebirthService },
	{ "Fusion", Services.FusionService },
	{ "Pet", Services.PetService },
	{ "Trade", Services.TradeService },
	{ "Secret", Services.SecretService },
	{ "RewardsDaily", Services.RewardsDailyService },
	{ "Monetization", Services.MonetizationService },
	{ "Leaderboard", Services.LeaderboardService },
	{ "Cosmetic", Services.CosmeticService },
	{ "Admin", Services.AdminService },
}

for _, entry in ipairs(ORDER) do
	S[entry[1]] = require(entry[2])
end
for _, entry in ipairs(ORDER) do
	local svc = S[entry[1]]
	if svc.Init then
		svc.Init(S)
	end
end

-- the lobby must exist before anyone spawns
S.WorldBuilder.BuildWorld(Content.World.Get(1))
ReplicatedStorage:SetAttribute("WorldsBuilt", 1)

for _, entry in ipairs(ORDER) do
	if entry[1] ~= "PlayerData" then
		local svc = S[entry[1]]
		if svc.Start then
			local ok, err = pcall(svc.Start)
			if not ok then
				warn("[MainServer] " .. entry[1] .. ".Start failed: " .. tostring(err))
			end
		end
	end
end
S.PlayerData.Start()

task.spawn(function()
	for id = 2, Content.World.Count do
		local ok, err = pcall(S.WorldBuilder.BuildWorld, Content.World.Get(id))
		if not ok then
			warn("[MainServer] world " .. id .. " failed to build: " .. tostring(err))
		end
		ReplicatedStorage:SetAttribute("WorldsBuilt", id)
		task.wait()
	end
	ReplicatedStorage:SetAttribute("WorldsReady", true)
	print(("[TDFA] %s v%s ready — %d worlds, %d drinks, %d animals, %d pets"):format(
		Content.Game.GameName, Content.Game.Version, Content.World.Count, #Content.Drink.Order, #Content.Animal.Order, (function()
			local n = 0
			for _ in pairs(Content.Pet.Pets) do
				n += 1
			end
			return n
		end)()))
end)

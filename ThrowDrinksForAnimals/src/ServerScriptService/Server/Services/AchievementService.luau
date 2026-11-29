--!nonstrict
-- AchievementService: tiered long-term achievements. data.Achievements[id] = tiers claimed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)

local AchievementService = {}
local S
local notified = {} -- [player] = { [id] = tier notified }

function AchievementService.GetStat(data, stat: string): number
	if stat == "Species" then
		return Formulas.DiscoveredCount(data)
	elseif stat == "ThrowPower" then
		return data.ThrowPower
	elseif stat == "BestDistance" then
		return data.BestDistance
	elseif stat == "Rebirths" then
		return data.Rebirths
	elseif stat == "HighestWorld" then
		return data.Worlds.HighestEver
	elseif stat == "PlayTimeHours" then
		return (data.Stats.PlayTime or 0) / 3600
	elseif stat == "BestStreak" then
		return data.Daily.BestStreak or 0
	end
	return data.Stats[stat] or 0
end

local function claim(player, payload)
	local data = S.PlayerData.Get(player)
	local id = S.AntiExploit.String(payload.Id, 32)
	local a = id and Content.Achievement.Get(id)
	if not a then
		return { Ok = false, Error = "Unknown achievement" }
	end
	local claimed = data.Achievements[id] or 0
	local nextTier = claimed + 1
	if nextTier > #a.Tiers then
		return { Ok = false, Error = "Already completed" }
	end
	if AchievementService.GetStat(data, a.Stat) < a.Tiers[nextTier] then
		return { Ok = false, Error = "Not reached yet" }
	end
	data.Achievements[id] = nextTier
	S.PlayerData.MarkDirty(player, "Achievements")
	local reward = { Gems = a.Gems[nextTier] }
	-- exclusive drink / animal at tier 3, title at the final tier
	if nextTier == 3 then
		reward.Drink = a.Drink
		if a.Animal then
			reward.Animal = a.Animal
			reward.AnimalTier = a.AnimalTier or 0
		end
	end
	if nextTier == #a.Tiers then
		reward.Title = a.Title
	end
	local lines = S.Reward.Grant(player, reward, "Achievement")
	S.Notify.Popup(player, ("Achievement: %s %s"):format(a.Name, string.rep("★", nextTier)), lines, a.Icon)
	return { Ok = true }
end

local function check(player)
	local data = S.PlayerData.Get(player)
	if not data then
		return
	end
	notified[player] = notified[player] or {}
	for _, a in ipairs(Content.Achievement.List) do
		local claimed = data.Achievements[a.Id] or 0
		local nextTier = claimed + 1
		if a.Tiers[nextTier] and AchievementService.GetStat(data, a.Stat) >= a.Tiers[nextTier] then
			if (notified[player][a.Id] or 0) < nextTier then
				notified[player][a.Id] = nextTier
				S.Notify.Toast(player, ("Achievement unlocked: %s (%s)"):format(a.Name, a.Desc:format(Format.Number(a.Tiers[nextTier]))), "Reward", a.Icon)
			end
		end
	end
end

function AchievementService.Init(registry)
	S = registry
	S.Action.Register("ClaimAchievement", claim, { Rate = 3, Burst = 6 })
end

function AchievementService.Start()
	task.spawn(function()
		while true do
			task.wait(8)
			for player in pairs(S.PlayerData.AllLoaded()) do
				check(player)
			end
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		notified[p] = nil
	end)
end

return AchievementService

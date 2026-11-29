--!nonstrict
-- RewardsDailyService: daily login rewards with streaks, daily playtime gifts and codes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)

local Codes = require(ServerStorage:WaitForChild("ServerData"):WaitForChild("CodesConfig"))
local RewardCfg = Content.Reward

local RewardsDailyService = {}
local S

local function today(): number
	return math.floor(os.time() / 86400)
end

function RewardsDailyService.DailyState(data)
	local d = today()
	local last = data.Daily.LastDay or 0
	local claimable = last < d
	local streak = data.Daily.Streak or 0
	if claimable and last < d - 1 then
		streak = 0 -- missed a day: streak resets on next claim
	end
	return claimable, streak
end

local function claimDaily(player)
	local data = S.PlayerData.Get(player)
	local claimable, streak = RewardsDailyService.DailyState(data)
	if not claimable then
		return { Ok = false, Error = "Come back tomorrow!" }
	end
	streak += 1
	data.Daily.Streak = streak
	data.Daily.LastDay = today()
	data.Daily.BestStreak = math.max(data.Daily.BestStreak or 0, streak)
	S.PlayerData.MarkDirty(player, "Daily")
	local entry = RewardCfg.Daily[((streak - 1) % #RewardCfg.Daily) + 1]
	local reward = table.clone(entry.Rewards)
	-- the exclusive day-7 animal is given once; later cycles give gems instead
	if reward.Animal and data.Index[reward.Animal] then
		reward.Animal = nil
		reward.Gems = (reward.Gems or 0) + 100
	end
	local lines = S.Reward.Grant(player, reward, "Daily")
	S.Notify.Popup(player, ("Daily Reward — Day %d 🔥 streak %d"):format(entry.Day, streak), lines, "🎁")
	return { Ok = true, Streak = streak }
end

local function claimPlaytime(player, payload)
	local data = S.PlayerData.Get(player)
	local idx = S.AntiExploit.Integer(payload.Index, 1, #RewardCfg.Playtime)
	local gift = idx and RewardCfg.Playtime[idx]
	if not gift then
		return { Ok = false, Error = "Invalid gift" }
	end
	local key = tostring(idx)
	if data.Playtime.Claimed[key] then
		return { Ok = false, Error = "Already claimed" }
	end
	if data.Playtime.Day ~= today() or data.Playtime.Seconds < gift.Minutes * 60 then
		return { Ok = false, Error = "Keep playing to unlock this gift" }
	end
	data.Playtime.Claimed[key] = true
	S.PlayerData.MarkDirty(player, "Playtime")
	local lines = S.Reward.Grant(player, gift.Rewards, "Playtime")
	S.Notify.Popup(player, "Free Gift!", lines, "🎁")
	return { Ok = true }
end

local function redeem(player, payload)
	local data = S.PlayerData.Get(player)
	local raw = S.AntiExploit.String(payload.Code, 32)
	if not raw then
		return { Ok = false, Error = "Enter a code" }
	end
	local code = string.upper((string.gsub(raw, "%s", "")))
	local def = Codes[code]
	if not def then
		return { Ok = false, Error = "Invalid code" }
	end
	if def.Expires and os.time() > def.Expires then
		return { Ok = false, Error = "This code has expired" }
	end
	if data.Codes[code] then
		return { Ok = false, Error = "Already redeemed" }
	end
	if def.MinRebirths and data.Rebirths < def.MinRebirths then
		return { Ok = false, Error = "Requires " .. def.MinRebirths .. " rebirth(s)" }
	end
	data.Codes[code] = true
	S.PlayerData.MarkDirty(player, "Codes")
	local lines = S.Reward.Grant(player, def.Rewards, "Code")
	S.Notify.Popup(player, "Code redeemed: " .. code, lines, "🎟️")
	return { Ok = true }
end

function RewardsDailyService.Init(registry)
	S = registry
	S.Action.Register("ClaimDaily", claimDaily, { Rate = 1, Burst = 2 })
	S.Action.Register("ClaimPlaytime", claimPlaytime, { Rate = 2, Burst = 4 })
	S.Action.Register("RedeemCode", redeem, { Rate = 0.5, Burst = 3 })
end

function RewardsDailyService.Start()
	S.PlayerData.Loaded:Connect(function(player, data)
		local claimable = RewardsDailyService.DailyState(data)
		if claimable then
			task.delay(6, function()
				S.Notify.Toast(player, "Your daily reward is ready! 🎁", "Reward", "🎁")
			end)
		end
	end)
end

return RewardsDailyService

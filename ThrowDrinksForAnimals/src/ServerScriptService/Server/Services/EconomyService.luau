--!nonstrict
-- EconomyService: passive income tick, offline (AFK) earnings, playtime tracking and
-- the leaderstats shown in the player list.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)

local EconomyService = {}
local S

local function setupLeaderstats(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in ipairs({ "Cash", "Power", "Rebirths" }) do
		local v = Instance.new("StringValue")
		v.Name = name
		v.Value = "0"
		v.Parent = ls
	end
	ls.Parent = player
end

local function updateLeaderstats(player: Player, data)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	ls.Cash.Value = Format.Number(data.Cash)
	ls.Power.Value = Format.Number(data.ThrowPower)
	ls.Rebirths.Value = tostring(data.Rebirths)
end
EconomyService.UpdateLeaderstats = updateLeaderstats

local function grantOffline(player: Player, data)
	local last = data.LastOnline or 0
	if last <= 0 then
		return
	end
	local away = os.time() - last
	if away < Content.Economy.OfflineMinSeconds then
		return
	end
	away = math.min(away, Content.Economy.OfflineMaxSeconds)
	local stats = S.Stats.Get(player)
	local income = S.Stats.Income(player)
	local earned = math.floor(income * stats.OfflinePct * away)
	if earned > 0 then
		S.PlayerData.Add(player, "Cash", earned, "Offline")
		task.delay(4, function()
			S.Notify.Popup(player, "Welcome back! 💤", {
				"You were away for " .. Format.LongTime(away),
				"Your animals earned 💵 " .. Format.Number(earned),
				("(%d%% AFK earnings — upgrade it with gems!)"):format(math.floor(stats.OfflinePct * 100)),
			}, "💤")
		end)
	end
end

function EconomyService.Init(registry)
	S = registry
end

function EconomyService.Start()
	Players.PlayerAdded:Connect(setupLeaderstats)
	for _, p in ipairs(Players:GetPlayers()) do
		if not p:FindFirstChild("leaderstats") then
			setupLeaderstats(p)
		end
	end
	S.PlayerData.Loaded:Connect(function(player, data)
		grantOffline(player, data)
		updateLeaderstats(player, data)
	end)

	-- one loop for all players: income, playtime, leaderstats
	task.spawn(function()
		local tick = Content.Economy.IncomeTick
		local acc = 0
		while true do
			local dt = task.wait(tick)
			acc += dt
			for player, data in pairs(S.PlayerData.AllLoaded()) do
				local income = S.Stats.Income(player)
				if income > 0 then
					S.PlayerData.Add(player, "Cash", income * dt, "Income")
				end
				-- playtime (daily playtime gifts + achievements)
				data.Stats.PlayTime += dt
				local today = math.floor(os.time() / 86400)
				if data.Playtime.Day ~= today then
					data.Playtime.Day = today
					data.Playtime.Seconds = 0
					data.Playtime.Claimed = {}
				end
				data.Playtime.Seconds += dt
				if acc >= 5 then
					S.PlayerData.MarkDirty(player, "Playtime")
					S.PlayerData.MarkDirty(player, "Stats")
					updateLeaderstats(player, data)
				end
			end
			if acc >= 5 then
				acc = 0
			end
		end
	end)
end

return EconomyService

--!nonstrict
-- LeaderboardService: global leaderboards (OrderedDataStore) shown on boards in the lobby:
-- Throw Power, Rebirths, Animals, Cash, Best Distance, Worlds Unlocked.
-- Huge numbers are stored as log10 * 1e6 so they fit OrderedDataStore integers.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)

local LeaderboardService = {}
local S
local stores = {}
local nameCache = {}
local available = true
LeaderboardService.Top = {} -- [boardId] = { {Name, Value}, ... }

local function encode(cfg, value: number): number
	value = math.max(0, value or 0)
	if cfg.Encode == "Log" then
		return math.floor(math.log10(value + 1) * 1e6)
	end
	return math.floor(value)
end

local function decode(cfg, stored: number): number
	if cfg.Encode == "Log" then
		return 10 ^ (stored / 1e6) - 1
	end
	return stored
end

local function valueFor(id: string, data): number
	if id == "Power" then
		return data.ThrowPower
	elseif id == "Rebirths" then
		return data.Rebirths
	elseif id == "Animals" then
		return Formulas.AnimalCount(data)
	elseif id == "Cash" then
		return data.Cash
	elseif id == "Distance" then
		return data.BestDistance
	elseif id == "Worlds" then
		return data.Worlds.HighestEver
	end
	return 0
end

local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		nameCache[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	nameCache[userId] = ok and name or ("Player " .. userId)
	return nameCache[userId]
end

local function writePlayer(player: Player, data)
	if not available then
		return
	end
	for _, cfg in ipairs(Content.Game.Leaderboards) do
		local store = stores[cfg.Id]
		if store then
			pcall(function()
				store:SetAsync(tostring(player.UserId), encode(cfg, valueFor(cfg.Id, data)))
			end)
		end
	end
end

local function fetch()
	for _, cfg in ipairs(Content.Game.Leaderboards) do
		local list = {}
		local store = stores[cfg.Id]
		local ok = false
		if store and available then
			ok = pcall(function()
				local pages = store:GetSortedAsync(false, 10)
				for _, entry in ipairs(pages:GetCurrentPage()) do
					table.insert(list, { Name = nameOf(tonumber(entry.key) or 0), Value = decode(cfg, entry.value), UserId = tonumber(entry.key) })
				end
			end)
		end
		if not ok then
			-- Studio / no API access: rank the players in this server
			list = {}
			for player, data in pairs(S.PlayerData.AllLoaded()) do
				table.insert(list, { Name = player.DisplayName, Value = valueFor(cfg.Id, data), UserId = player.UserId })
			end
			table.sort(list, function(a, b)
				return a.Value > b.Value
			end)
		end
		LeaderboardService.Top[cfg.Id] = list
		S.WorldBuilder.UpdateLeaderboard(cfg, list, Format)
	end
end

function LeaderboardService.Init(registry)
	S = registry
end

function LeaderboardService.Start()
	for _, cfg in ipairs(Content.Game.Leaderboards) do
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore(cfg.Store)
		end)
		if ok then
			stores[cfg.Id] = store
		else
			available = false
		end
	end
	if S.PlayerData.IsUsingMock() then
		available = false
	end
	S.PlayerData.Removing:Connect(function(player, data)
		writePlayer(player, data)
	end)
	task.spawn(function()
		task.wait(8)
		while true do
			for player, data in pairs(S.PlayerData.AllLoaded()) do
				writePlayer(player, data)
				task.wait(0.5)
			end
			fetch()
			task.wait(Content.Economy.LeaderboardUpdateInterval)
		end
	end)
end

return LeaderboardService

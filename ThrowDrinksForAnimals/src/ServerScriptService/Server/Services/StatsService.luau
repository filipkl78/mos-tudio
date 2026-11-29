--!nonstrict
-- StatsService: cached aggregated stats (Formulas.GetStats) and income per player.
-- The cache is invalidated when relevant data changes and refreshed at least every 5s
-- (so timed boosts expire correctly).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Formulas = require(Shared.Util.Formulas)

local StatsService = {}

local S
local cache = {} -- [player] = { Stats, Income, At, Dirty }

local RELEVANT = {
	Upgrades = true, RebirthShop = true, Rebirths = true, Pets = true, Animals = true, Boosts = true,
	Passes = true, WorldPerks = true, Collection = true, Worlds = true, Drinks = true,
}

local function compute(player)
	local data = S.PlayerData.Get(player)
	if not data then
		return nil
	end
	local stats = Formulas.GetStats(data, os.time())
	local entry = { Stats = stats, Income = Formulas.Income(data, stats), At = os.clock(), Dirty = false }
	cache[player] = entry
	player:SetAttribute("IncomePerSecond", entry.Income)
	return entry
end

function StatsService.Get(player: Player)
	local entry = cache[player]
	if not entry or entry.Dirty or os.clock() - entry.At > 5 then
		entry = compute(player)
	end
	return entry and entry.Stats
end

function StatsService.Income(player: Player): number
	StatsService.Get(player)
	local entry = cache[player]
	return entry and entry.Income or 0
end

function StatsService.Invalidate(player: Player)
	local entry = cache[player]
	if entry then
		entry.Dirty = true
	end
end

function StatsService.Init(registry)
	S = registry
end

function StatsService.Start()
	S.PlayerData.Changed:Connect(function(player, key)
		if RELEVANT[key] then
			StatsService.Invalidate(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		cache[player] = nil
	end)
end

return StatsService

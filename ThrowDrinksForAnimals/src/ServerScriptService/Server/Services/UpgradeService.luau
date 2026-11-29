--!nonstrict
-- UpgradeService: cash upgrades, gem upgrades and World Token perks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)

local Upgrade = Content.Upgrade
local Reward = Content.Reward

local UpgradeService = {}
local S

local function buyUpgrade(player, payload)
	local data = S.PlayerData.Get(player)
	local id = S.AntiExploit.String(payload.Id, 32)
	local upg = id and Upgrade.Get(id)
	if not upg then
		return { Ok = false, Error = "Unknown upgrade" }
	end
	local count = S.AntiExploit.Integer(payload.Count, 1, 100) or 1
	local level = data.Upgrades[id] or 0
	if level >= upg.MaxLevel then
		return { Ok = false, Error = "Max level" }
	end
	-- buy as many levels as requested and affordable
	local bought, spent = 0, 0
	for _ = 1, count do
		if level + bought >= upg.MaxLevel then
			break
		end
		local cost = Upgrade.GetCost(upg, level + bought)
		if S.PlayerData.GetBalance(player, upg.Currency) < cost then
			break
		end
		S.PlayerData.Spend(player, upg.Currency, cost)
		spent += cost
		bought += 1
	end
	if bought == 0 then
		return { Ok = false, Error = "Not enough " .. (upg.Currency == "Gems" and "gems" or "cash") }
	end
	data.Upgrades[id] = level + bought
	S.PlayerData.MarkDirty(player, "Upgrades")
	S.Stats.Invalidate(player)
	return { Ok = true, Level = level + bought, Bought = bought }
end

local function buyPerk(player, payload)
	local data = S.PlayerData.Get(player)
	local id = S.AntiExploit.String(payload.Id, 32)
	local perk = id and Reward.WorldPerksById[id]
	if not perk then
		return { Ok = false, Error = "Unknown perk" }
	end
	local level = data.WorldPerks[id] or 0
	if level >= perk.MaxLevel then
		return { Ok = false, Error = "Max level" }
	end
	local cost = Reward.GetPerkCost(perk, level)
	if not S.PlayerData.Spend(player, "WorldTokens", cost) then
		return { Ok = false, Error = "Not enough World Tokens" }
	end
	data.WorldPerks[id] = level + 1
	S.PlayerData.MarkDirty(player, "WorldPerks")
	S.Stats.Invalidate(player)
	return { Ok = true, Level = level + 1 }
end

function UpgradeService.ResetForRebirth(player: Player)
	local data = S.PlayerData.Get(player)
	for _, u in ipairs(Upgrade.Cash) do
		if u.Reset then
			data.Upgrades[u.Id] = nil
		end
	end
	S.PlayerData.MarkDirty(player, "Upgrades")
end

function UpgradeService.Init(registry)
	S = registry
	S.Action.Register("BuyUpgrade", buyUpgrade, { Rate = 8, Burst = 12 })
	S.Action.Register("BuyWorldPerk", buyPerk, { Rate = 4, Burst = 6 })
end

function UpgradeService.Start() end

return UpgradeService

--!nonstrict
-- RebirthService: rebirth (reset selected progress for permanent multipliers + tokens),
-- the Rebirth Shop and automatic rebirth milestones.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local Net = require(Shared.Net)

local Rebirth = Content.Rebirth
local World = Content.World
local Economy = Content.Economy

local RebirthService = {}
local S
local fxRemote

local function grantMilestones(player, data)
	for _, m in ipairs(Rebirth.Milestones) do
		local key = tostring(m.Rebirths)
		if data.Rebirths >= m.Rebirths and not data.Milestones[key] then
			data.Milestones[key] = true
			local r = m.Rewards
			local reward = { Gems = r.Gems, Title = r.Title, Trail = r.Trail, Drink = r.Drink, LandingEffect = r.LandingEffect }
			local lines = S.Reward.Grant(player, reward, "Milestone")
			table.insert(lines, 1, m.Desc)
			S.Notify.Popup(player, "Rebirth Milestone " .. m.Rebirths .. "!", lines, "♻️")
		end
	end
	S.PlayerData.MarkDirty(player, "Milestones")
end

local function doRebirth(player, _payload)
	local data = S.PlayerData.Get(player)
	local ok, cost, reqWorld = Formulas.CanRebirth(data)
	if not ok then
		if (data.Worlds.Highest or 1) < reqWorld then
			return { Ok = false, Error = "Unlock " .. World.Get(reqWorld).Name .. " first" }
		end
		return { Ok = false, Error = "You need " .. Format.Number(cost) .. " cash" }
	end
	local tokens = Rebirth.GetTokens(data.Rebirths, data.Worlds.Highest)
	local rs = data.RebirthShop

	-- RESET -----------------------------------------------------------------------------
	local keepWorld = math.clamp(1 + (rs.KeepWorlds or 0), 1, World.Count)
	local startCashWorld = rs.StartingCash and rs.StartingCash > 0 and math.min(rs.StartingCash + 1, World.Count) or nil
	data.Cash = startCashWorld and World.Get(startCashWorld).Requirements.Cash * 0.5 or Economy.StartingCash
	data.ThrowPower = math.max(Economy.StartingPower, data.ThrowPower * 0.02 * (rs.PowerMemory or 0))
	local unlocked = {}
	for w = 1, keepWorld do
		if data.Worlds.Unlocked[tostring(w)] then
			unlocked[tostring(w)] = true
		end
	end
	unlocked["1"] = true
	data.Worlds.Unlocked = unlocked
	local highest = 1
	for w = 1, World.Count do
		if unlocked[tostring(w)] then
			highest = w
		end
	end
	data.Worlds.Highest = highest
	if not unlocked[tostring(data.Worlds.Current)] then
		data.Worlds.Current = highest
	end
	S.Drink.ResetForRebirth(player, (rs.KeepDrinks or 0) > 0)
	S.Upgrade.ResetForRebirth(player)
	S.Training.ResetForRebirth(player)

	-- REWARD ------------------------------------------------------------------------------
	data.Rebirths += 1
	data.RebirthTokens += tokens
	for _, key in ipairs({ "Cash", "ThrowPower", "Worlds", "Rebirths", "RebirthTokens" }) do
		S.PlayerData.MarkDirty(player, key)
	end
	S.Stats.Invalidate(player)
	S.Quest.Progress(player, "Rebirth", data.Rebirths)
	grantMilestones(player, data)
	fxRemote:FireClient(player, { Type = "Rebirth", Rebirths = data.Rebirths, Tokens = tokens })
	S.Notify.Announce(("%s performed Rebirth #%d!"):format(player.DisplayName, data.Rebirths), Color3.fromRGB(255, 150, 60), "♻️")
	S.World.Travel(player, data.Worlds.Current, true)
	S.Economy.UpdateLeaderstats(player, data)
	return { Ok = true, Tokens = tokens, Rebirths = data.Rebirths }
end

local function buyShop(player, payload)
	local data = S.PlayerData.Get(player)
	local id = S.AntiExploit.String(payload.Id, 32)
	local item = id and Rebirth.ShopById[id]
	if not item then
		return { Ok = false, Error = "Unknown item" }
	end
	local level = data.RebirthShop[id] or 0
	if level >= item.MaxLevel then
		return { Ok = false, Error = "Max level" }
	end
	local cost = Rebirth.GetShopCost(item, level)
	if not S.PlayerData.Spend(player, "RebirthTokens", cost) then
		return { Ok = false, Error = "Not enough Rebirth Tokens" }
	end
	data.RebirthShop[id] = level + 1
	S.PlayerData.MarkDirty(player, "RebirthShop")
	S.Stats.Invalidate(player)
	return { Ok = true, Level = level + 1 }
end

function RebirthService.Init(registry)
	S = registry
	S.Action.Register("Rebirth", doRebirth, { Rate = 0.5, Burst = 1 })
	S.Action.Register("BuyRebirthItem", buyShop, { Rate = 4, Burst = 6 })
end

function RebirthService.Start()
	fxRemote = Net.Get("Fx")
	S.PlayerData.Loaded:Connect(function(player, data)
		grantMilestones(player, data)
	end)
end

return RebirthService

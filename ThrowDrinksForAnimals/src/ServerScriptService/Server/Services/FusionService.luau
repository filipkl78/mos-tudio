--!nonstrict
-- FusionService: the Fusion Lab. 5 identical animals of a tier fuse into 1 of the next
-- tier: Normal -> Silver -> Golden -> Rainbow -> Cosmic (x6 / x40 / x250 / x1500 income).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Net = require(Shared.Net)

local Animal = Content.Animal

local FusionService = {}
local S
local fxRemote

-- performs one fusion of `key`; returns ok, err, resultTier
local function fuseOnce(player, data, key)
	local id, tier = Animal.ParseKey(key)
	local def = id and Animal.Get(id)
	if not def then
		return false, "Unknown animal"
	end
	if tier >= Animal.MaxTier then
		return false, "Already at max tier"
	end
	if data.Favorites[key] then
		return false, "Unfavorite it to fuse"
	end
	if (data.Animals[key] or 0) < Animal.FuseAmount then
		return false, ("You need %d of them"):format(Animal.FuseAmount)
	end
	local stats = S.Stats.Get(player)
	local cost, currency = Formulas.FusionCost(def, tier + 1, stats.HighestWorld)
	if not S.PlayerData.Spend(player, currency, cost) then
		return false, "Not enough " .. string.lower(currency)
	end
	data.Animals[key] -= Animal.FuseAmount
	if data.Animals[key] <= 0 then
		data.Animals[key] = nil
	end
	local newKey = Animal.Key(id, tier + 1)
	data.Animals[newKey] = (data.Animals[newKey] or 0) + 1
	local entry = data.Index[id]
	if entry then
		entry.T = math.max(entry.T or 0, tier + 1)
	end
	data.Stats.Fusions += 1
	return true, nil, tier + 1
end

local function fuse(player, payload)
	local data = S.PlayerData.Get(player)
	local key = S.AntiExploit.String(payload.Key, 64)
	if not key then
		return { Ok = false, Error = "Invalid animal" }
	end
	local ok, err, newTier = fuseOnce(player, data, key)
	if not ok then
		return { Ok = false, Error = err }
	end
	local id = Animal.ParseKey(key)
	S.PlayerData.MarkDirty(player, "Animals")
	S.PlayerData.MarkDirty(player, "Index")
	S.PlayerData.MarkDirty(player, "Stats")
	S.Stats.Invalidate(player)
	S.Quest.Progress(player, "Fuse", 1)
	fxRemote:FireClient(player, { Type = "Fusion", Id = id, Tier = newTier })
	if newTier >= 3 then
		S.Notify.Announce(("%s fused a %s %s!"):format(player.DisplayName, Animal.GetTier(newTier).Name, Animal.Get(id).Name), Animal.GetTier(newTier).Color, "🧪")
	end
	return { Ok = true, Tier = newTier }
end

-- fuses everything possible (non-favourites), lowest tiers first, max 300 fusions
local function fuseAll(player)
	local data = S.PlayerData.Get(player)
	local total = 0
	local best = nil
	for tier = 0, Animal.MaxTier - 1 do
		local keys = {}
		for key, n in pairs(data.Animals) do
			local _, t = Animal.ParseKey(key)
			if t == tier and n >= Animal.FuseAmount and not data.Favorites[key] then
				table.insert(keys, key)
			end
		end
		for _, key in ipairs(keys) do
			while (data.Animals[key] or 0) >= Animal.FuseAmount and total < 300 do
				local ok, _, newTier = fuseOnce(player, data, key)
				if not ok then
					break
				end
				total += 1
				if not best or newTier > best.Tier then
					best = { Id = Animal.ParseKey(key), Tier = newTier }
				end
			end
		end
	end
	if total == 0 then
		return { Ok = false, Error = "Nothing to fuse (need 5 identical animals)" }
	end
	S.PlayerData.MarkDirty(player, "Animals")
	S.PlayerData.MarkDirty(player, "Index")
	S.PlayerData.MarkDirty(player, "Stats")
	S.Stats.Invalidate(player)
	S.Quest.Progress(player, "Fuse", total)
	if best then
		fxRemote:FireClient(player, { Type = "Fusion", Id = best.Id, Tier = best.Tier, Count = total })
	end
	return { Ok = true, Count = total }
end

function FusionService.Init(registry)
	S = registry
	S.Action.Register("FuseAnimal", fuse, { Rate = 4, Burst = 6 })
	S.Action.Register("FuseAllAnimals", fuseAll, { Rate = 0.5, Burst = 2 })
end

function FusionService.Start()
	fxRemote = Net.Get("Fx")
end

return FusionService

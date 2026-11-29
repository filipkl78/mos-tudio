--!nonstrict
-- AnimalService: the animal collection. Adding catches (with storage limits, auto-sell and
-- "replace worst"), the Index/Bestiary, selling, favourites, showcase and announcements.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)

local Animal = Content.Animal
local Rarity = Content.Rarity

local AnimalService = {}
local S

local function count(data): number
	return Formulas.AnimalCount(data)
end

-- lowest-income non-favourite stack key
local function worstKey(data, highest)
	local wk, wi = nil, math.huge
	for key, n in pairs(data.Animals) do
		if n > 0 and not data.Favorites[key] then
			local id, tier = Animal.ParseKey(key)
			local def = id and Animal.Get(id)
			if def then
				local inc = Animal.GetIncome(def, tier, highest)
				if inc < wi then
					wk, wi = key, inc
				end
			end
		end
	end
	return wk, wi
end

local function removeOne(data, key)
	data.Animals[key] = (data.Animals[key] or 0) - 1
	if data.Animals[key] <= 0 then
		data.Animals[key] = nil
	end
end

local function discover(player, data, def, tier)
	local entry = data.Index[def.Id]
	local isNew = entry == nil
	if isNew then
		entry = { C = 0, T = 0, F = os.time() }
		data.Index[def.Id] = entry
	end
	entry.C += 1
	entry.T = math.max(entry.T or 0, tier)
	if isNew then
		S.Quest.Progress(player, "Species", Formulas.DiscoveredCount(data))
		if def.World >= 1 and def.World <= 10 then
			S.Quest.Progress(player, "WorldSpecies" .. def.World, Formulas.DiscoveredCount(data, def.World))
		end
	end
	S.PlayerData.MarkDirty(player, "Index")
	return isNew
end

-- Adds one animal respecting storage. Returns "Added" | "Replaced" | "Sold"
function AnimalService.Give(player: Player, id: string, tier, source)
	local data = S.PlayerData.Get(player)
	local def = Animal.Get(id)
	if not data or not def then
		return nil
	end
	tier = math.clamp(math.floor(tier or 0), 0, Animal.MaxTier)
	local stats = S.Stats.Get(player)
	local highest = stats.HighestWorld
	local key = Animal.Key(id, tier)
	local result = "Added"
	local soldValue = 0
	local autoSell = data.Settings.AutoSell and data.Settings.AutoSell[def.Rarity] and source == "Throw"
	if autoSell then
		soldValue = Animal.GetSellValue(def, tier, highest) * stats.CashMult
		result = "Sold"
	elseif count(data) < stats.Capacity then
		data.Animals[key] = (data.Animals[key] or 0) + 1
	else
		local wk, wi = worstKey(data, highest)
		local newIncome = Animal.GetIncome(def, tier, highest)
		if wk and data.Settings.ReplaceWorst ~= false and newIncome > wi then
			local wid, wt = Animal.ParseKey(wk)
			soldValue = Animal.GetSellValue(Animal.Get(wid), wt, highest) * stats.CashMult
			removeOne(data, wk)
			data.Animals[key] = (data.Animals[key] or 0) + 1
			result = "Replaced"
		else
			soldValue = Animal.GetSellValue(def, tier, highest) * stats.CashMult
			result = "Sold"
		end
	end
	if soldValue > 0 then
		S.PlayerData.Add(player, "Cash", soldValue, "AnimalSell")
	end
	local isNew = discover(player, data, def, tier)
	S.PlayerData.MarkDirty(player, "Animals")
	S.Stats.Invalidate(player)
	return result, isNew, soldValue
end

-- Batch of catches from a throw. ctx = { World, Zone, Event }
function AnimalService.AddCatches(player: Player, catches, ctx)
	local data = S.PlayerData.Get(player)
	if not data then
		return {}
	end
	local out = {}
	local gems = 0
	for _, c in ipairs(catches) do
		local def = Animal.Get(c.Id)
		if def then
			local result, isNew = AnimalService.Give(player, c.Id, c.Tier, "Throw")
			local r = Rarity.Get(def.Rarity)
			gems += r.GemsOnCatch
			data.Stats.TotalCaught += 1
			if r.Index >= 5 then
				data.Stats.LegendaryCaught += 1
			end
			table.insert(out, { Id = c.Id, Tier = c.Tier, New = isNew, Result = result })
			S.Quest.Progress(player, "Catch", 1, { World = ctx.World, Rarity = def.Rarity })
			if ctx.Event then
				S.Quest.Progress(player, "EventCatch", 1, { Rarity = def.Rarity, EventId = ctx.Event })
			end
			-- announcements
			local tierName = c.Tier > 0 and (Animal.GetTier(c.Tier).Name .. " ") or ""
			if r.Announce == "Global" then
				S.Notify.Global(("%s caught a %s%s %s!"):format(player.DisplayName, tierName, def.Rarity:upper(), def.Name), r.Color, "🌟")
			elseif r.Announce == "Server" then
				S.Notify.Announce(("%s caught a %s%s %s!"):format(player.DisplayName, tierName, def.Rarity, def.Name), r.Color, "✨")
			end
		end
	end
	if gems > 0 then
		S.Reward.AddGems(player, gems)
	end
	S.PlayerData.MarkDirty(player, "Stats")
	return out, gems
end

------------------------------------------------------------------------------------------
-- Actions
------------------------------------------------------------------------------------------
local function sell(player, payload)
	local data = S.PlayerData.Get(player)
	local key = S.AntiExploit.String(payload.Key, 64)
	local amount = S.AntiExploit.Integer(payload.Amount, 1, 1e6) or 1
	if not key or not data.Animals[key] then
		return { Ok = false, Error = "You don't have that animal" }
	end
	if data.Favorites[key] then
		return { Ok = false, Error = "Unfavorite it first" }
	end
	local id, tier = Animal.ParseKey(key)
	local def = id and Animal.Get(id)
	if not def then
		return { Ok = false, Error = "Unknown animal" }
	end
	amount = math.min(amount, data.Animals[key])
	local stats = S.Stats.Get(player)
	local value = Animal.GetSellValue(def, tier, stats.HighestWorld) * stats.CashMult * amount
	data.Animals[key] -= amount
	if data.Animals[key] <= 0 then
		data.Animals[key] = nil
	end
	S.PlayerData.Add(player, "Cash", value, "AnimalSell")
	S.PlayerData.MarkDirty(player, "Animals")
	S.Stats.Invalidate(player)
	return { Ok = true, Value = value }
end

local function sellAll(player, payload)
	local data = S.PlayerData.Get(player)
	local maxRarity = Rarity.Index(S.AntiExploit.String(payload.MaxRarity, 20) or "Rare")
	local stats = S.Stats.Get(player)
	local total, sold = 0, 0
	for key, n in pairs(table.clone(data.Animals)) do
		local id, tier = Animal.ParseKey(key)
		local def = id and Animal.Get(id)
		if def and not data.Favorites[key] and Rarity.Index(def.Rarity) <= maxRarity and tier == 0 then
			total += Animal.GetSellValue(def, tier, stats.HighestWorld) * stats.CashMult * n
			sold += n
			data.Animals[key] = nil
		end
	end
	if sold == 0 then
		return { Ok = false, Error = "Nothing to sell" }
	end
	S.PlayerData.Add(player, "Cash", total, "AnimalSell")
	S.PlayerData.MarkDirty(player, "Animals")
	S.Stats.Invalidate(player)
	return { Ok = true, Value = total, Count = sold }
end

local function favorite(player, payload)
	local data = S.PlayerData.Get(player)
	local key = S.AntiExploit.String(payload.Key, 64)
	if not key or not data.Animals[key] then
		return { Ok = false, Error = "You don't have that animal" }
	end
	data.Favorites[key] = (not data.Favorites[key]) or nil
	S.PlayerData.MarkDirty(player, "Favorites")
	return { Ok = true, Favorite = data.Favorites[key] == true }
end

local function showcase(player, payload)
	local data = S.PlayerData.Get(player)
	local list = {}
	if type(payload.Keys) == "table" then
		for i = 1, math.min(#payload.Keys, 3) do
			local key = S.AntiExploit.String(payload.Keys[i], 64)
			if key and data.Animals[key] then
				table.insert(list, key)
			end
		end
	end
	data.Showcase = list
	S.PlayerData.MarkDirty(player, "Showcase")
	return { Ok = true }
end

local function claimCollection(player, payload)
	local data = S.PlayerData.Get(player)
	local worldKey = S.AntiExploit.Integer(payload.World, 1, 10)
	local pct = S.AntiExploit.Integer(payload.Percent, 1, 100)
	if not worldKey or not pct then
		return { Ok = false, Error = "Invalid" }
	end
	local step
	for _, s in ipairs(Content.Reward.Collection) do
		if s.Percent == pct then
			step = s
		end
	end
	if not step then
		return { Ok = false, Error = "Invalid" }
	end
	local total = #(Content.SpeciesByWorld[worldKey] or {})
	local found = Formulas.DiscoveredCount(data, worldKey)
	if total == 0 or found / total * 100 < pct then
		return { Ok = false, Error = "Discover more species first" }
	end
	local wk = tostring(worldKey)
	data.Collection[wk] = data.Collection[wk] or {}
	if data.Collection[wk][tostring(pct)] then
		return { Ok = false, Error = "Already claimed" }
	end
	data.Collection[wk][tostring(pct)] = true
	S.PlayerData.MarkDirty(player, "Collection")
	local lines = S.Reward.Grant(player, step.Rewards, "Collection")
	table.insert(lines, ("+%d%% permanent cash"):format(math.floor(step.CashBonus * 100)))
	if step.Title then
		S.Cosmetic.Unlock(player, "Titles", step.Title)
	end
	S.Notify.Popup(player, Content.World.Get(worldKey).Name .. " " .. pct .. "% complete!", lines, "📖")
	return { Ok = true }
end

function AnimalService.Init(registry)
	S = registry
	S.Action.Register("SellAnimal", sell, { Rate = 6, Burst = 10 })
	S.Action.Register("SellAllAnimals", sellAll, { Rate = 1, Burst = 2 })
	S.Action.Register("FavoriteAnimal", favorite, { Rate = 6, Burst = 10 })
	S.Action.Register("SetShowcase", showcase, { Rate = 2, Burst = 3 })
	S.Action.Register("ClaimCollection", claimCollection, { Rate = 2, Burst = 4 })
end

function AnimalService.Start() end

AnimalService.Format = Format
return AnimalService

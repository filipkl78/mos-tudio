--!nonstrict
-- DrinkService: buying, upgrading and equipping drinks. The equipped drink is exposed as
-- a character attribute so every client can render it in the player's hand.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)

local Drink = Content.Drink

local DrinkService = {}
local S

local function publish(player: Player, data)
	player:SetAttribute("EquippedDrink", data.Drinks.Equipped)
end

-- grants a drink (rewards / secrets / events); returns true if newly owned
function DrinkService.GiveDrink(player: Player, id: string): boolean
	local data = S.PlayerData.Get(player)
	local def = Drink.Get(id)
	if not data or not def then
		return false
	end
	if data.Drinks.Owned[id] then
		return false
	end
	data.Drinks.Owned[id] = { Level = 0 }
	S.PlayerData.MarkDirty(player, "Drinks")
	return true
end

local function buy(player, payload)
	local data = S.PlayerData.Get(player)
	local id = S.AntiExploit.String(payload.Id, 40)
	local def = id and Drink.Get(id)
	if not def then
		return { Ok = false, Error = "Unknown drink" }
	end
	if data.Drinks.Owned[id] then
		return { Ok = false, Error = "Already owned" }
	end
	if def.Source ~= "Shop" then
		return { Ok = false, Error = "This drink can't be bought here" }
	end
	if not S.World.IsUnlocked(data, def.World) then
		return { Ok = false, Error = "Unlock " .. Content.World.Get(def.World).Name .. " first" }
	end
	local price = Drink.GetPrice(def)
	if not S.PlayerData.Spend(player, "Cash", price) then
		return { Ok = false, Error = "Not enough cash" }
	end
	data.Drinks.Owned[id] = { Level = 0 }
	data.Drinks.Equipped = id
	S.PlayerData.MarkDirty(player, "Drinks")
	publish(player, data)
	return { Ok = true }
end

local function equip(player, payload)
	local data = S.PlayerData.Get(player)
	local id = S.AntiExploit.String(payload.Id, 40)
	if not id or not data.Drinks.Owned[id] then
		return { Ok = false, Error = "You don't own that drink" }
	end
	data.Drinks.Equipped = id
	S.PlayerData.MarkDirty(player, "Drinks")
	publish(player, data)
	return { Ok = true }
end

local function upgrade(player, payload)
	local data = S.PlayerData.Get(player)
	local id = S.AntiExploit.String(payload.Id, 40)
	local owned = id and data.Drinks.Owned[id]
	local def = id and Drink.Get(id)
	if not owned or not def then
		return { Ok = false, Error = "You don't own that drink" }
	end
	if owned.Level >= Drink.MaxLevel then
		return { Ok = false, Error = "Max level" }
	end
	local cost = Drink.GetUpgradeCost(def, owned.Level)
	if def.Source ~= "Shop" then
		-- exclusive drinks scale with your highest world
		local w = Content.World.Get(data.Worlds.HighestEver)
		cost = math.max(cost, w.NextCash * 0.01 * (1.65 ^ owned.Level))
	end
	if not S.PlayerData.Spend(player, "Cash", cost) then
		return { Ok = false, Error = "Not enough cash" }
	end
	owned.Level += 1
	S.PlayerData.MarkDirty(player, "Drinks")
	return { Ok = true, Level = owned.Level }
end

-- equips the drink with the best distance
local function equipBest(player)
	local data = S.PlayerData.Get(player)
	local bestId, bestScore = nil, -1
	for id, o in pairs(data.Drinks.Owned) do
		local def = Drink.Get(id)
		if def then
			local st = Drink.GetStats(def, o.Level, data.Worlds.HighestEver)
			local score = st.DistanceMult * st.PowerMult
			if score > bestScore then
				bestId, bestScore = id, score
			end
		end
	end
	if bestId then
		data.Drinks.Equipped = bestId
		S.PlayerData.MarkDirty(player, "Drinks")
		publish(player, data)
	end
	return { Ok = true, Id = bestId }
end

-- rebirth: keep non-shop drinks (secret/event/exclusive)
function DrinkService.ResetForRebirth(player: Player, keepAll: boolean)
	local data = S.PlayerData.Get(player)
	if keepAll then
		return
	end
	local kept = {}
	for id, o in pairs(data.Drinks.Owned) do
		local def = Drink.Get(id)
		if def and def.Source ~= "Shop" then
			kept[id] = o
		end
	end
	kept[Content.Economy.StartingDrink] = kept[Content.Economy.StartingDrink] or { Level = 0 }
	data.Drinks.Owned = kept
	if not kept[data.Drinks.Equipped] then
		data.Drinks.Equipped = Content.Economy.StartingDrink
	end
	S.PlayerData.MarkDirty(player, "Drinks")
	publish(player, data)
end

function DrinkService.Init(registry)
	S = registry
	S.Action.Register("BuyDrink", buy, { Rate = 3, Burst = 5 })
	S.Action.Register("EquipDrink", equip, { Rate = 4, Burst = 6 })
	S.Action.Register("UpgradeDrink", upgrade, { Rate = 5, Burst = 8 })
	S.Action.Register("EquipBestDrink", equipBest, { Rate = 1, Burst = 2 })
end

function DrinkService.Start()
	S.PlayerData.Loaded:Connect(function(player, data)
		if not data.Drinks.Owned[data.Drinks.Equipped] then
			data.Drinks.Equipped = Content.Economy.StartingDrink
			data.Drinks.Owned[data.Drinks.Equipped] = data.Drinks.Owned[data.Drinks.Equipped] or { Level = 0 }
		end
		publish(player, data)
	end)
end

return DrinkService

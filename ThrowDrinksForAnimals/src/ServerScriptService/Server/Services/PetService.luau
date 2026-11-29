--!nonstrict
-- PetService: eggs, pet inventory, equip / unequip / equip best / auto equip, lock,
-- delete, gem upgrades, XP levels and 3x pet fusion (Normal -> Golden -> Rainbow).
-- Equipped pets are published as a player attribute so all clients render them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Net = require(Shared.Net)

local Pet = Content.Pet
local Rarity = Content.Rarity

local PetService = {}
local S
local fxRemote
local rng = Random.new()

local function inventoryCount(data): number
	local n = 0
	for _ in pairs(data.Pets.Inventory) do
		n += 1
	end
	return n
end
PetService.InventoryCount = inventoryCount

local function publish(player, data)
	local parts = {}
	for _, uid in ipairs(data.Pets.Equipped) do
		local p = data.Pets.Inventory[uid]
		if p then
			table.insert(parts, p.Id .. ":" .. (p.Tier or 0))
		end
	end
	player:SetAttribute("EquippedPets", table.concat(parts, ","))
end
PetService.Publish = publish

local function changed(player, data)
	S.PlayerData.MarkDirty(player, "Pets")
	S.Stats.Invalidate(player)
	publish(player, data)
end

local function newUid(data): string
	local uid = tostring(data.Pets.NextId)
	data.Pets.NextId += 1
	return uid
end

function PetService.GivePet(player: Player, id: string, tier)
	local data = S.PlayerData.Get(player)
	if not data or not Pet.Get(id) then
		return nil
	end
	local uid = newUid(data)
	data.Pets.Inventory[uid] = { Id = id, Tier = tier or 0, Level = 1, XP = 0 }
	changed(player, data)
	return uid
end

local function score(data, inst)
	return Pet.GetScore(Pet.Get(inst.Id), inst.Tier, inst.Level, data.Worlds.HighestEver)
end

local function equipBest(player, data)
	local stats = S.Stats.Get(player)
	local list = {}
	for uid, inst in pairs(data.Pets.Inventory) do
		if Pet.Get(inst.Id) then
			table.insert(list, { uid, score(data, inst) })
		end
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	data.Pets.Equipped = {}
	for i = 1, math.min(stats.PetSlots, #list) do
		table.insert(data.Pets.Equipped, list[i][1])
	end
	changed(player, data)
end

local function isEquipped(data, uid): boolean
	return table.find(data.Pets.Equipped, uid) ~= nil
end

------------------------------------------------------------------------------------------
-- Eggs
------------------------------------------------------------------------------------------
local function rollPet(egg)
	local roll = rng:NextNumber() * 100
	local acc = 0
	for _, p in ipairs(egg.Pets) do
		acc += p.Chance
		if roll <= acc then
			return p.Id
		end
	end
	return egg.Pets[#egg.Pets].Id
end

local function hatch(player, payload)
	local data = S.PlayerData.Get(player)
	local eggId = S.AntiExploit.String(payload.Egg, 40)
	local egg = eggId and Pet.GetEgg(eggId)
	if not egg then
		return { Ok = false, Error = "Unknown egg" }
	end
	local stats = S.Stats.Get(player)
	local count = S.AntiExploit.Integer(payload.Count, 1, 3) or 1
	if count > 1 then
		if not stats.TripleHatch then
			return { Ok = false, Error = "Triple Hatch is unlocked in the Rebirth Shop" }
		end
		count = 3
	end
	local currency = egg.Currency
	if currency == "Cash" and not S.World.IsUnlocked(data, egg.World) then
		return { Ok = false, Error = "Unlock " .. Content.World.Get(egg.World).Name .. " first" }
	end
	if currency == "EventTokens" then
		local ev = S.Event.GetActive()
		if not ev or ev.Id ~= egg.Event then
			return { Ok = false, Error = "This event is not active" }
		end
		currency = "Event:" .. ev.Id
	end
	if inventoryCount(data) + count > stats.PetStorage then
		return { Ok = false, Error = "Pet storage full! Delete or fuse pets." }
	end
	local cost = Pet.GetEggCost(egg) * count
	if not S.PlayerData.Spend(player, currency, cost) then
		return { Ok = false, Error = "Not enough " .. (currency == "Cash" and "cash" or (currency == "Gems" and "gems" or "event tokens")) }
	end
	local results = {}
	for _ = 1, count do
		local id = rollPet(egg)
		local uid = newUid(data)
		data.Pets.Inventory[uid] = { Id = id, Tier = 0, Level = 1, XP = 0 }
		table.insert(results, { Uid = uid, Id = id })
		local def = Pet.Get(id)
		local r = Rarity.Get(def.Rarity)
		if r.Index >= 6 then
			S.Notify.Announce(("%s hatched a %s %s!"):format(player.DisplayName, def.Rarity, def.Name), r.Color, "🥚")
		end
	end
	data.Stats.EggsHatched += count
	S.PlayerData.MarkDirty(player, "Stats")
	S.Quest.Progress(player, "Hatch", count)
	if data.Settings.AutoEquipPets then
		equipBest(player, data)
	else
		changed(player, data)
	end
	return { Ok = true, Pets = results, Egg = eggId }
end

------------------------------------------------------------------------------------------
-- Inventory actions
------------------------------------------------------------------------------------------
local function getUid(data, payload)
	local uid = S.AntiExploit.String(payload.Uid, 12)
	if uid and data.Pets.Inventory[uid] then
		return uid, data.Pets.Inventory[uid]
	end
	return nil
end

local function equip(player, payload)
	local data = S.PlayerData.Get(player)
	local uid = getUid(data, payload)
	if not uid then
		return { Ok = false, Error = "Pet not found" }
	end
	if isEquipped(data, uid) then
		return { Ok = true }
	end
	if #data.Pets.Equipped >= S.Stats.Get(player).PetSlots then
		return { Ok = false, Error = "All pet slots are full" }
	end
	table.insert(data.Pets.Equipped, uid)
	changed(player, data)
	return { Ok = true }
end

local function unequip(player, payload)
	local data = S.PlayerData.Get(player)
	local uid = getUid(data, payload)
	local idx = uid and table.find(data.Pets.Equipped, uid)
	if idx then
		table.remove(data.Pets.Equipped, idx)
		changed(player, data)
	end
	return { Ok = true }
end

local function unequipAll(player)
	local data = S.PlayerData.Get(player)
	data.Pets.Equipped = {}
	changed(player, data)
	return { Ok = true }
end

local function lock(player, payload)
	local data = S.PlayerData.Get(player)
	local uid, inst = getUid(data, payload)
	if not uid then
		return { Ok = false, Error = "Pet not found" }
	end
	inst.Locked = (not inst.Locked) or nil
	changed(player, data)
	return { Ok = true, Locked = inst.Locked == true }
end

local function delete(player, payload)
	local data = S.PlayerData.Get(player)
	local uids = type(payload.Uids) == "table" and payload.Uids or { payload.Uid }
	local removed = 0
	for i = 1, math.min(#uids, 100) do
		local uid = S.AntiExploit.String(uids[i], 12)
		local inst = uid and data.Pets.Inventory[uid]
		if inst and not inst.Locked and not (S.Trade and S.Trade.IsPetInTrade(player, uid)) then
			data.Pets.Inventory[uid] = nil
			local idx = table.find(data.Pets.Equipped, uid)
			if idx then
				table.remove(data.Pets.Equipped, idx)
			end
			removed += 1
		end
	end
	if removed == 0 then
		return { Ok = false, Error = "Nothing deleted (locked pets are protected)" }
	end
	changed(player, data)
	return { Ok = true, Count = removed }
end

local function upgradePet(player, payload)
	local data = S.PlayerData.Get(player)
	local uid, inst = getUid(data, payload)
	if not uid then
		return { Ok = false, Error = "Pet not found" }
	end
	if inst.Level >= Pet.MaxLevel then
		return { Ok = false, Error = "Max level" }
	end
	local cost = Pet.GemLevelCost(inst.Level)
	if not S.PlayerData.Spend(player, "Gems", cost) then
		return { Ok = false, Error = "Not enough gems" }
	end
	inst.Level += 1
	inst.XP = 0
	changed(player, data)
	return { Ok = true, Level = inst.Level }
end

-- fuse 3 identical pets (same id + tier) into one of the next tier
local function fusePets(player, payload)
	local data = S.PlayerData.Get(player)
	local uid, inst = getUid(data, payload)
	if not uid then
		return { Ok = false, Error = "Pet not found" }
	end
	if inst.Tier >= Pet.MaxTier then
		return { Ok = false, Error = "Already Rainbow" }
	end
	local matches = { uid }
	for otherUid, other in pairs(data.Pets.Inventory) do
		if #matches >= Pet.FuseAmount then
			break
		end
		if otherUid ~= uid and other.Id == inst.Id and other.Tier == inst.Tier and not other.Locked
			and not (S.Trade and S.Trade.IsPetInTrade(player, otherUid)) then
			table.insert(matches, otherUid)
		end
	end
	if #matches < Pet.FuseAmount then
		return { Ok = false, Error = ("You need %d identical pets"):format(Pet.FuseAmount) }
	end
	local bestLevel = 1
	for _, u in ipairs(matches) do
		bestLevel = math.max(bestLevel, data.Pets.Inventory[u].Level or 1)
		data.Pets.Inventory[u] = nil
		local idx = table.find(data.Pets.Equipped, u)
		if idx then
			table.remove(data.Pets.Equipped, idx)
		end
	end
	local newUidStr = newUid(data)
	data.Pets.Inventory[newUidStr] = { Id = inst.Id, Tier = inst.Tier + 1, Level = bestLevel, XP = 0 }
	if data.Settings.AutoEquipPets then
		equipBest(player, data)
	else
		changed(player, data)
	end
	fxRemote:FireClient(player, { Type = "PetFusion", Id = inst.Id, Tier = inst.Tier + 1 })
	return { Ok = true, Uid = newUidStr }
end

local function equipBestAction(player)
	equipBest(player, S.PlayerData.Get(player))
	return { Ok = true }
end

-- XP for equipped pets (from throws and training)
function PetService.AddXP(player: Player, amount: number)
	local data = S.PlayerData.Get(player)
	if not data then
		return
	end
	local leveled = false
	for _, uid in ipairs(data.Pets.Equipped) do
		local inst = data.Pets.Inventory[uid]
		if inst and inst.Level < Pet.MaxLevel then
			inst.XP = (inst.XP or 0) + amount
			local need = Pet.XPForLevel(inst.Level)
			if inst.XP >= need then
				inst.XP -= need
				inst.Level += 1
				leveled = true
				S.Notify.Toast(player, Pet.Get(inst.Id).Name .. " reached level " .. inst.Level .. "!", "Success", "🐾")
			end
		end
	end
	if leveled then
		changed(player, data)
	end
end

function PetService.Init(registry)
	S = registry
	S.Action.Register("HatchEgg", hatch, { Rate = 2, Burst = 3 })
	S.Action.Register("EquipPet", equip, { Rate = 6, Burst = 10 })
	S.Action.Register("UnequipPet", unequip, { Rate = 6, Burst = 10 })
	S.Action.Register("UnequipAllPets", unequipAll, { Rate = 2, Burst = 3 })
	S.Action.Register("EquipBestPets", equipBestAction, { Rate = 1, Burst = 3 })
	S.Action.Register("LockPet", lock, { Rate = 6, Burst = 10 })
	S.Action.Register("DeletePets", delete, { Rate = 3, Burst = 5 })
	S.Action.Register("UpgradePet", upgradePet, { Rate = 5, Burst = 8 })
	S.Action.Register("FusePets", fusePets, { Rate = 2, Burst = 4 })
end

function PetService.Start()
	fxRemote = Net.Get("Fx")
	S.PlayerData.Loaded:Connect(function(player, data)
		-- drop equipped uids that no longer exist / exceed slots
		local valid = {}
		local slots = S.Stats.Get(player).PetSlots
		for _, uid in ipairs(data.Pets.Equipped) do
			if data.Pets.Inventory[uid] and #valid < slots and not table.find(valid, uid) then
				table.insert(valid, uid)
			end
		end
		data.Pets.Equipped = valid
		publish(player, data)
	end)
end

return PetService

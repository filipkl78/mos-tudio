--!strict
--[[
	PetInventory
	Explorer: ServerScriptService > Modules > PetInventory

	Czysta logika ekwipunku petów operująca na tabeli profilu (data.Pets).
	Nie korzysta z sieci ani instancji - dzięki temu jest łatwa do testowania.
	Każda funkcja zwraca (sukces, kodBłędu?) - kody są tłumaczone na komunikaty po stronie klienta.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local PetConfig = require(Config:WaitForChild("PetConfig"))
local RarityConfig = require(Config:WaitForChild("RarityConfig"))

type PetEntry = {
	Id: string,
	Locked: boolean,
	Equipped: boolean,
	Time: number,
}

type InventoryData = {
	Pets: { [string]: PetEntry },
	NextPetUid: number,
}

export type ClientPet = {
	Uid: string,
	Id: string,
	Locked: boolean,
	Equipped: boolean,
}

export type EquippedPet = {
	Uid: string,
	Id: string,
}

local PetInventory = {}

local function uidNumber(uid: string): number
	return tonumber(string.match(uid, "^P(%d+)$")) or 0
end

local function sortByUid(a: string, b: string): boolean
	return uidNumber(a) < uidNumber(b)
end

function PetInventory.Count(data: InventoryData): number
	local count = 0
	for _ in data.Pets do
		count += 1
	end
	return count
end

function PetInventory.EquippedCount(data: InventoryData): number
	local count = 0
	for _, pet in data.Pets do
		if pet.Equipped then
			count += 1
		end
	end
	return count
end

function PetInventory.HasSpace(data: InventoryData, amount: number, maxInventory: number): boolean
	return PetInventory.Count(data) + amount <= maxInventory
end

function PetInventory.Get(data: InventoryData, uid: string): PetEntry?
	return data.Pets[uid]
end

function PetInventory.Add(data: InventoryData, petId: string, timestamp: number?): string
	local uid = "P" .. tostring(data.NextPetUid)
	data.NextPetUid += 1
	data.Pets[uid] = {
		Id = petId,
		Locked = false,
		Equipped = false,
		Time = timestamp or os.time(),
	}
	return uid
end

function PetInventory.Delete(data: InventoryData, uid: string): (boolean, string?)
	local pet = data.Pets[uid]
	if not pet then
		return false, "PetNotFound"
	end
	if pet.Locked then
		return false, "PetLocked"
	end
	data.Pets[uid] = nil
	return true, nil
end

function PetInventory.SetLocked(data: InventoryData, uid: string, locked: boolean): (boolean, string?)
	local pet = data.Pets[uid]
	if not pet then
		return false, "PetNotFound"
	end
	pet.Locked = locked
	return true, nil
end

function PetInventory.Equip(data: InventoryData, uid: string, maxEquipped: number): (boolean, string?)
	local pet = data.Pets[uid]
	if not pet then
		return false, "PetNotFound"
	end
	if not PetConfig.IsValid(pet.Id) then
		return false, "UnknownPet"
	end
	if pet.Equipped then
		return true, nil
	end
	if PetInventory.EquippedCount(data) >= maxEquipped then
		return false, "EquipLimit"
	end
	pet.Equipped = true
	return true, nil
end

function PetInventory.Unequip(data: InventoryData, uid: string): (boolean, string?)
	local pet = data.Pets[uid]
	if not pet then
		return false, "PetNotFound"
	end
	pet.Equipped = false
	return true, nil
end

function PetInventory.UnequipAll(data: InventoryData): number
	local count = 0
	for _, pet in data.Pets do
		if pet.Equipped then
			pet.Equipped = false
			count += 1
		end
	end
	return count
end

-- Zakłada najlepsze pety: najwyższy mnożnik, potem rzadkość, potem najstarszy.
function PetInventory.EquipBest(data: InventoryData, maxEquipped: number): number
	local candidates: { string } = {}
	for uid, pet in data.Pets do
		if PetConfig.IsValid(pet.Id) then
			table.insert(candidates, uid)
		end
	end
	table.sort(candidates, function(a, b)
		local petA = PetConfig.Get(data.Pets[a].Id) :: PetConfig.PetDefinition
		local petB = PetConfig.Get(data.Pets[b].Id) :: PetConfig.PetDefinition
		if petA.Multiplier ~= petB.Multiplier then
			return petA.Multiplier > petB.Multiplier
		end
		local rarityA, rarityB = RarityConfig.GetOrder(petA.Rarity), RarityConfig.GetOrder(petB.Rarity)
		if rarityA ~= rarityB then
			return rarityA > rarityB
		end
		return uidNumber(a) < uidNumber(b)
	end)

	PetInventory.UnequipAll(data)
	local equipped = 0
	for index = 1, math.min(maxEquipped, #candidates) do
		data.Pets[candidates[index]].Equipped = true
		equipped += 1
	end
	return equipped
end

-- Założone pety w stałej kolejności (wg uid) - kolejność ustawienia za graczem.
function PetInventory.GetEquipped(data: InventoryData): { EquippedPet }
	local uids: { string } = {}
	for uid, pet in data.Pets do
		if pet.Equipped and PetConfig.IsValid(pet.Id) then
			table.insert(uids, uid)
		end
	end
	table.sort(uids, sortByUid)
	local result: { EquippedPet } = {}
	for _, uid in uids do
		table.insert(result, { Uid = uid, Id = data.Pets[uid].Id })
	end
	return result
end

function PetInventory.GetEquippedIds(data: InventoryData): { string }
	local ids: { string } = {}
	for _, entry in PetInventory.GetEquipped(data) do
		table.insert(ids, entry.Id)
	end
	return ids
end

-- Lista dla klienta (tylko pety znane konfiguracji).
function PetInventory.ToClientList(data: InventoryData): { ClientPet }
	local uids: { string } = {}
	for uid, pet in data.Pets do
		if PetConfig.IsValid(pet.Id) then
			table.insert(uids, uid)
		end
	end
	table.sort(uids, sortByUid)
	local list: { ClientPet } = {}
	for _, uid in uids do
		local pet = data.Pets[uid]
		table.insert(list, {
			Uid = uid,
			Id = pet.Id,
			Locked = pet.Locked,
			Equipped = pet.Equipped,
		})
	end
	return list
end

return PetInventory

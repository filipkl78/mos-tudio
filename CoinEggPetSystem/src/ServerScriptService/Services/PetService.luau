--[[
	PetService
	Explorer: ServerScriptService > Services > PetService

	Obsługa ekwipunku petów: Equip, Unequip, Lock, Unlock, Delete, EquipBest, UnequipAll.
	Każde żądanie klienta jest walidowane (typy, limit wywołań, własność peta, blokady).
	Po zmianie:
	- InventoryChanged -> pełna lista petów do klienta,
	- atrybut gracza "EquippedPets" (JSON) -> wszyscy klienci renderują pety podążające za graczem,
	- MultiplierService przelicza mnożniki.
]]

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PetConfig = require(Shared.Config.PetConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Modules.Remotes)

local PetInventory = require(ServerScriptService.Modules.PetInventory)
local RateLimiter = require(ServerScriptService.Modules.RateLimiter)
local Validation = require(ServerScriptService.Modules.Validation)
local DataService = require(script.Parent.DataService)
local MultiplierService = require(script.Parent.MultiplierService)

local PetService = {}

local limiter = RateLimiter.new(GameConfig.RateLimits.PetAction.Rate, GameConfig.RateLimits.PetAction.Burst)
local inventoryChanged: RemoteEvent

type Result = { Ok: boolean, Error: string? }

local function fail(code: string): Result
	return { Ok = false, Error = code }
end

local function updateEquippedAttribute(player: Player, data)
	local payload = {}
	for _, entry in PetInventory.GetEquipped(data) do
		table.insert(payload, { u = entry.Uid, p = entry.Id })
	end
	player:SetAttribute("EquippedPets", HttpService:JSONEncode(payload))
end

-- Wysyła ekwipunek do klienta, aktualizuje pety w świecie i mnożniki.
function PetService:Sync(player: Player)
	local data = DataService:GetData(player)
	if not data then
		return
	end
	updateEquippedAttribute(player, data)
	MultiplierService:Refresh(player)
	inventoryChanged:FireClient(player, PetInventory.ToClientList(data))
end

function PetService:Serialize(player: Player)
	local data = DataService:GetData(player)
	return if data then PetInventory.ToClientList(data) else {}
end

local function handleAction(player: Player, action: any, uid: any): Result
	if not limiter:Check(player) then
		return fail("TooFast")
	end
	if type(action) ~= "string" then
		return fail("InvalidRequest")
	end
	local data = DataService:GetData(player)
	if not data then
		return fail("NotLoaded")
	end

	local needsUid = action == "Equip" or action == "Unequip" or action == "Lock" or action == "Unlock" or action == "Delete"
	if needsUid and not Validation.IsPetUid(uid) then
		return fail("PetNotFound")
	end

	local ok, err = false, nil
	if action == "Equip" then
		ok, err = PetInventory.Equip(data, uid, PetConfig.MaxEquipped)
	elseif action == "Unequip" then
		ok, err = PetInventory.Unequip(data, uid)
	elseif action == "Lock" then
		ok, err = PetInventory.SetLocked(data, uid, true)
	elseif action == "Unlock" then
		ok, err = PetInventory.SetLocked(data, uid, false)
	elseif action == "Delete" then
		ok, err = PetInventory.Delete(data, uid)
		if ok then
			data.Stats.PetsDeleted += 1
		end
	elseif action == "EquipBest" then
		PetInventory.EquipBest(data, PetConfig.MaxEquipped)
		ok = true
	elseif action == "UnequipAll" then
		PetInventory.UnequipAll(data)
		ok = true
	else
		return fail("InvalidRequest")
	end

	if ok then
		PetService:Sync(player)
	end
	return { Ok = ok, Error = err }
end

function PetService:Init()
	inventoryChanged = Remotes.Event("InventoryChanged")
	Remotes.Function("PetAction").OnServerInvoke = handleAction
	DataService.ProfileLoaded:Connect(function(player: Player, profile)
		updateEquippedAttribute(player, profile.Data)
	end)
	Players.PlayerRemoving:Connect(function(player)
		RateLimiter.RemovePlayer(player)
	end)
end

return PetService

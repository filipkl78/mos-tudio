--[[
	ClientData
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > ClientData

	Lokalna kopia stanu gracza (TYLKO do wyświetlania). Wszystkie zmiany przychodzą z serwera.
	Pozostałe kontrolery nasłuchują sygnałów zamiast samodzielnie podłączać RemoteEventy.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Modules.Signal)
local Remotes = require(Shared.Modules.Remotes)
local CurrencyConfig = require(Shared.Config.CurrencyConfig)
local PetConfig = require(Shared.Config.PetConfig)

export type ClientPet = {
	Uid: string,
	Id: string,
	Locked: boolean,
	Equipped: boolean,
}

local ClientData = {}

ClientData.Currencies = {} :: { [string]: number }
ClientData.Pets = {} :: { ClientPet }
ClientData.PetsByUid = {} :: { [string]: ClientPet }
ClientData.Settings = {
	SkipAnimation = false,
	ShowOtherPets = true,
	SoundEffects = true,
	AutoDelete = {} :: { [string]: boolean },
}
ClientData.Multipliers = { Pets = 1, Gamepass = 1, Event = 1, Overall = 1, Total = {} :: { [string]: number } }
ClientData.MaxEquipped = PetConfig.MaxEquipped
ClientData.MaxInventory = PetConfig.MaxInventory
ClientData.HatchPasses = {} :: { [string]: { Id: number, Owned: boolean } }
ClientData.CanSave = true
ClientData.Loaded = false

ClientData.CurrencyChanged = Signal.new() -- (currencyId, amount, delta, source)
ClientData.InventoryChanged = Signal.new() -- ()
ClientData.SettingsChanged = Signal.new() -- (settings)
ClientData.MultipliersChanged = Signal.new() -- (snapshot)

local function setPets(list: any)
	local pets: { ClientPet } = {}
	local byUid: { [string]: ClientPet } = {}
	if type(list) == "table" then
		for _, entry in list do
			if type(entry) == "table" and type(entry.Uid) == "string" and PetConfig.IsValid(entry.Id) then
				local pet: ClientPet = {
					Uid = entry.Uid,
					Id = entry.Id,
					Locked = entry.Locked == true,
					Equipped = entry.Equipped == true,
				}
				table.insert(pets, pet)
				byUid[pet.Uid] = pet
			end
		end
	end
	ClientData.Pets = pets
	ClientData.PetsByUid = byUid
end

local function setSettings(settings: any)
	if type(settings) ~= "table" then
		return
	end
	for _, key in { "SkipAnimation", "ShowOtherPets", "SoundEffects" } do
		if type(settings[key]) == "boolean" then
			(ClientData.Settings :: any)[key] = settings[key]
		end
	end
	if type(settings.AutoDelete) == "table" then
		ClientData.Settings.AutoDelete = table.clone(settings.AutoDelete)
	end
end

local function setMultipliers(snapshot: any)
	if type(snapshot) == "table" and type(snapshot.Overall) == "number" then
		ClientData.Multipliers = snapshot
	end
end

function ClientData.Init(snapshot: any)
	for _, currencyId in CurrencyConfig.Order do
		local amount = snapshot.Currencies and snapshot.Currencies[currencyId]
		ClientData.Currencies[currencyId] = if type(amount) == "number" then amount else 0
	end
	setPets(snapshot.Pets)
	setSettings(snapshot.Settings)
	setMultipliers(snapshot.Multipliers)
	ClientData.MaxEquipped = snapshot.MaxEquipped or PetConfig.MaxEquipped
	ClientData.MaxInventory = snapshot.MaxInventory or PetConfig.MaxInventory
	ClientData.HatchPasses = snapshot.HatchPasses or {}
	ClientData.CanSave = snapshot.CanSave ~= false
	ClientData.Loaded = true

	Remotes.Event("CurrencyChanged").OnClientEvent:Connect(function(currencyId, amount, delta, source)
		if not CurrencyConfig.IsValid(currencyId) or type(amount) ~= "number" then
			return
		end
		ClientData.Currencies[currencyId] = amount
		ClientData.CurrencyChanged:Fire(currencyId, amount, delta or 0, source)
	end)

	Remotes.Event("InventoryChanged").OnClientEvent:Connect(function(list)
		setPets(list)
		ClientData.InventoryChanged:Fire()
	end)

	Remotes.Event("MultipliersChanged").OnClientEvent:Connect(function(snapshotData)
		setMultipliers(snapshotData)
		ClientData.MultipliersChanged:Fire(ClientData.Multipliers)
	end)

	Remotes.Event("SettingsChanged").OnClientEvent:Connect(function(settings)
		setSettings(settings)
		ClientData.SettingsChanged:Fire(ClientData.Settings)
	end)
end

function ClientData.GetCurrency(currencyId: string): number
	return ClientData.Currencies[currencyId] or 0
end

function ClientData.CanAfford(currencyId: string, amount: number): boolean
	return ClientData.GetCurrency(currencyId) >= amount
end

function ClientData.PetCount(): number
	return #ClientData.Pets
end

function ClientData.EquippedCount(): number
	local count = 0
	for _, pet in ClientData.Pets do
		if pet.Equipped then
			count += 1
		end
	end
	return count
end

function ClientData.OwnsHatchPass(key: string): boolean
	local pass = ClientData.HatchPasses[key]
	if not pass then
		return true
	end
	return pass.Id == 0 or pass.Owned == true
end

-- Wysyła zmianę ustawienia na serwer. Interfejs aktualizuje się od razu (optymistycznie)
-- i wraca do stanu z serwera, jeśli serwer odrzuci zmianę.
function ClientData.UpdateSetting(key: string, value: boolean, subKey: string?): (boolean, string?)
	local previous = table.clone(ClientData.Settings)
	previous.AutoDelete = table.clone(ClientData.Settings.AutoDelete)
	if key == "AutoDelete" and subKey then
		ClientData.Settings.AutoDelete[subKey] = value
	else
		(ClientData.Settings :: any)[key] = value
	end
	ClientData.SettingsChanged:Fire(ClientData.Settings)

	local ok, result = pcall(function()
		return Remotes.Function("UpdateSetting"):InvokeServer(key, value, subKey)
	end)
	if ok and type(result) == "table" then
		if result.Settings then
			setSettings(result.Settings)
		end
		ClientData.SettingsChanged:Fire(ClientData.Settings)
		return result.Ok == true, result.Error
	end
	ClientData.Settings = previous
	ClientData.SettingsChanged:Fire(ClientData.Settings)
	return false, "Network"
end

return ClientData

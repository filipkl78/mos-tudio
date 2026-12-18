--!strict
--[[
	DataTemplate
	Explorer: ServerScriptService > Modules > DataTemplate

	Domyślny profil gracza, wersjonowanie danych i migracje.
	Reconcile() przyjmuje DOWOLNE dane z DataStore (również uszkodzone lub stare)
	i zwraca poprawny, kompletny profil - brakujące pola są uzupełniane, złe typy odrzucane.

	Zmiana struktury danych:
	1. Zwiększ DataTemplate.Version.
	2. Dodaj funkcję Migrations[staraWersja], która przekształca stare dane.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CurrencyConfig = require(Config:WaitForChild("CurrencyConfig"))
local RarityConfig = require(Config:WaitForChild("RarityConfig"))
local PetConfig = require(Config:WaitForChild("PetConfig"))

export type PetEntry = {
	Id: string,
	Locked: boolean,
	Equipped: boolean,
	Time: number,
}

export type Settings = {
	SkipAnimation: boolean,
	ShowOtherPets: boolean,
	SoundEffects: boolean,
	AutoDelete: { [string]: boolean },
}

export type Stats = {
	EggsOpened: number,
	PetsHatched: number,
	PetsDeleted: number,
	CoinsCollected: number,
	Earned: { [string]: number },
}

export type PlayerData = {
	Version: number,
	Currencies: { [string]: number },
	Pets: { [string]: PetEntry },
	NextPetUid: number,
	Settings: Settings,
	Stats: Stats,
	CreatedAt: number,
}

local DataTemplate = {}

DataTemplate.Version = 1

local MAX_UID_LENGTH = 24

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function sanitizeCount(value: any): number
	if not isFiniteNumber(value) or value < 0 then
		return 0
	end
	return math.floor(value)
end

local function sanitizeAmount(value: any, max: number): number
	if not isFiniteNumber(value) then
		return 0
	end
	return math.clamp(math.floor(value), 0, max)
end

local function uidNumber(uid: string): number
	return tonumber(string.match(uid, "^P(%d+)$")) or 0
end
DataTemplate.UidNumber = uidNumber

function DataTemplate.CreateDefault(): PlayerData
	local currencies: { [string]: number } = {}
	local earned: { [string]: number } = {}
	for currencyId, definition in CurrencyConfig.Currencies :: { [string]: CurrencyConfig.CurrencyDefinition } do
		currencies[currencyId] = definition.StartingAmount
		earned[currencyId] = 0
	end

	local autoDelete: { [string]: boolean } = {}
	for _, rarityId in RarityConfig.Order do
		autoDelete[rarityId] = false
	end

	return {
		Version = DataTemplate.Version,
		Currencies = currencies,
		Pets = {},
		NextPetUid = 1,
		Settings = {
			SkipAnimation = false,
			ShowOtherPets = true,
			SoundEffects = true,
			AutoDelete = autoDelete,
		},
		Stats = {
			EggsOpened = 0,
			PetsHatched = 0,
			PetsDeleted = 0,
			CoinsCollected = 0,
			Earned = earned,
		},
		CreatedAt = os.time(),
	}
end

-- Migrations[v]: dane w wersji v -> dane w wersji v + 1.
local Migrations: { [number]: (any) -> any } = {
	[0] = function(old: any): any
		-- Dane sprzed wersjonowania mają tę samą strukturę - brak zmian.
		return old
	end,
}

-- Zwraca (poprawny profil, czy profil jest nowy).
function DataTemplate.Reconcile(stored: any): (PlayerData, boolean)
	local data = DataTemplate.CreateDefault()
	if type(stored) ~= "table" then
		return data, true
	end

	local version = if isFiniteNumber(stored.Version) then math.floor(stored.Version) else 0
	if version > DataTemplate.Version then
		warn(`[DataTemplate] Stored data version {version} is newer than {DataTemplate.Version}; unknown fields are ignored`)
	end
	for fromVersion = math.max(version, 0), DataTemplate.Version - 1 do
		local migrate = Migrations[fromVersion]
		if migrate then
			stored = migrate(stored)
			if type(stored) ~= "table" then
				return data, true
			end
		end
	end

	-- Waluty
	if type(stored.Currencies) == "table" then
		for currencyId, definition in CurrencyConfig.Currencies :: { [string]: CurrencyConfig.CurrencyDefinition } do
			data.Currencies[currencyId] = sanitizeAmount(stored.Currencies[currencyId], definition.MaxAmount)
		end
	end

	-- Pety
	local highestUid = 0
	if type(stored.Pets) == "table" then
		for uid, pet in stored.Pets do
			if
				type(uid) == "string"
				and #uid <= MAX_UID_LENGTH
				and string.match(uid, "^P%d+$")
				and type(pet) == "table"
				and type(pet.Id) == "string"
			then
				data.Pets[uid] = {
					Id = pet.Id,
					Locked = pet.Locked == true,
					-- pety usunięte z konfiguracji zostają zachowane, ale nie mogą być założone
					Equipped = pet.Equipped == true and PetConfig.IsValid(pet.Id),
					Time = if isFiniteNumber(pet.Time) then pet.Time else 0,
				}
				highestUid = math.max(highestUid, uidNumber(uid))
			end
		end
	end
	local storedNext = if isFiniteNumber(stored.NextPetUid) then math.floor(stored.NextPetUid) else 1
	data.NextPetUid = math.max(storedNext, highestUid + 1, 1)

	-- Limit założonych petów (np. po zmniejszeniu MaxEquipped w konfiguracji)
	local equipped: { string } = {}
	for uid, pet in data.Pets do
		if pet.Equipped then
			table.insert(equipped, uid)
		end
	end
	if #equipped > PetConfig.MaxEquipped then
		table.sort(equipped, function(a, b)
			return uidNumber(a) < uidNumber(b)
		end)
		for index = PetConfig.MaxEquipped + 1, #equipped do
			data.Pets[equipped[index]].Equipped = false
		end
	end

	-- Ustawienia
	local storedSettings = stored.Settings
	if type(storedSettings) == "table" then
		if type(storedSettings.SkipAnimation) == "boolean" then
			data.Settings.SkipAnimation = storedSettings.SkipAnimation
		end
		if type(storedSettings.ShowOtherPets) == "boolean" then
			data.Settings.ShowOtherPets = storedSettings.ShowOtherPets
		end
		if type(storedSettings.SoundEffects) == "boolean" then
			data.Settings.SoundEffects = storedSettings.SoundEffects
		end
		if type(storedSettings.AutoDelete) == "table" then
			for rarityId in data.Settings.AutoDelete do
				local rarity = RarityConfig.Get(rarityId)
				data.Settings.AutoDelete[rarityId] = storedSettings.AutoDelete[rarityId] == true
					and rarity ~= nil
					and rarity.CanAutoDelete
			end
		end
	end

	-- Statystyki
	local storedStats = stored.Stats
	if type(storedStats) == "table" then
		data.Stats.EggsOpened = sanitizeCount(storedStats.EggsOpened)
		data.Stats.PetsHatched = sanitizeCount(storedStats.PetsHatched)
		data.Stats.PetsDeleted = sanitizeCount(storedStats.PetsDeleted)
		data.Stats.CoinsCollected = sanitizeCount(storedStats.CoinsCollected)
		if type(storedStats.Earned) == "table" then
			for currencyId in data.Stats.Earned do
				data.Stats.Earned[currencyId] = sanitizeCount(storedStats.Earned[currencyId])
			end
		end
	end

	if isFiniteNumber(stored.CreatedAt) then
		data.CreatedAt = stored.CreatedAt
	end

	return data, false
end

-- Kopia danych do zapisu w DataStore (tylko pola profilu + blokada sesji).
function DataTemplate.ForSave(data: PlayerData, sessionLock: { Id: string, Time: number }?): { [string]: any }
	local pets: { [string]: any } = {}
	for uid, pet in data.Pets do
		pets[uid] = { Id = pet.Id, Locked = pet.Locked, Equipped = pet.Equipped, Time = pet.Time }
	end
	return {
		Version = DataTemplate.Version,
		Currencies = table.clone(data.Currencies),
		Pets = pets,
		NextPetUid = data.NextPetUid,
		Settings = {
			SkipAnimation = data.Settings.SkipAnimation,
			ShowOtherPets = data.Settings.ShowOtherPets,
			SoundEffects = data.Settings.SoundEffects,
			AutoDelete = table.clone(data.Settings.AutoDelete),
		},
		Stats = {
			EggsOpened = data.Stats.EggsOpened,
			PetsHatched = data.Stats.PetsHatched,
			PetsDeleted = data.Stats.PetsDeleted,
			CoinsCollected = data.Stats.CoinsCollected,
			Earned = table.clone(data.Stats.Earned),
		},
		CreatedAt = data.CreatedAt,
		SessionLock = if sessionLock then { Id = sessionLock.Id, Time = sessionLock.Time } else nil,
	}
end

function DataTemplate.CopySettings(settings: Settings): Settings
	return {
		SkipAnimation = settings.SkipAnimation,
		ShowOtherPets = settings.ShowOtherPets,
		SoundEffects = settings.SoundEffects,
		AutoDelete = table.clone(settings.AutoDelete),
	}
end

return DataTemplate

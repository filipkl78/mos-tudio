--[[
	DataService
	Explorer: ServerScriptService > Services > DataService

	Wczytywanie i zapisywanie profili graczy przez DataStoreService.

	Zabezpieczenia:
	- UpdateAsync (zamiast SetAsync) - zapis zawsze operuje na aktualnej wersji danych.
	- Blokada sesji (SessionLock): profil jest "własnością" jednego serwera. Gdy gracz szybko
	  przeskoczy na inny serwer, nowy serwer czeka, aż stary zapisze i zwolni dane.
	  Chroni to przed duplikowaniem walut i petów (klasyczny exploit "server hop").
	- Ponawianie prób z odstępami, autozapis co GameConfig.Data.AutoSaveInterval,
	  zapis przy wyjściu gracza i przy zamykaniu serwera (BindToClose).
	- Gdy DataStore jest niedostępny (np. Studio bez "Enable Studio Access to API Services"),
	  gracz dostaje profil tymczasowy, który NIE jest zapisywany - nigdy nie nadpiszemy
	  prawdziwych danych pustym profilem.
]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local CurrencyConfig = require(Shared.Config.CurrencyConfig)
local Signal = require(Shared.Modules.Signal)
local DataTemplate = require(ServerScriptService.Modules.DataTemplate)

export type Profile = {
	Player: Player,
	Key: string,
	Data: DataTemplate.PlayerData,
	CanSave: boolean,
	IsNew: boolean,
	Released: boolean,
	Saving: boolean,
	LastSaved: number,
}

local DataService = {}

-- (player, profile) - profil wczytany i gotowy
DataService.ProfileLoaded = Signal.new()

local DATA = GameConfig.Data
local SESSION_ID = if game.JobId ~= "" then game.JobId else "Studio-" .. HttpService:GenerateGUID(false)

local profiles: { [Player]: Profile } = {}
local loadingPlayers: { [Player]: boolean } = {}
-- UserId graczy, których profil jest właśnie zapisywany przy wyjściu (szybki rejoin na ten sam serwer).
local releasingUserIds: { [number]: boolean } = {}
local initialized = false

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(DATA.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn("[DataService] DataStore unavailable:", result)
	end
end

local function isApiAccessError(err: any): boolean
	local message = string.lower(tostring(err))
	return string.find(message, "studio", 1, true) ~= nil
		or string.find(message, "api services", 1, true) ~= nil
		or string.find(message, "publish", 1, true) ~= nil
		or string.find(message, "403", 1, true) ~= nil
end

local function keyFor(player: Player): string
	return DATA.KeyPrefix .. tostring(player.UserId)
end

-- Tryb testowy: tylko w Roblox Studio uzupełnia saldo do wartości z GameConfig.Debug.
local function applyStudioDebug(data: DataTemplate.PlayerData)
	if not (RunService:IsStudio() and GameConfig.Debug.Enabled) then
		return
	end
	for currencyId, amount in GameConfig.Debug.StudioStartingCurrency do
		local definition = CurrencyConfig.Get(currencyId)
		if definition and (data.Currencies[currencyId] or 0) < amount then
			data.Currencies[currencyId] = math.min(amount, definition.MaxAmount)
		end
	end
end

-- Zapis profilu. release = true zwalnia blokadę sesji (wyjście gracza / zamknięcie serwera).
local function saveProfile(profile: Profile, release: boolean): boolean
	if not profile.CanSave or not store then
		profile.Released = profile.Released or release
		return true
	end
	while profile.Saving do
		task.wait(0.1)
	end
	if profile.Released then
		return true
	end
	profile.Saving = true

	local success = false
	local lockLost = false
	for attempt = 1, DATA.SaveAttempts do
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(profile.Key, function(stored)
				lockLost = false
				if type(stored) == "table" and type(stored.SessionLock) == "table" and stored.SessionLock.Id ~= SESSION_ID then
					-- Dane przejął inny serwer - nie nadpisujemy ich.
					lockLost = true
					return nil
				end
				local lock = if release then nil else { Id = SESSION_ID, Time = os.time() }
				return DataTemplate.ForSave(profile.Data, lock)
			end)
		end)
		if ok then
			success = not lockLost
			break
		end
		warn(`[DataService] Save attempt {attempt} for {profile.Player.Name} failed: {err}`)
		if attempt < DATA.SaveAttempts then
			task.wait(1.5 * attempt)
		end
	end

	profile.Saving = false
	if success then
		profile.LastSaved = os.clock()
	end
	if release then
		profile.Released = true
	end
	if lockLost then
		warn(`[DataService] Session lock for {profile.Player.Name} was taken by another server; data not overwritten`)
		profile.CanSave = false
		if profile.Player.Parent == Players and not release then
			profile.Player:Kick("Your data was loaded on another server. Please rejoin.")
		end
	end
	return success
end

local function loadProfile(player: Player)
	if loadingPlayers[player] or profiles[player] then
		return
	end
	loadingPlayers[player] = true

	-- Jeśli gracz wrócił na ten sam serwer, zanim zapisał się jego poprzedni profil - czekamy.
	local waitDeadline = os.clock() + 30
	while releasingUserIds[player.UserId] and os.clock() < waitDeadline do
		task.wait(0.2)
	end

	local key = keyFor(player)
	local data: DataTemplate.PlayerData? = nil
	local isNew = false
	local canSave = store ~= nil
	local lockedBy: string? = nil

	if store then
		for attempt = 1, DATA.LoadAttempts do
			if player.Parent ~= Players then
				break
			end
			local loaded: DataTemplate.PlayerData? = nil
			local fresh = false
			local locked: string? = nil

			local ok, err = pcall(function()
				(store :: DataStore):UpdateAsync(key, function(stored)
					loaded, fresh, locked = nil, false, nil
					local now = os.time()
					if type(stored) == "table" and type(stored.SessionLock) == "table" then
						local lock = stored.SessionLock
						if lock.Id ~= SESSION_ID and type(lock.Time) == "number" and now - lock.Time < DATA.SessionLockTimeout then
							locked = tostring(lock.Id)
							return nil -- nie zapisujemy, inny serwer nadal posiada dane
						end
					end
					local reconciled, isFresh = DataTemplate.Reconcile(stored)
					loaded, fresh = reconciled, isFresh
					return DataTemplate.ForSave(reconciled, { Id = SESSION_ID, Time = now })
				end)
			end)

			if ok and loaded then
				data = loaded
				isNew = fresh
				lockedBy = nil
				break
			elseif ok and locked then
				lockedBy = locked
				warn(`[DataService] {player.Name}: data locked by another server, retry {attempt}/{DATA.LoadAttempts}`)
			else
				warn(`[DataService] {player.Name}: load attempt {attempt} failed: {err}`)
				if RunService:IsStudio() and isApiAccessError(err) then
					canSave = false
					break
				end
			end
			if attempt < DATA.LoadAttempts then
				task.wait(DATA.LoadRetryDelay)
			end
		end
	end

	loadingPlayers[player] = nil

	if player.Parent ~= Players then
		-- Gracz wyszedł w trakcie wczytywania: zwalniamy blokadę, jeśli ją przejęliśmy.
		if data and canSave then
			local temp: Profile = {
				Player = player,
				Key = key,
				Data = data,
				CanSave = true,
				IsNew = isNew,
				Released = false,
				Saving = false,
				LastSaved = 0,
			}
			saveProfile(temp, true)
		end
		return
	end

	if not data then
		if lockedBy and canSave then
			player:Kick("Your data is still being saved on another server. Please rejoin in a moment.")
			return
		end
		-- DataStore niedostępny: profil tymczasowy, bez zapisu.
		canSave = false
		data = DataTemplate.CreateDefault()
		isNew = true
		warn(`[DataService] {player.Name}: using a temporary profile - progress will NOT be saved`)
	end

	local profileData = data :: DataTemplate.PlayerData
	applyStudioDebug(profileData)

	local profile: Profile = {
		Player = player,
		Key = key,
		Data = profileData,
		CanSave = canSave,
		IsNew = isNew,
		Released = false,
		Saving = false,
		LastSaved = os.clock(),
	}
	profiles[player] = profile
	DataService.ProfileLoaded:Fire(player, profile)
end

local function releaseProfile(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local userId = player.UserId
	releasingUserIds[userId] = true
	saveProfile(profile, true)
	profiles[player] = nil
	releasingUserIds[userId] = nil
end

function DataService:GetProfile(player: Player): Profile?
	return profiles[player]
end

function DataService:GetData(player: Player): DataTemplate.PlayerData?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

function DataService:IsLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

function DataService:WaitForProfile(player: Player, timeout: number?): Profile?
	local deadline = os.clock() + (timeout or 30)
	while not profiles[player] and player.Parent == Players and os.clock() < deadline do
		task.wait(0.1)
	end
	return profiles[player]
end

-- Ręczny zapis (np. po ważnym zakupie). Zwraca true, jeśli dane zostały zapisane.
function DataService:Save(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	return saveProfile(profile, false)
end

function DataService:Init()
	if initialized then
		return
	end
	initialized = true

	Players.PlayerAdded:Connect(loadProfile)
	for _, player in Players:GetPlayers() do
		task.spawn(loadProfile, player)
	end
	Players.PlayerRemoving:Connect(releaseProfile)

	-- Autozapis
	task.spawn(function()
		while true do
			task.wait(DATA.AutoSaveInterval)
			for _, profile in profiles do
				if not profile.Released then
					task.spawn(saveProfile, profile, false)
				end
			end
		end
	end)

	-- Zapis przy zamykaniu serwera
	game:BindToClose(function()
		local pending = 0
		for _, profile in profiles do
			pending += 1
			task.spawn(function()
				saveProfile(profile, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService

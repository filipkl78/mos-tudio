--[[
	SettingsService
	Explorer: ServerScriptService > Services > SettingsService

	Ustawienia gracza zapisywane w profilu (DataStore):
	- SkipAnimation  (boolean) - pomijanie animacji otwierania jajek,
	- ShowOtherPets  (boolean) - renderowanie petów innych graczy,
	- SoundEffects   (boolean) - efekty dźwiękowe,
	- AutoDelete     (subKey = rzadkość, boolean) - automatyczne usuwanie petów danej rzadkości.
	Auto Delete jest wykonywane przez serwer w EggService, dlatego ustawienie musi być tutaj.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local Remotes = require(Shared.Modules.Remotes)

local DataTemplate = require(ServerScriptService.Modules.DataTemplate)
local RateLimiter = require(ServerScriptService.Modules.RateLimiter)
local DataService = require(script.Parent.DataService)

local SettingsService = {}

local BOOLEAN_SETTINGS = {
	SkipAnimation = true,
	ShowOtherPets = true,
	SoundEffects = true,
}

local limiter = RateLimiter.new(GameConfig.RateLimits.UpdateSetting.Rate, GameConfig.RateLimits.UpdateSetting.Burst)

local function fail(code: string, data)
	return {
		Ok = false,
		Error = code,
		Settings = if data then DataTemplate.CopySettings(data.Settings) else nil,
	}
end

local function updateSetting(player: Player, key: any, value: any, subKey: any)
	local data = DataService:GetData(player)
	if not limiter:Check(player) then
		return fail("TooFast", data)
	end
	if not data then
		return fail("NotLoaded")
	end
	if type(key) ~= "string" or type(value) ~= "boolean" then
		return fail("InvalidRequest", data)
	end

	if BOOLEAN_SETTINGS[key] then
		(data.Settings :: any)[key] = value
	elseif key == "AutoDelete" then
		local rarity = if RarityConfig.IsValid(subKey) then RarityConfig.Get(subKey) else nil
		if not rarity then
			return fail("InvalidRequest", data)
		end
		if value and not rarity.CanAutoDelete then
			return fail("CannotAutoDelete", data)
		end
		data.Settings.AutoDelete[rarity.Id] = value
	else
		return fail("InvalidRequest", data)
	end

	return { Ok = true, Settings = DataTemplate.CopySettings(data.Settings) }
end

function SettingsService:Init()
	Remotes.Function("UpdateSetting").OnServerInvoke = updateSetting
end

return SettingsService

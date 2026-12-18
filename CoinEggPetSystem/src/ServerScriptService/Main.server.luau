--[[
	Main
	Explorer: ServerScriptService > Main (Script)

	Punkt startowy serwera: inicjalizuje wszystkie serwisy w ustalonej kolejności
	i obsługuje GetData (pełny stan gracza dla klienta po wejściu do gry).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local PetConfig = require(Shared.Config.PetConfig)
local EggConfig = require(Shared.Config.EggConfig)
local Remotes = require(Shared.Modules.Remotes)

local Modules = ServerScriptService:WaitForChild("Modules")
local DataTemplate = require(Modules.DataTemplate)
local PetInventory = require(Modules.PetInventory)
local RateLimiter = require(Modules.RateLimiter)

local Services = ServerScriptService:WaitForChild("Services")
local DataService = require(Services.DataService)
local GamepassService = require(Services.GamepassService)
local CurrencyService = require(Services.CurrencyService)
local MultiplierService = require(Services.MultiplierService)
local PetService = require(Services.PetService)
local EggService = require(Services.EggService)
local CoinService = require(Services.CoinService)
local SettingsService = require(Services.SettingsService)

-- Kolejność ma znaczenie: serwisy podłączają się do DataService.ProfileLoaded,
-- zanim pierwszy profil zostanie wczytany.
GamepassService:Init()
CurrencyService:Init()
MultiplierService:Init()
PetService:Init()
EggService:Init()
CoinService:Init()
SettingsService:Init()
DataService:Init()

local getDataLimiter = RateLimiter.new(GameConfig.RateLimits.GetData.Rate, GameConfig.RateLimits.GetData.Burst)

Remotes.Function("GetData").OnServerInvoke = function(player: Player)
	if not getDataLimiter:Check(player) then
		return nil
	end
	local profile = DataService:WaitForProfile(player, 45)
	if not profile or player.Parent ~= Players then
		return nil
	end
	local data = profile.Data

	local hatchPasses = {}
	for key, gamepassId in EggConfig.Gamepasses do
		hatchPasses[tostring(key)] = {
			Id = gamepassId,
			Owned = GamepassService:Owns(player, gamepassId),
		}
	end

	local snapshot = {
		Currencies = CurrencyService:GetAll(player),
		Pets = PetInventory.ToClientList(data),
		Settings = DataTemplate.CopySettings(data.Settings),
		Multipliers = MultiplierService:GetSnapshot(player),
		MaxEquipped = PetConfig.MaxEquipped,
		MaxInventory = PetConfig.MaxInventory,
		HatchPasses = hatchPasses,
		CanSave = profile.CanSave,
		Stats = {
			EggsOpened = data.Stats.EggsOpened,
			PetsHatched = data.Stats.PetsHatched,
			CoinsCollected = data.Stats.CoinsCollected,
		},
	}

	CoinService:SetClientReady(player)
	return snapshot
end

print("[CoinEggPetSystem] Server ready")

--[[
	GamepassService
	Explorer: ServerScriptService > Services > GamepassService

	Sprawdzanie posiadania gamepassów (z pamięcią podręczną).
	Id = 0 oznacza "brak wymagania" - funkcja jest darmowa.
]]

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Modules.Signal)
local EggConfig = require(Shared.Config.EggConfig)
local MultiplierConfig = require(Shared.Config.MultiplierConfig)

local GamepassService = {}

-- (player, gamepassId) - gracz kupił gamepass w trakcie gry
GamepassService.Purchased = Signal.new()

local owned: { [Player]: { [number]: boolean } } = {}

local function configuredIds(): { number }
	local ids: { number } = {}
	local function add(id: any)
		if type(id) == "number" and id > 0 and not table.find(ids, id) then
			table.insert(ids, id)
		end
	end
	for _, id in EggConfig.Gamepasses do
		add(id)
	end
	for _, pass in MultiplierConfig.Gamepasses do
		add(pass.Id)
	end
	return ids
end

-- Może wstrzymać wątek (zapytanie do Roblox). Id <= 0 -> zawsze true.
function GamepassService:Owns(player: Player, gamepassId: number?): boolean
	if not gamepassId or gamepassId <= 0 then
		return true
	end
	local cache = owned[player]
	if cache and cache[gamepassId] ~= nil then
		return cache[gamepassId]
	end
	local ok, result = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gamepassId)
	end)
	if not ok then
		warn("[GamepassService] UserOwnsGamePassAsync failed:", result)
		return false
	end
	if owned[player] then
		owned[player][gamepassId] = result == true
	end
	return result == true
end

-- Wersja bez wstrzymywania: tylko pamięć podręczna (używana w obliczeniach mnożników).
function GamepassService:OwnsCached(player: Player, gamepassId: number?): boolean
	if not gamepassId or gamepassId <= 0 then
		return true
	end
	local cache = owned[player]
	return cache ~= nil and cache[gamepassId] == true
end

function GamepassService:Preload(player: Player)
	for _, id in configuredIds() do
		self:Owns(player, id)
	end
end

function GamepassService:Init()
	Players.PlayerAdded:Connect(function(player)
		owned[player] = {}
	end)
	for _, player in Players:GetPlayers() do
		owned[player] = owned[player] or {}
	end
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamepassId, purchased)
		if purchased and owned[player] then
			owned[player][gamepassId] = true
			GamepassService.Purchased:Fire(player, gamepassId)
		end
	end)
end

return GamepassService

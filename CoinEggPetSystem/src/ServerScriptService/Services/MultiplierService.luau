--[[
	MultiplierService
	Explorer: ServerScriptService > Services > MultiplierService

	Liczy mnożniki zarobków gracza (pety + gamepassy + event + konfiguracja walut).
	Wartości są przechowywane w pamięci podręcznej i przeliczane przy zmianie petów,
	zakupie gamepassa lub zmianie eventu. Do klienta trafiają wyłącznie do wyświetlenia.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrencyConfig = require(Shared.Config.CurrencyConfig)
local MultiplierConfig = require(Shared.Config.MultiplierConfig)
local MultiplierMath = require(Shared.Modules.MultiplierMath)
local Remotes = require(Shared.Modules.Remotes)

local PetInventory = require(ServerScriptService.Modules.PetInventory)
local DataService = require(script.Parent.DataService)
local GamepassService = require(script.Parent.GamepassService)

export type Snapshot = {
	Pets: number,
	Gamepass: number,
	Event: number,
	Overall: number,
	Total: { [string]: number },
}

local MultiplierService = {}

local cache: { [Player]: Snapshot } = {}
local eventMultiplier = MultiplierConfig.Event.Multiplier
local multipliersChanged: RemoteEvent

local function snapshotsEqual(a: Snapshot?, b: Snapshot): boolean
	if not a then
		return false
	end
	if a.Pets ~= b.Pets or a.Gamepass ~= b.Gamepass or a.Event ~= b.Event or a.Overall ~= b.Overall then
		return false
	end
	for currencyId, value in b.Total do
		if a.Total[currencyId] ~= value then
			return false
		end
	end
	return true
end

local function gamepassMultiplier(player: Player, currencyId: string?): number
	local total = 1
	for _, pass in MultiplierConfig.Gamepasses do
		if pass.Id > 0 and GamepassService:OwnsCached(player, pass.Id) then
			local applies = pass.Currencies == nil or (currencyId ~= nil and table.find(pass.Currencies, currencyId) ~= nil)
			if applies then
				total *= pass.Multiplier
			end
		end
	end
	return total
end

function MultiplierService:Refresh(player: Player): Snapshot?
	local data = DataService:GetData(player)
	if not data then
		return nil
	end
	local petMultiplier = MultiplierMath.PetMultiplier(PetInventory.GetEquippedIds(data))
	local totals: { [string]: number } = {}
	for _, currencyId in CurrencyConfig.Order do
		totals[currencyId] = MultiplierMath.Total(currencyId, petMultiplier, gamepassMultiplier(player, currencyId), eventMultiplier)
	end
	local generalPass = gamepassMultiplier(player, nil)
	local snapshot: Snapshot = {
		Pets = petMultiplier,
		Gamepass = generalPass,
		Event = eventMultiplier,
		Overall = MultiplierMath.Total("", petMultiplier, generalPass, eventMultiplier),
		Total = totals,
	}
	local previous = cache[player]
	cache[player] = snapshot
	if not snapshotsEqual(previous, snapshot) then
		player:SetAttribute("Multiplier", snapshot.Overall)
		if multipliersChanged then
			multipliersChanged:FireClient(player, snapshot)
		end
	end
	return snapshot
end

-- Łączny mnożnik dla waluty (używany przy zbieraniu monet).
function MultiplierService:Get(player: Player, currencyId: string): number
	local snapshot = cache[player] or self:Refresh(player)
	if not snapshot then
		return 1
	end
	return snapshot.Total[currencyId] or 1
end

function MultiplierService:GetSnapshot(player: Player): Snapshot
	local snapshot = cache[player] or self:Refresh(player)
	return snapshot or { Pets = 1, Gamepass = 1, Event = eventMultiplier, Overall = 1, Total = {} }
end

-- Event serwerowy, np. MultiplierService:SetEventMultiplier(2) z poziomu komendy admina.
function MultiplierService:SetEventMultiplier(multiplier: number)
	if type(multiplier) ~= "number" or multiplier ~= multiplier or multiplier <= 0 then
		return
	end
	eventMultiplier = multiplier
	for _, player in Players:GetPlayers() do
		self:Refresh(player)
	end
end

function MultiplierService:Init()
	multipliersChanged = Remotes.Event("MultipliersChanged")
	DataService.ProfileLoaded:Connect(function(player: Player)
		self:Refresh(player)
		task.spawn(function()
			GamepassService:Preload(player)
			if player.Parent then
				self:Refresh(player)
			end
		end)
	end)
	GamepassService.Purchased:Connect(function(player: Player)
		self:Refresh(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		cache[player] = nil
	end)
end

return MultiplierService

--[[
	CurrencyService
	Explorer: ServerScriptService > Services > CurrencyService

	Jedyne miejsce, w którym zmienia się saldo walut. Klient nigdy nie wysyła kwot -
	serwer sam wylicza nagrody (CoinService) i ceny (EggService).
	Każda zmiana: walidacja -> zmiana w profilu -> leaderstats -> CurrencyChanged do klienta.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CurrencyConfig = require(Shared.Config.CurrencyConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Format = require(Shared.Modules.Format)
local Remotes = require(Shared.Modules.Remotes)

local Validation = require(ServerScriptService.Modules.Validation)
local DataService = require(script.Parent.DataService)

local CurrencyService = {}

local currencyChanged: RemoteEvent

local function updateLeaderstat(player: Player, currencyId: string, amount: number)
	if not GameConfig.Leaderstats then
		return
	end
	local leaderstats = player:FindFirstChild("leaderstats")
	local definition = CurrencyConfig.Get(currencyId)
	if not leaderstats or not definition then
		return
	end
	local value = leaderstats:FindFirstChild(definition.ShortName)
	if value and value:IsA("StringValue") then
		value.Value = Format.Abbreviate(amount)
	end
end

local function createLeaderstats(player: Player, data)
	if not GameConfig.Leaderstats or player:FindFirstChild("leaderstats") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, currencyId in CurrencyConfig.Order do
		local definition = CurrencyConfig.Get(currencyId)
		if definition then
			local value = Instance.new("StringValue")
			value.Name = definition.ShortName
			value.Value = Format.Abbreviate(data.Currencies[currencyId] or 0)
			value.Parent = folder
		end
	end
	folder.Parent = player
end

local function replicate(player: Player, currencyId: string, amount: number, delta: number, source: string?)
	updateLeaderstat(player, currencyId, amount)
	currencyChanged:FireClient(player, currencyId, amount, delta, source or "")
end

function CurrencyService:Get(player: Player, currencyId: string): number
	local data = DataService:GetData(player)
	if not data then
		return 0
	end
	return data.Currencies[currencyId] or 0
end

function CurrencyService:GetAll(player: Player): { [string]: number }
	local data = DataService:GetData(player)
	local result: { [string]: number } = {}
	for _, currencyId in CurrencyConfig.Order do
		result[currencyId] = if data then data.Currencies[currencyId] or 0 else 0
	end
	return result
end

function CurrencyService:CanAfford(player: Player, currencyId: string, amount: number): boolean
	return self:Get(player, currencyId) >= amount
end

-- Dodaje walutę. Zwraca (sukces, nowe saldo).
function CurrencyService:Add(player: Player, currencyId: string, amount: number, source: string?): (boolean, number)
	local definition = CurrencyConfig.Get(currencyId)
	local data = DataService:GetData(player)
	if not definition or not data or not Validation.IsFiniteNumber(amount) then
		return false, 0
	end
	amount = math.floor(amount)
	local current = data.Currencies[currencyId] or 0
	if amount <= 0 then
		return false, current
	end
	local newAmount = math.min(current + amount, definition.MaxAmount)
	local delta = newAmount - current
	data.Currencies[currencyId] = newAmount
	data.Stats.Earned[currencyId] = (data.Stats.Earned[currencyId] or 0) + delta
	replicate(player, currencyId, newAmount, delta, source)
	return true, newAmount
end

-- Odejmuje walutę tylko wtedy, gdy gracz ma wystarczające saldo (bez wstrzymywania wątku).
function CurrencyService:Spend(player: Player, currencyId: string, amount: number, source: string?): boolean
	local definition = CurrencyConfig.Get(currencyId)
	local data = DataService:GetData(player)
	if not definition or not data or not Validation.IsFiniteNumber(amount) or amount < 0 then
		return false
	end
	amount = math.floor(amount)
	local current = data.Currencies[currencyId] or 0
	if current < amount then
		return false
	end
	local newAmount = current - amount
	data.Currencies[currencyId] = newAmount
	replicate(player, currencyId, newAmount, -amount, source)
	return true
end

function CurrencyService:Init()
	currencyChanged = Remotes.Event("CurrencyChanged")
	DataService.ProfileLoaded:Connect(function(player: Player, profile)
		createLeaderstats(player, profile.Data)
	end)
end

return CurrencyService
